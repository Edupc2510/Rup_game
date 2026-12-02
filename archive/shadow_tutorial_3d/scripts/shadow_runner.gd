extends Node3D
## SEQUENCE 1 — Shadow tutorial on the wall of an abandoned factory (scenes/sequences/
## s1_shadow_tutorial.tscn). The level is authored in the scene: SombraRunnerLight (lit areas),
## SombraRunnerCaster (objects whose silhouettes are platforms), SombraRunnerLever, SombraHazard
## (affects_shadow: spikes, gears), SombraRunnerMarker (checkpoints, chase start, the final hole),
## SombraRunnerChaser (the monster's silhouette) and SombraHintTrigger notes. This script only
## runs the shadow: same size, speed, jump and gravity as the shadow in the rooms (main.gd).
##
## Rules: the shadow exists only in light. On the ground it cannot walk into darkness; it may jump
## across a dark gap but must land in light. Falling below the wall's floor line (a pit) or
## staying in darkness tears it apart: it reforms at the last checkpoint.

const SHADOW_WIDTH := 0.8
const SHADOW_HEIGHT := 1.5
const RUN_SPEED := 4.0
const JUMP_SPEED := 10.0
const GRAVITY := 25.0
const DARK_GRACE := 1.1
const CAMERA_DISTANCE := 12.5

@export var start_x := 2.0
@export var start_y := 0.0
@export_multiline var opening_message := "El cuerpo no responde. Pero su sombra, sí."

var shadow_x := 0.0
var shadow_y := 0.0
var vx := 0.0
var vy := 0.0
var grounded := false
var facing := 1.0
var dark_time := 0.0
var respawn := Vector2.ZERO
var dead := false
var finished := false
var chase_active := false

var lights: Array[SombraRunnerLight] = []
var casters: Array[SombraRunnerCaster] = []
var levers: Array[SombraRunnerLever] = []
var markers: Array[SombraRunnerMarker] = []
var hazards: Array[SombraHazard] = []
var chaser: SombraRunnerChaser
var platforms: Array[Rect2] = []

var camera: Camera3D
var figure: Node3D
var model: Node3D
var platform_root: Node3D
var platform_material: ShaderMaterial
var figure_material: ShaderMaterial
## Chase restarts: the checkpoint where the monster appeared and the markers after it.
var chase_respawn := Vector2.INF
var message: Label
var prompt: Label
var message_timer := 0.0
var audio: SombraAudio
var shake := 0.0
var run_phase := 0.0

func _ready() -> void:
	add_to_group("sombra_game")
	_setup_input()
	for node in find_children("*", "Node3D", true, false):
		if node is SombraRunnerLight:
			lights.append(node)
		elif node is SombraRunnerCaster: casters.append(node)
		elif node is SombraRunnerLever:
			levers.append(node)
			(node as SombraRunnerLever).activated.connect(_on_lever.bind(node))
		elif node is SombraRunnerMarker: markers.append(node)
		elif node is SombraHazard: hazards.append(node)
		elif node is SombraRunnerChaser: chaser = node
	markers.sort_custom(func(a: SombraRunnerMarker, b: SombraRunnerMarker) -> bool: return a.global_position.x < b.global_position.x)
	_hide_physical_world()
	platform_root = Node3D.new()
	platform_root.name = "ShadowSilhouettes"
	add_child(platform_root)
	_build_figure()
	_build_camera()
	_build_ui()
	audio = SombraAudio.new()
	audio.name = "Audio"
	add_child(audio)
	audio.ambience_to(-15.0, 4.0)
	respawn = Vector2(start_x, start_y)
	_spawn(respawn)
	_show_message(opening_message, 5.0)

func _setup_input() -> void:
	var actions := {"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT], "jump": [KEY_SPACE, KEY_W],
		"interact": [KEY_E], "restart_room": [KEY_R], "move_forward": [KEY_W], "move_back": [KEY_S], "shadow_switch": [KEY_Q]}
	for action in actions:
		if not InputMap.has_action(action): InputMap.add_action(action)
		for keycode in actions[action]:
			var event := InputEventKey.new()
			event.physical_keycode = keycode
			if not InputMap.action_has_event(action, event): InputMap.action_add_event(action, event)

func _build_figure() -> void:
	figure = Node3D.new()
	figure.name = "ControllableShadow"
	add_child(figure)
	var scene: PackedScene = load("res://scenes/characters/protagonist_visual.tscn")
	model = scene.instantiate() if scene else Node3D.new()
	figure.add_child(model)
	model.scale = Vector3(0.85, 0.85, 0.04)
	# Same shader and color as every silhouette; only drawn inside the light.
	figure_material = ShaderMaterial.new()
	figure_material.shader = load("res://shaders/shadow_silhouette.gdshader")
	figure_material.set_shader_parameter("wall_mode", 0)
	figure_material.render_priority = 2
	(model as SombraCharacterVisual).set_silhouette(figure_material)

func _build_camera() -> void:
	camera = Camera3D.new()
	camera.fov = 50.0
	camera.far = 160.0
	camera.cull_mask = 0xFFFFF & ~PHYSICAL_LAYER
	add_child(camera)
	camera.make_current()

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	message = Label.new()
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.anchor_left = 0.15
	message.anchor_right = 0.85
	message.anchor_top = 0.06
	message.anchor_bottom = 0.14
	message.add_theme_font_size_override("font_size", 21)
	message.add_theme_color_override("font_color", Color(0.95, 0.7, 0.43))
	message.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 1))
	layer.add_child(message)
	prompt = Label.new()
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.anchor_left = 0.3
	prompt.anchor_right = 0.7
	prompt.anchor_top = 0.86
	prompt.anchor_bottom = 0.94
	prompt.add_theme_font_size_override("font_size", 18)
	prompt.add_theme_color_override("font_color", Color(0.83, 0.77, 0.64))
	prompt.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 1))
	layer.add_child(prompt)

func _show_message(text: String, seconds: float = 3.0) -> void:
	message.text = text
	message_timer = seconds

# ---------------------------------------------------------------------------------------------
func _process(delta: float) -> void:
	if message_timer > 0.0:
		message_timer -= delta
		if message_timer <= 0.0: message.text = ""
	_rebuild_silhouettes()
	SombraHintTrigger.focus_position = figure.global_position
	_update_camera(delta)
	_cull_projectors()
	if dead or finished: return
	var lever := _lever_in_reach()
	prompt.text = "E   Tirar de la palanca" if lever else ""
	if Input.is_action_just_pressed("interact") and lever: lever.activate()
	if Input.is_action_just_pressed("restart_room"): _die("La sombra se recompone.")

func _physics_process(delta: float) -> void:
	if dead or finished: return
	_move_shadow(delta)
	_check_markers()
	_check_hazards()
	if chase_active and chaser:
		chaser.advance(delta, shadow_x)
		shake = maxf(shake, 0.04)
		if chaser.front_x() > shadow_x - SHADOW_WIDTH * 0.5:
			_die("La máquina arranca la sombra de la pared.", true)

func _move_shadow(delta: float) -> void:
	var input := Input.get_axis("move_left", "move_right")
	vx = input * RUN_SPEED
	if absf(input) > 0.1: facing = signf(input)
	if Input.is_action_just_pressed("jump") and grounded:
		vy = JUMP_SPEED
		grounded = false
		audio.play("shadow_jump", -17.0)
	vy -= GRAVITY * delta
	# Horizontal: blocked by solid silhouettes; on the ground, never into darkness.
	var old_x := shadow_x
	shadow_x += vx * delta
	for rect in platforms:
		if _overlaps(rect, shadow_x, shadow_y):
			shadow_x = rect.position.x - SHADOW_WIDTH * 0.5 if vx > 0.0 else rect.end.x + SHADOW_WIDTH * 0.5
	if grounded:
		var span := _lit_span(old_x, shadow_y)
		if span.x <= span.y:
			shadow_x = clampf(shadow_x, span.x + SHADOW_WIDTH * 0.5, span.y - SHADOW_WIDTH * 0.5)
	# Vertical: land on silhouettes and on lit floor lines, bump heads on silhouettes.
	var was_grounded := grounded
	var fall_speed := -vy
	var old_y := shadow_y
	shadow_y += vy * delta
	grounded = false
	for rect in platforms:
		if _overlaps(rect, shadow_x, shadow_y):
			if vy <= 0.0 and old_y >= rect.end.y - 0.08:
				shadow_y = rect.end.y
				vy = 0.0
				grounded = true
			elif vy > 0.0 and old_y + SHADOW_HEIGHT <= rect.position.y + 0.08:
				shadow_y = rect.position.y - SHADOW_HEIGHT
				vy = 0.0
	for light in lights:
		if not light.lit or not light.has_floor: continue
		var r := light.get_rect()
		if shadow_x >= r.position.x and shadow_x <= r.end.x and vy <= 0.0 and old_y >= r.position.y - 0.02 and shadow_y <= r.position.y:
			shadow_y = r.position.y
			vy = 0.0
			grounded = true
	# Ceiling of the light.
	var zone := _zone_at(shadow_x, shadow_y + SHADOW_HEIGHT * 0.5)
	if zone.size.x > 0.0 and shadow_y + SHADOW_HEIGHT > zone.end.y and vy > 0.0:
		shadow_y = zone.end.y - SHADOW_HEIGHT
		vy = 0.0
	if grounded and not was_grounded and fall_speed > 4.0: audio.play("shadow_land", -15.0)
	audio.set_shadow_motion(absf(vx) / RUN_SPEED if grounded else 0.0)
	# Light and pits.
	var lit := zone.size.x > 0.0
	dark_time = 0.0 if lit else dark_time + delta
	var exit := _exit_marker_at(shadow_x)
	if shadow_y < -1.2:
		if exit: _finish(exit)
		else: _die("La sombra cae fuera de la luz y se deshace.")
		return
	# A jump across a dark gap lasts ~0.6 s; only lingering in darkness (a light that went out)
	# dissolves the shadow. Pits are handled above by height.
	if dark_time > DARK_GRACE and exit == null:
		_die("Sin luz, la sombra se deshace.")
		return
	_place_figure(delta)

func _place_figure(delta: float) -> void:
	figure.position = Vector3(shadow_x, shadow_y, 0.06)
	run_phase += absf(vx) * delta
	# 2D protagonist: the sprite has its own side-view run / jump / fall frames and faces by itself.
	if model is SombraCharacterVisual and (model as SombraCharacterVisual).update_side_motion(vx, grounded, vy):
		model.scale.x = 0.85
		return
	model.rotation.y = lerp_angle(model.rotation.y, 0.35 * -facing, minf(1.0, delta * 10.0))
	model.rotation.z = sin(run_phase * 2.8) * 0.06 if grounded and absf(vx) > 0.1 else 0.0
	model.scale.x = 0.85 * facing

func _update_camera(delta: float) -> void:
	var target := Vector3(shadow_x + 2.2 * facing, clampf(shadow_y + 2.4, 3.2, 9.0), CAMERA_DISTANCE)
	if camera.position == Vector3.ZERO: camera.position = target
	camera.position = camera.position.lerp(target, minf(1.0, delta * 3.0))
	shake = maxf(0.0, shake - delta * 0.6)
	var jitter := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake
	camera.look_at(Vector3(camera.position.x, camera.position.y - 0.9, 0) + jitter, Vector3.UP)

# ---------------------------------------------------------------------------------------------
func _overlaps(rect: Rect2, x: float, y: float) -> bool:
	return x - SHADOW_WIDTH * 0.5 < rect.end.x and x + SHADOW_WIDTH * 0.5 > rect.position.x and y < rect.end.y and y + SHADOW_HEIGHT > rect.position.y

func _zone_at(x: float, y: float) -> Rect2:
	for light in lights:
		if light.lit and light.get_rect().has_point(Vector2(x, y)): return light.get_rect()
	return Rect2()

## Continuous lit stretch at the shadow's height around x (touching areas merge).
func _lit_span(x: float, feet_y: float) -> Vector2:
	var span := Vector2(INF, -INF)
	var rects: Array[Rect2] = []
	for light in lights:
		if not light.lit: continue
		var r := light.get_rect()
		if feet_y >= r.position.y - 0.01 and feet_y + SHADOW_HEIGHT * 0.5 <= r.end.y: rects.append(r)
	for r in rects:
		if x >= r.position.x and x <= r.end.x: span = Vector2(minf(span.x, r.position.x), maxf(span.y, r.end.x))
	var grown := span.x <= span.y
	while grown:
		grown = false
		for r in rects:
			if r.position.x <= span.y + 0.05 and r.end.x >= span.x - 0.05 and (r.position.x < span.x - 0.001 or r.end.x > span.y + 0.001):
				span = Vector2(minf(span.x, r.position.x), maxf(span.y, r.end.x))
				grown = true
	return span

func _rebuild_silhouettes() -> void:
	platforms.clear()
	for child in platform_root.get_children(): child.free()
	for caster in casters:
		var rect := caster.get_rect()
		for light in lights:
			if not light.lit: continue
			var lit_part := rect.intersection(light.get_rect())
			if lit_part.size.x < 0.05 or lit_part.size.y < 0.05: continue
			if caster.solid: platforms.append(lit_part)
			_draw_silhouette(lit_part, 0.0)
	# The ground line is a silhouette too: a dark mass under every lit floor; pits stay open.
	for light in lights:
		if not light.lit or not light.has_floor: continue
		var r := light.get_rect()
		_draw_silhouette(Rect2(r.position.x - 0.6, r.position.y + light.visual_bottom, r.size.x + 1.2, -light.visual_bottom), 0.0)
	for lever in levers: _draw_lever_silhouette(lever)
	_update_reveal()

func _draw_silhouette(rect: Rect2, roughness: float) -> void:
	if platform_material == null: platform_material = _make_platform_material()
	var mesh := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = rect.size
	mesh.mesh = quad
	mesh.material_override = platform_material
	mesh.set_instance_shader_parameter("size_m", rect.size)
	mesh.set_instance_shader_parameter("edge_noise", roughness)
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.position = Vector3(rect.get_center().x, rect.get_center().y, 0.05)
	platform_root.add_child(mesh)

func _make_platform_material() -> ShaderMaterial:
	# The same shader and color as the figure and as the crate silhouettes in the rooms.
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/shadow_silhouette.gdshader")
	m.set_shader_parameter("wall_mode", 0)
	m.render_priority = 1
	return m

## Lit areas (extended down to their visual bottom) reveal every silhouette, including the figure.
func _update_reveal() -> void:
	var raw: Array[Vector4] = []
	for light in lights:
		if not light.lit: continue
		var r := light.get_rect()
		raw.append(Vector4(r.position.x, r.end.x, r.position.y + light.visual_bottom, r.end.y))
	raw.sort_custom(func(a: Vector4, b: Vector4) -> bool: return a.x < b.x)
	# Touching areas of the same height become one rectangle, so no soft seam shows between them.
	var rects: Array[Vector4] = []
	for r in raw:
		if not rects.is_empty():
			var last: Vector4 = rects[-1]
			if r.x <= last.y + 0.05 and absf(r.z - last.z) < 0.01 and absf(r.w - last.w) < 0.01:
				rects[-1] = Vector4(last.x, maxf(last.y, r.y), last.z, last.w)
				continue
		if rects.size() < 16: rects.append(r)
	var count := rects.size()
	var strengths: Array[float] = []
	for i in range(16): strengths.append(1.0 if i < count else 0.0)
	while rects.size() < 16: rects.append(Vector4.ZERO)
	for m in [platform_material, figure_material]:
		if m == null: continue
		m.set_shader_parameter("zones", rects)
		m.set_shader_parameter("zone_count", count)
		m.set_shader_parameter("zone_strength", strengths)

## The shadow world only: physical objects (crates, girders, the limp body, floor, lamps,
## foreground machinery) are not drawn by this camera and cast no real shadows. Their logical
## silhouettes are what the player sees. Hazards are drawn as ink silhouettes (thorns, presses).
const PHYSICAL_LAYER := 1 << 16
func _hide_physical_world() -> void:
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.albedo_color = Color(0.035, 0.04, 0.065)
	ink.disable_fog = true
	for node in find_children("*", "GeometryInstance3D", true, false):
		var mesh := node as GeometryInstance3D
		if _is_under(mesh, SombraHazard):
			mesh.material_override = ink
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			continue
		if _is_under(mesh, SombraRunnerChaser) or mesh is GPUParticles3D: continue
		var n := String(mesh.name)
		var keep := n.begins_with("FactoryWall") or _is_under_named(mesh, "FarFactory") or _is_under_named(mesh, "ShadowWorld")
		if not keep:
			mesh.layers = PHYSICAL_LAYER
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _is_under(node: Node, type: Variant) -> bool:
	var n := node.get_parent()
	while n != null and n != self:
		if is_instance_of(n, type): return true
		n = n.get_parent()
	return false

func _is_under_named(node: Node, parent_name: String) -> bool:
	var n := node.get_parent()
	while n != null and n != self:
		if String(n.name) == parent_name: return true
		n = n.get_parent()
	return false

func _lever_in_reach() -> SombraRunnerLever:
	var center := Vector2(shadow_x, shadow_y + SHADOW_HEIGHT * 0.5)
	for lever in levers:
		if lever.in_reach(center) and _zone_at(center.x, center.y).size.x > 0.0: return lever
	return null

func _on_lever(lever: SombraRunnerLever) -> void:
	audio.play("lever_pull", -4.0, lever.global_position)
	audio.play("gate_open", -6.0)
	get_tree().call_group("sombra_hint", "notify_event", "lever")
	if lever.activation_message != "": _show_message(lever.activation_message, 2.6)

func _check_markers() -> void:
	for marker in markers:
		if marker.fired or shadow_x < marker.global_position.x: continue
		match marker.kind:
			SombraRunnerMarker.Kind.CHECKPOINT:
				marker.fired = true
				respawn = Vector2(marker.global_position.x, marker.global_position.y)
			SombraRunnerMarker.Kind.MESSAGE:
				marker.fired = true
				_show_message(marker.text, 3.5)
			SombraRunnerMarker.Kind.CHASE_START:
				marker.fired = true
				_start_chase(marker.text)

func _start_chase(text: String) -> void:
	if chaser == null: return
	# Dying from here on replays the whole chase from this moment (see _die).
	chase_respawn = respawn
	chase_active = true
	chaser.start(shadow_x)
	shake = 0.35
	audio.play("monster_alert", -2.0)
	audio.play("monster_growl", -1.0)
	var game := get_node_or_null("/root/GameState")
	if game: game.chasers = 1
	_start_chase_music()
	_show_message(text if text != "" else "¡Corre!", 3.0)

var _chase_music: AudioStreamPlayer

func _start_chase_music() -> void:
	if _chase_music == null:
		_chase_music = AudioStreamPlayer.new()
		_chase_music.stream = load("res://assets/audio/chase_loop.wav") if ResourceLoader.exists("res://assets/audio/chase_loop.wav") else null
		add_child(_chase_music)
		_chase_music.finished.connect(func() -> void: if chase_active: _chase_music.play())
	_chase_music.volume_db = -8.0
	if _chase_music.stream: _chase_music.play()

func _exit_marker_at(x: float) -> SombraRunnerMarker:
	for marker in markers:
		if marker.kind == SombraRunnerMarker.Kind.EXIT and absf(x - marker.global_position.x) < marker.width * 0.5: return marker
	return null

func _check_hazards() -> void:
	var center := Vector3(shadow_x, shadow_y + SHADOW_HEIGHT * 0.5, 0.0)
	for hazard in hazards:
		if hazard.affects_shadow and hazard.is_active() and hazard.contains_point(center, 0.1):
			_die(hazard.death_message)
			return

func _die(text: String, by_monster: bool = false) -> void:
	if dead or finished: return
	dead = true
	audio.play("death_sting" if by_monster else "shadow_recall", -6.0)
	var game := get_node_or_null("/root/GameState")
	if game: game.flash(Color(0.5, 0.05, 0.03) if by_monster else Color(0.02, 0.02, 0.03), 1.0)
	_show_message(text, 2.4)
	figure.visible = false
	await get_tree().create_timer(0.8).timeout
	if not is_inside_tree(): return
	if chase_active and chase_respawn != Vector2.INF:
		# The chase restarts as a whole: back to where the monster appeared, the monster gone,
		# every event, lever, shutter, light and hazard after that point as it was.
		respawn = chase_respawn
		chase_active = false
		if chaser: chaser.stop()
		if _chase_music: _chase_music.stop()
		var state := get_node_or_null("/root/GameState")
		if state: state.chasers = 0
		for hazard in hazards: hazard.reset_state()
		for light in lights:
			if light.global_position.x > respawn.x: light.reset_state()
	for marker in markers:
		if marker.global_position.x > respawn.x: marker.reset_state()
	for lever in levers:
		if lever.global_position.x > respawn.x: lever.reset_state()
	for caster in casters:
		if caster.global_position.x > respawn.x - 2.0: caster.reset_state()
	_spawn(respawn)
	dead = false

func _spawn(at: Vector2) -> void:
	shadow_x = at.x
	shadow_y = at.y + 0.3
	vx = 0.0
	vy = 0.0
	grounded = false
	dark_time = 0.0
	figure.visible = true
	_place_figure(0.0)
	camera.position = Vector3(shadow_x + 2.2, clampf(shadow_y + 2.4, 3.2, 9.0), CAMERA_DISTANCE)

func _finish(marker: SombraRunnerMarker) -> void:
	finished = true
	chase_active = false
	if chaser: chaser.stop()
	if _chase_music: _chase_music.stop()
	audio.play("fall_whoosh", -2.0)
	_show_message(marker.text if marker.text != "" else "El suelo cede. Todo cae.", 4.0)
	var tween := create_tween()
	tween.tween_property(figure, "position:y", shadow_y - 8.0, 1.2).set_ease(Tween.EASE_IN)
	var game := get_node_or_null("/root/GameState")
	if game:
		game.chasers = 0
		await get_tree().create_timer(1.4).timeout
		game.go_to(marker.next_sequence, 1.8)

## Called by monsters in other sequences; unused here but keeps the group contract.
func on_player_caught(_monster: Node) -> void:
	_die("La máquina te alcanza.", true)

## A lever is a physical object standing in front of the wall; the shadow world shows its
## projection: housing, the handle (turning with the real one) and the knob.
func _draw_lever_silhouette(lever: SombraRunnerLever) -> void:
	var at := Vector2(lever.global_position.x, lever.global_position.y)
	_draw_silhouette(Rect2(at.x - 0.32, at.y - 0.42, 0.64, 0.42), 0.0)
	var handle := lever.get_node_or_null("Handle") as Node3D
	var angle := handle.rotation.z if handle else 0.6
	var dir := Vector2(-sin(angle), cos(angle))
	var length := 0.85
	var mid := at + dir * length * 0.5
	var bar := _silhouette_quad(Vector2(0.11, length), Vector3(mid.x, mid.y, 0.055), angle)
	bar.name = "LeverHandleSilhouette"
	var tip := at + dir * length
	_silhouette_quad(Vector2(0.24, 0.24), Vector3(tip.x, tip.y, 0.055), 0.0)

func _silhouette_quad(quad_size: Vector2, pos: Vector3, angle: float) -> MeshInstance3D:
	if platform_material == null: platform_material = _make_platform_material()
	var mesh := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = quad_size
	mesh.mesh = quad
	mesh.material_override = platform_material
	mesh.set_instance_shader_parameter("size_m", quad_size)
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.position = pos
	mesh.rotation.z = angle
	platform_root.add_child(mesh)
	return mesh

## Only the projectors near the camera are switched on: every lit area is a shadowed projector
## and the positional shadow atlas only fits a few at once (beyond that they would fail).
func _cull_projectors() -> void:
	for light in lights:
		var r := light.get_rect()
		var near := r.end.x > camera.global_position.x - 24.0 and r.position.x < camera.global_position.x + 24.0
		for child in light.get_children():
			if child is SpotLight3D: (child as SpotLight3D).visible = light.lit and near
