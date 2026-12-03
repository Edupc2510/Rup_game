extends Node2D
## SEQUENCE 1 — Shadow tutorial, 2D version (scenes/sequences/s1_shadow_tutorial.tscn).
## The level is a flat wall drawn in 2D: a background (replace it with your own painting), pools
## of light (SombraRunnerLight2D) and the ink shadows of objects (SombraRunnerCaster2D) that the
## shadow stands on. Also SombraRunnerLever2D, SombraRunnerHazard2D (thorns), SombraRunnerMarker2D
## (checkpoints, chase start, messages, the final hole), SombraRunnerChaser2D (the monster) and
## SombraHintTrigger2D notes. This script only runs the shadow and the presentation.
##
## Rules (unchanged from the 3D version, same size, speed, jump and gravity): the shadow exists
## only in light. On the ground it cannot walk into darkness; it may jump across a dark gap but
## must land in light. Falling below the floor line (a pit) or staying in darkness tears it
## apart: it reforms at the last checkpoint.
##
## Units: gameplay in meters (y up), nodes in pixels. See SombraWall2D (1 m = 80 px).

## Shadow collision box and step heights in meters, at figure_scale 1 (scaled in _ready). The
## box matches the drawn figure (1.0 m tall, ~0.55 m wide with the walk cycle).
var SHADOW_WIDTH := 0.55
var SHADOW_HEIGHT := 1.0
const RUN_SPEED := 4.0
var JUMP_SPEED := 10.0
const GRAVITY := 25.0
const DARK_GRACE := 1.1
const MAX_ZONES := 16
## Hand-drawn ground (SombraRunnerGround2D): rises up to STEP_UP are walked over, taller ones are
## walls; going down, the feet stick to the ground for drops up to STEP_DOWN (slopes, bumps).
var STEP_UP := 0.35
var STEP_DOWN := 0.35
## Falling this far below the bottom of the light tears the shadow (a pit).
const FALL_DEPTH := 1.2

@export var start_x := -3.1
## Left end of the drawn level (m): the camera never shows anything to its left, at any window
## size (the first "Detalles" piece starts at -960 px = -12 m).
@export var level_left_edge := -12.0
@export var start_y := 0.0
@export_multiline var opening_message := "You woke up... Do you remember anything?"
## Seconds the shadow takes to peel off the limp body and stand up (no control meanwhile).
@export_range(0.0, 5.0, 0.05) var wake_up_time := 1.4
@export_group("Look")
## Color the wall sinks into outside the light (multiplies the background).
@export var dark_color := Color(0.36, 0.42, 0.48)
## Color the wall takes inside the light (multiplies the background; white = untouched).
@export var light_tint := Color(0.98, 0.99, 1.0)
@export_range(0.0, 0.2, 0.005) var paper_grain := 0.012
## How much each lit area dims towards its sides (0 = evenly lit paper).
@export_range(0.0, 1.0, 0.01) var light_falloff := 0.0
## Less than 1 shows more of the wall.
@export_range(0.3, 2.0, 0.05) var camera_zoom := 0.9
## Height (m) the camera centre keeps: it follows the shadow between these two values.
@export var camera_min_height := 3.4
@export var camera_max_height := 9.0
## The opening view is the left edge of the level: the camera never scrolls further left than
## it, and the shadow stops at the left border of the screen there.
@export var lock_start_view := false
## Right end of the level (m). 0 = the end of the drawn ground (the right-most ground point).
## The camera never shows anything past it and the shadow stops at the screen's edge there.
@export var level_right_edge := 0.0
## Draws the collision boxes over the game (also F3 while playing): green = the shadow, red =
## solid silhouettes, yellow = walkable top of the ground.
@export var show_collisions := false
## Part of the painted detail layer to erase (canvas pixels), e.g. a drawn bridge that is also a
## collapsing ground and must not stay painted behind when it falls. Empty = none.
@export var details_hide_rect := Rect2()
## Size of the controllable shadow (its drawing and its body).
@export_range(0.5, 3.0, 0.05) var figure_scale := 1.0
@export_group("Awakening")
## Final iteration: the shadow starts sitting, asleep; a drop of water falls from the pipe above,
## it startles, shakes its head and stands up. No control until it has stood up.
@export var wake_sequence := true
## Where the drop forms (m, on the wall): the end of the pipe above the start.
@export var drip_origin := Vector2(-3.2, 12.4)
## Seconds asleep before the drop forms.
@export_range(0.0, 5.0, 0.1) var asleep_time := 1.6
@export_group("Fall")
## Final iteration: the fall into the hole lasts; the darkness closes in; the title appears right
## after the hole's last line (the name). Seconds each line of the hole's text stays.
@export var fall_line_time := 2.7
@export var title_hold := 2.8
@export_group("")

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

var lights: Array[SombraRunnerLight2D] = []
var casters: Array[SombraRunnerCaster2D] = []
var levers: Array[SombraRunnerLever2D] = []
var markers: Array[SombraRunnerMarker2D] = []
var hazards: Array[SombraRunnerHazard2D] = []
var grounds: Array[SombraRunnerGround2D] = []
var chaser: SombraRunnerChaser2D
## Seconds the wall light keeps stuttering after the darkness appears.
var _flicker_left := 0.0
var platforms: Array[Rect2] = []

var camera: Camera2D
var figure: Node2D
var model: SombraCharacterVisual2D
var platform_root: Node2D
var _debug: Node2D
## Ink material of the painted detail layer (soft alpha, fed the lit areas like the others).
var details_material: ShaderMaterial
var _f3_down := false
var wall_light: Node2D
var figure_material: ShaderMaterial
var wall_material: ShaderMaterial
## Chase restarts: the checkpoint where the monster appeared and the markers after it.
var chase_respawn := Vector2.INF
var message: Label
var prompt: Label
var message_timer := 0.0
var message_queue := SombraText.Queue.new()
var audio: SombraAudio
var shake := 0.0
var wake_left := 0.0
var _camera_placed := false
## True while a cinematic drives the figure (awakening, the fall): no control, no wake scaling.
var _cinematic := false
## True while the fall drives the camera.
var _fall_camera := false
## Left edge (m) of the opening view, with lock_start_view; -INF otherwise.
var _left_edge := -INF
## Right edge (m) of the level the camera may show; INF = none.
var _right_edge := INF

func _ready() -> void:
	add_to_group("sombra_game")
	SHADOW_WIDTH *= figure_scale
	SHADOW_HEIGHT *= figure_scale
	STEP_UP *= figure_scale
	STEP_DOWN *= figure_scale
	# A bigger shadow jumps proportionally higher (its run speed stays: the level spacing is tuned to it).
	JUMP_SPEED *= sqrt(figure_scale)
	_setup_input()
	for node in find_children("*", "Node2D", true, false):
		if node is SombraRunnerLight2D: lights.append(node)
		elif node is SombraRunnerCaster2D: casters.append(node)
		elif node is SombraRunnerLever2D:
			levers.append(node)
			(node as SombraRunnerLever2D).activated.connect(_on_lever.bind(node))
		elif node is SombraRunnerMarker2D: markers.append(node)
		elif node is SombraRunnerHazard2D: hazards.append(node)
		elif node is SombraRunnerGround2D: grounds.append(node)
		elif node is SombraRunnerChaser2D: chaser = node
		elif node is SombraCharacterVisual2D:
			# The limp body lying on the floor: its shadow too only shows in light.
			(node as SombraCharacterVisual2D).set_silhouette(SombraWall2D.silhouette_material())
	# Painted detail layer (the "Detalles" node): drawn in the same ink as every shadow and, like
	# them, only visible where light falls. Its shape is the alpha of the image.
	var details := get_node_or_null("Detalles")
	if details:
		details_material = SombraWall2D.new_silhouette_material()
		details_material.set_shader_parameter("soft_alpha", true)
		if details_hide_rect.has_area():
			details_material.set_shader_parameter("hide_rect", Vector4(details_hide_rect.position.x, details_hide_rect.end.x, details_hide_rect.position.y, details_hide_rect.end.y))
		for sprite in details.find_children("*", "CanvasItem", true, false):
			(sprite as CanvasItem).material = details_material
	markers.sort_custom(func(a: SombraRunnerMarker2D, b: SombraRunnerMarker2D) -> bool: return a.wall_position().x < b.wall_position().x)
	_build_wall_light()
	platform_root = Node2D.new()
	platform_root.name = "ShadowSilhouettes"
	platform_root.material = SombraWall2D.silhouette_material()
	platform_root.draw.connect(_draw_ground)
	add_child(platform_root)
	move_child(platform_root, wall_light.get_index() + 1)
	_build_figure()
	_build_camera()
	_build_ui()
	audio = SombraAudio.new()
	audio.name = "Audio"
	add_child(audio)
	audio.ambience_to(-15.0, 4.0)
	respawn = Vector2(start_x, start_y)
	_spawn(respawn)
	if wake_sequence:
		_cinematic = true
		wake_left = 9999.0
		_awaken.call_deferred()
	else:
		wake_left = wake_up_time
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

## The light on the wall: one big quad over the background, multiplied (see wall_light_2d.gdshader).
func _build_wall_light() -> void:
	wall_light = Node2D.new()
	wall_light.name = "WallLight"
	wall_light.z_index = -50
	wall_material = ShaderMaterial.new()
	wall_material.shader = load("res://shaders/wall_light_2d.gdshader")
	wall_material.set_shader_parameter("dark_color", dark_color)
	wall_material.set_shader_parameter("light_tint", light_tint)
	wall_material.set_shader_parameter("grain", paper_grain)
	wall_material.set_shader_parameter("falloff", light_falloff)
	wall_light.material = wall_material
	wall_light.draw.connect(func() -> void:
		var bounds := _level_bounds_px().grow(4000.0)
		wall_light.draw_rect(bounds, Color.WHITE))
	add_child(wall_light)

func _level_bounds_px() -> Rect2:
	var bounds := Rect2()
	for light in lights:
		var r := SombraWall2D.rect_to_px(light.get_rect())
		bounds = r if bounds.size == Vector2.ZERO else bounds.merge(r)
	return bounds

func _build_figure() -> void:
	figure = Node2D.new()
	figure.name = "ControllableShadow"
	figure.z_index = 10
	figure.scale = Vector2.ONE * figure_scale
	add_child(figure)
	var scene: PackedScene = load("res://scenes/characters/protagonist_visual_2d.tscn")
	model = scene.instantiate() as SombraCharacterVisual2D
	figure.add_child(model)
	# Its own copy of the silhouette shader, so it can fade on its own (waking up, dying).
	figure_material = SombraWall2D.new_silhouette_material()
	model.set_silhouette(figure_material)

func _build_camera() -> void:
	camera = Camera2D.new()
	camera.name = "Camera"
	camera.zoom = Vector2.ONE * camera_zoom
	add_child(camera)
	camera.make_current()
	if lock_start_view:
		var half_view := get_viewport_rect().size.x * 0.5 / camera_zoom / SombraWall2D.PPM
		_left_edge = level_left_edge
		# The right edge: the end of the drawn level (or `level_right_edge` if set).
		_right_edge = level_right_edge if level_right_edge > 0.0 else _ground_right_end()
		if _right_edge < INF: _right_edge = maxf(_right_edge, _left_edge + half_view * 2.0)

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 3
	add_child(layer)
	message = _make_label(Vector4(0.15, 0.85, 0.06, 0.14), 23, Color(0.12, 0.09, 0.08))
	# Final iteration 2: subtitles at the bottom here too (over the dark ground), same style.
	SombraText.style_subtitle(message)
	layer.add_child(message)
	prompt = _make_label(Vector4(0.3, 0.7, 0.86, 0.94), 19, Color(0.16, 0.12, 0.1))
	prompt.visible = false
	layer.add_child(prompt)

## Dark ink letters with a pale halo: readable both on the lit wall and in the dark.
func _make_label(anchors: Vector4, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.anchor_left = anchors.x
	label.anchor_right = anchors.y
	label.anchor_top = anchors.z
	label.anchor_bottom = anchors.w
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.96, 0.93, 0.86, 0.85))
	label.add_theme_constant_override("outline_size", 7)
	return label

func _show_message(text: String, seconds: float = 3.0) -> void:
	message_queue.show(text, seconds)
	message.text = message_queue.current
	message_timer = seconds

# ---------------------------------------------------------------------------------------------
func _process(delta: float) -> void:
	_flicker_left = maxf(0.0, _flicker_left - delta)
	message.text = message_queue.update(delta)
	_rebuild_platforms()
	SombraHintTrigger2D.focus_position = Vector2(shadow_x, shadow_y)
	_update_camera(delta)
	_update_reveal()
	if Input.is_physical_key_pressed(KEY_F3) != _f3_down:
		_f3_down = not _f3_down
		if _f3_down: show_collisions = not show_collisions
	_update_debug()
	if dead or finished or _cinematic: return
	var lever := _lever_in_reach()
	prompt.text = "E   Pull the lever" if lever else ""
	if Input.is_action_just_pressed("interact") and lever: lever.activate()
	if Input.is_action_just_pressed("restart_room"): _die("You woke up... blah blah blah. Now do it right.||Haven't we lived through this before?||Wow... déjà vu.")

func _physics_process(delta: float) -> void:
	if dead or finished: return
	_move_shadow(delta)
	_check_markers()
	_check_hazards()
	if chase_active and chaser:
		chaser.advance(delta, shadow_x)
		shake = maxf(shake, 0.04)
		if chaser.front_x() > shadow_x - SHADOW_WIDTH * 0.5:
			_die("Next time let's run faster, okay?||And there goes our savior.", true)

func _move_shadow(delta: float) -> void:
	var awake := wake_left <= 0.0
	wake_left = maxf(0.0, wake_left - delta)
	var input := Input.get_axis("move_left", "move_right") if awake else 0.0
	vx = input * RUN_SPEED
	if absf(input) > 0.1: facing = signf(input)
	if awake and Input.is_action_just_pressed("jump") and grounded:
		vy = JUMP_SPEED
		grounded = false
		audio.play("shadow_jump", -17.0)
	vy -= GRAVITY * delta
	# Horizontal: blocked by solid silhouettes; on the ground, never into darkness.
	var old_x := shadow_x
	shadow_x += vx * delta
	for rect in platforms:
		if _overlaps(rect, shadow_x, shadow_y):
			# Walking into its side: stop against it. Already under/inside it (a rise of the ground
			# lifted the head into it): just don't move, never jump to the far side.
			if old_x + SHADOW_WIDTH * 0.5 <= rect.position.x + 0.02: shadow_x = rect.position.x - SHADOW_WIDTH * 0.5
			elif old_x - SHADOW_WIDTH * 0.5 >= rect.end.x - 0.02: shadow_x = rect.end.x + SHADOW_WIDTH * 0.5
			else: shadow_x = old_x
	# The left border of the screen at the start of the level is a wall.
	shadow_x = maxf(shadow_x, _left_edge + SHADOW_WIDTH * 0.5)
	shadow_x = minf(shadow_x, _right_edge - SHADOW_WIDTH * 0.5)
	# A rise of the drawn ground taller than a step is a wall.
	if absf(vx) > 0.0 and _ground_at(shadow_x + signf(vx) * SHADOW_WIDTH * 0.25) > shadow_y + STEP_UP:
		shadow_x = old_x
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
	# The lit ground: land on it, walk up small steps and slopes, stick to it going down.
	var ground := _ground_at(shadow_x)
	if ground > -INF and vy <= 0.0 and not grounded:
		var reach_up := STEP_UP if was_grounded else 0.02
		var reach_down := STEP_DOWN if was_grounded else 0.0
		if old_y >= ground - reach_up and shadow_y <= ground + reach_down:
			shadow_y = ground
			vy = 0.0
			grounded = true
	# Swept contact (iteration 8): in the air the ground under the feet changes with x too. Moving
	# onto a rising slope, the surface at the new x can be above last frame's feet although the
	# shadow was clearly over the ground: the test above then never matched and the shadow sank
	# through the slope. If the feet were on or above the surface last frame and are now below it
	# by no more than a walkable rise, they crossed the surface this frame: stand on it.
	if ground > -INF and not grounded and shadow_y < ground:
		var ground_before := _ground_at(old_x)
		var was_above := ground_before > -INF and old_y >= ground_before - 0.02
		if was_above and ground - shadow_y <= STEP_UP + absf(vy) * delta + 0.02:
			shadow_y = ground
			if vy <= 0.0:
				vy = 0.0
				grounded = true
	_recover_if_embedded(delta)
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
	if shadow_y < _fall_limit(shadow_x):
		if exit: _finish(exit)
		else: _die("Nope, not that way.||Try to make it to the other side next time.||Tired of jumping?")
		return
	# A jump across a dark gap lasts ~0.6 s; only lingering in darkness dissolves the shadow.
	if dark_time > DARK_GRACE and exit == null:
		_die("No light, no shadow... Start over.||Try to go faster, the light is going out.||Tell me it wasn't you who turned off the light.")
		return
	_place_figure()

## Safety net, not the fix: the drawn ground has no overhangs (only its top edge counts), so feet
## below the top edge at an x where it exists are always inside it. That can only come from
## something outside the movement (a collapsing ground resetting under the shadow, a level edit).
## After a few frames inside, the shadow is put back where it last stood safely.
var _last_safe := Vector2.INF
var _embedded_time := 0.0
var recoveries := 0

func _recover_if_embedded(delta: float) -> void:
	var ground := _ground_at(shadow_x)
	if grounded and ground > -INF and absf(shadow_y - ground) < 0.05:
		_last_safe = Vector2(shadow_x, shadow_y)
	if ground > -INF and shadow_y < ground - STEP_UP - 0.1:
		_embedded_time += delta
		if _embedded_time > 0.1 and _last_safe != Vector2.INF:
			recoveries += 1
			push_warning("Shadow found inside the ground at (%.2f, %.2f): recovered to %s" % [shadow_x, shadow_y, _last_safe])
			shadow_x = _last_safe.x
			shadow_y = _last_safe.y
			vx = 0.0
			vy = 0.0
			grounded = true
			_embedded_time = 0.0
	else:
		_embedded_time = 0.0

func _place_figure() -> void:
	figure.position = SombraWall2D.to_px(Vector2(shadow_x, shadow_y))
	if _cinematic: return
	if not model.update_side_motion(vx, grounded, vy):
		model.scale.x = facing
	# Waking up: the shadow rises from the floor and darkens as it gathers itself.
	var t := 1.0 - (wake_left / wake_up_time if wake_up_time > 0.0 else 0.0)
	var rise := ease(clampf(t * 1.6, 0.0, 1.0), 0.4)
	model.scale.y = lerpf(0.25, 1.0, rise)
	figure_material.set_shader_parameter("fade", clampf(t * 2.0, 0.0, 1.0) if not dead else 0.0)

func _update_camera(delta: float) -> void:
	if _fall_camera: return
	# Looks ahead while exploring; in the chase it holds back so the monster looms behind.
	var ahead := 0.4 if chase_active else 2.2 * facing
	var target := SombraWall2D.to_px(Vector2(shadow_x + ahead, clampf(shadow_y + 2.0 * figure_scale, camera_min_height, camera_max_height)))
	# Never further left than the opening view.
	var half_px := get_viewport_rect().size.x * 0.5 / camera_zoom
	if _left_edge > -INF: target.x = maxf(target.x, _left_edge * SombraWall2D.PPM + half_px)
	if _right_edge < INF: target.x = minf(target.x, _right_edge * SombraWall2D.PPM - half_px)
	if not _camera_placed:
		camera.position = target
		_camera_placed = true
	camera.position = camera.position.lerp(target, minf(1.0, delta * 3.0))
	if _left_edge > -INF: camera.position.x = maxf(camera.position.x, _left_edge * SombraWall2D.PPM + half_px)
	if _right_edge < INF: camera.position.x = minf(camera.position.x, _right_edge * SombraWall2D.PPM - half_px)
	shake = maxf(0.0, shake - delta * 0.6)
	camera.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake * SombraWall2D.PPM
	# The tremor never uncovers what lies outside the level either.
	if _left_edge > -INF: camera.offset.x = maxf(camera.offset.x, _left_edge * SombraWall2D.PPM + half_px - camera.position.x)
	if _right_edge < INF: camera.offset.x = minf(camera.offset.x, _right_edge * SombraWall2D.PPM - half_px - camera.position.x)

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

## Solid silhouettes are platforms only where a lit area covers them.
func _rebuild_platforms() -> void:
	platforms.clear()
	for caster in casters:
		if not caster.solid or not caster.is_visible_in_tree(): continue
		var rect := caster.get_rect()
		for light in lights:
			if not light.lit: continue
			var lit_part := rect.intersection(light.get_rect())
			if lit_part.size.x < 0.05 or lit_part.size.y < 0.05: continue
			platforms.append(lit_part)
	platform_root.queue_redraw()

## Height of the lit ground under x (meters), or -INF. With SombraRunnerGround2D nodes in the scene
## the ground is their drawn top edge; without any, the old straight floor line of every light
## with `has_floor`. Ground only counts where a lit area covers it.
func _ground_at(x: float) -> float:
	var best := -INF
	if grounds.is_empty():
		for light in lights:
			if not light.lit or not light.has_floor: continue
			var r := light.get_rect()
			if x >= r.position.x and x <= r.end.x: best = maxf(best, r.position.y)
		return best
	for g in grounds:
		var s := g.surface_y(x)
		if s > best and _zone_at(x, s + 0.05).size.x > 0.0: best = s
	return best

## Below this height (meters) the shadow has fallen into a pit: the bottom of the light here.
func _fall_limit(x: float) -> float:
	var bottom := INF
	for light in lights:
		var r := light.get_rect()
		if x >= r.position.x and x <= r.end.x: bottom = minf(bottom, r.position.y)
	return (0.0 if bottom == INF else bottom) - FALL_DEPTH

## Without drawn ground: the old straight floor, a dark mass under every lit floor.
func _draw_ground() -> void:
	if not grounds.is_empty(): return
	for light in lights:
		if not light.lit or not light.has_floor: continue
		var r := light.get_rect()
		var mass := Rect2(r.position.x - 0.6, r.position.y + light.visual_bottom, r.size.x + 1.2, -light.visual_bottom)
		platform_root.draw_rect(SombraWall2D.rect_to_px(mass), SombraWall2D.INK)

## Lit areas (extended down to their visual bottom) reveal every silhouette and light the wall.
## Only the areas near the camera are sent (the shaders take MAX_ZONES).
func _update_reveal() -> void:
	var view_x := camera.position.x / SombraWall2D.PPM
	var reach := 640.0 / (SombraWall2D.PPM * camera_zoom) + 6.0
	var raw: Array[Vector4] = []
	var power: Array[float] = []
	var sorted := lights.filter(func(l: SombraRunnerLight2D) -> bool: return l.lit)
	sorted.sort_custom(func(a: SombraRunnerLight2D, b: SombraRunnerLight2D) -> bool: return a.get_rect().position.x < b.get_rect().position.x)
	for light: SombraRunnerLight2D in sorted:
		var r := light.get_rect()
		if r.end.x < view_x - reach or r.position.x > view_x + reach: continue
		var ppm := SombraWall2D.PPM
		var z := Vector4(r.position.x * ppm, r.end.x * ppm, -r.end.y * ppm, -(r.position.y + light.visual_bottom) * ppm)
		# Touching areas of the same height and strength become one, so no seam shows between them.
		if not raw.is_empty():
			var last: Vector4 = raw[-1]
			if z.x <= last.y + 4.0 and absf(z.z - last.z) < 0.5 and absf(z.w - last.w) < 0.5 and is_equal_approx(power[-1], light.strength):
				raw[-1] = Vector4(last.x, maxf(last.y, z.y), last.z, last.w)
				continue
		if raw.size() < MAX_ZONES:
			raw.append(z)
			# When the darkness arrives the wall's light stutters.
			var flick := 1.0 if _flicker_left <= 0.0 else (0.2 + 0.8 * float(randf() > 0.45))
			power.append(light.strength * flick)
	var count := raw.size()
	while raw.size() < MAX_ZONES:
		raw.append(Vector4.ZERO)
		power.append(0.0)
	for m in [SombraWall2D.silhouette_material(), figure_material, wall_material, details_material]:
		if m == null: continue
		m.set_shader_parameter("zones", raw)
		m.set_shader_parameter("zone_count", count)
		m.set_shader_parameter("zone_strength", power)

func _lever_in_reach() -> SombraRunnerLever2D:
	var center := Vector2(shadow_x, shadow_y + SHADOW_HEIGHT * 0.5)
	for lever in levers:
		if lever.in_reach(center) and _zone_at(center.x, center.y).size.x > 0.0: return lever
	return null

func _on_lever(lever: SombraRunnerLever2D) -> void:
	audio.play("lever_pull", -4.0)
	audio.play("gate_open", -6.0)
	get_tree().call_group("sombra_hint", "notify_event", "lever")
	if lever.activation_message != "": _show_message(lever.activation_message, 2.6)

func _check_markers() -> void:
	for marker in markers:
		var at := marker.wall_position()
		if marker.fired or shadow_x < at.x: continue
		match marker.kind:
			SombraRunnerMarker2D.Kind.CHECKPOINT:
				marker.fired = true
				respawn = at
			SombraRunnerMarker2D.Kind.MESSAGE:
				marker.fired = true
				_show_message(marker.text, 3.5)
			SombraRunnerMarker2D.Kind.CHASE_START:
				marker.fired = true
				_start_chase(marker.text)

func _start_chase(text: String) -> void:
	if chaser == null: return
	# Dying from here on replays the whole chase from this moment (see _die).
	chase_respawn = respawn
	chase_active = true
	chaser.start(shadow_x)
	shake = 0.7
	_flicker_left = 1.8
	audio.play("monster_alert", -2.0)
	audio.play("monster_growl", -1.0)
	var game := get_node_or_null("/root/GameState")
	if game: game.chasers = 1
	_start_chase_music()
	_show_message(text if text != "" else "RUN!", 3.0)

var _chase_music: AudioStreamPlayer

func _start_chase_music() -> void:
	if get_node_or_null("/root/Music"): return   # the adaptive music plays the chase layer
	if _chase_music == null:
		_chase_music = AudioStreamPlayer.new()
		_chase_music.stream = load("res://assets/audio/chase_loop.wav") if ResourceLoader.exists("res://assets/audio/chase_loop.wav") else null
		add_child(_chase_music)
		_chase_music.finished.connect(func() -> void: if chase_active: _chase_music.play())
	_chase_music.volume_db = -8.0
	if _chase_music.stream: _chase_music.play()

func _exit_marker_at(x: float) -> SombraRunnerMarker2D:
	for marker in markers:
		if marker.kind == SombraRunnerMarker2D.Kind.EXIT and absf(x - marker.wall_position().x) < marker.width * 0.5: return marker
	return null

func _check_hazards() -> void:
	var center := Vector2(shadow_x, shadow_y + SHADOW_HEIGHT * 0.5)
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
	var tear := create_tween()
	tear.tween_method(func(v: float) -> void: figure_material.set_shader_parameter("fade", v), 1.0, 0.0, 0.25)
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
			if light.wall_position().x > respawn.x: light.reset_state()
	for marker in markers:
		if marker.wall_position().x > respawn.x: marker.reset_state()
	for lever in levers:
		if lever.wall_position().x > respawn.x: lever.reset_state()
	for caster in casters:
		if caster.wall_position().x > respawn.x - 2.0: caster.reset_state()
	dead = false
	_spawn(respawn)

func _spawn(at: Vector2) -> void:
	shadow_x = at.x
	# Never inside the drawn ground: a respawn point below its top edge appears on the surface.
	var ground := _ground_at(at.x)
	shadow_y = (maxf(at.y, ground) if ground > -INF else at.y) + 0.3
	_last_safe = Vector2.INF
	_embedded_time = 0.0
	vx = 0.0
	vy = 0.0
	grounded = false
	dark_time = 0.0
	# Only the very first appearance wakes up slowly (_ready sets it after this call).
	wake_left = 0.0
	figure.visible = true
	_place_figure()
	_camera_placed = false
	_update_camera(0.0)

func _finish(marker: SombraRunnerMarker2D) -> void:
	finished = true
	_cinematic = true
	var was_chased := chase_active and chaser != null
	chase_active = false
	audio.play("fall_whoosh", -2.0)
	message_queue.clear()
	var game := get_node_or_null("/root/GameState")
	if game: game.chasers = 0
	if _chase_music: _chase_music.stop()
	# The stain does not vanish when the shadow escapes into the hole: it goes on and eats the
	# wall above while the shadow falls.
	if was_chased: chaser.devour_all()
	elif chaser: chaser.stop()
	var music := get_node_or_null("/root/Music")
	# --- The fall (final iteration): the camera goes down with the shadow, which tumbles and
	# shrinks into the depth; streaks rush up past it; the darkness closes in; the hole's lines are
	# said one by one and the title appears right after the last one (the name).
	_fall_camera = true
	var lines := SombraText.lines(marker.text)
	var dark_layer := CanvasLayer.new()
	dark_layer.layer = 2
	add_child(dark_layer)
	var dark := ColorRect.new()
	dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dark_mat := ShaderMaterial.new()
	dark_mat.shader = load("res://shaders/fall_darkness.gdshader")
	dark.material = dark_mat
	dark_layer.add_child(dark)
	var streaks := _make_fall_streaks(dark_layer)
	var total := fall_line_time * maxf(1.0, float(lines.size())) + 0.6
	var line_index := -1
	var t := 0.0
	var fall_speed := 0.0
	var start_cam := camera.position
	var depth := 0.0
	while is_inside_tree() and t < total:
		var dt := get_process_delta_time()
		t += dt
		fall_speed = minf(fall_speed + 18.0 * dt, 16.0)
		depth += fall_speed * dt
		# The figure falls, turns over slowly and gets smaller (it falls away from us, deep).
		var away := clampf(t / total, 0.0, 1.0)
		figure.position.y += fall_speed * dt * SombraWall2D.PPM * 0.55
		figure.rotation = sin(t * 0.9) * 0.6 + t * 0.35
		figure.scale = Vector2.ONE * figure_scale * lerpf(1.0, 0.35, ease(away, 0.6))
		camera.position = camera.position.lerp(Vector2(start_cam.x, figure.position.y - 60.0), minf(1.0, dt * 3.5))
		dark_mat.set_shader_parameter("progress", smoothstep(0.05, 1.0, away))
		_move_fall_streaks(streaks, dt, fall_speed)
		if music: music.set_darkness(0.4 + away * 0.6)
		var wanted := int((t - 0.3) / fall_line_time)
		if wanted != line_index and wanted >= 0 and wanted < lines.size():
			line_index = wanted
			_show_message(lines[line_index], fall_line_time)

		await get_tree().process_frame
	if not is_inside_tree(): return
	message.text = ""
	devoured = true
	# Black. The title, clean. Then the fall goes on into the body tutorial.
	var card := (load("res://scenes/ui/title_card.tscn") as PackedScene).instantiate()
	add_child(card)
	var logo := card.get_node("Logo") as Control
	var tw := create_tween()
	tw.tween_interval(0.5)
	tw.tween_property(logo, "modulate:a", 1.0, 1.4).set_trans(Tween.TRANS_SINE)
	tw.tween_interval(title_hold)
	tw.tween_property(logo, "modulate:a", 0.0, 1.0)
	await tw.finished
	if not is_inside_tree(): return
	audio.play("fall_whoosh", -6.0)
	if game: game.go_to(marker.next_sequence, 0.6)

## A few dark streaks and fragments rushing up past the falling shadow (screen space).
func _make_fall_streaks(layer: CanvasLayer) -> Array[Control]:
	var result: Array[Control] = []
	var size := get_viewport_rect().size
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in range(14):
		var r := ColorRect.new()
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var w := rng.randf_range(2.0, 7.0) if i < 10 else rng.randf_range(10.0, 26.0)
		r.size = Vector2(w, rng.randf_range(60.0, 220.0) if i < 10 else w * rng.randf_range(0.6, 1.4))
		r.position = Vector2(rng.randf_range(0.05, 0.95) * size.x, rng.randf_range(0.0, 1.2) * size.y)
		r.color = Color(0.08, 0.09, 0.12, rng.randf_range(0.25, 0.6))
		r.set_meta("speed", rng.randf_range(0.7, 1.6))
		layer.add_child(r)
		layer.move_child(r, 0)
		result.append(r)
	return result

func _move_fall_streaks(streaks: Array[Control], dt: float, speed: float) -> void:
	var size := get_viewport_rect().size
	for r in streaks:
		r.position.y -= speed * 55.0 * float(r.get_meta("speed")) * dt
		if r.position.y + r.size.y < 0.0:
			r.position.y = size.y + randf() * 120.0
			r.position.x = randf_range(0.05, 0.95) * size.x

## The awakening (final iteration): sitting, asleep; a drop falls from the pipe above; the shadow
## startles, shakes its head and stands up; then the opening line and the controls.
func _awaken() -> void:
	var feet := figure.position
	model.scale.x = facing
	figure_material.set_shader_parameter("fade", 1.0)
	# The camera presents the scene closer: the pipe and the sleeping shadow in one frame.
	_fall_camera = true
	var play_zoom := camera.zoom
	var play_pos := camera.position
	var pipe_px := SombraWall2D.to_px(drip_origin)
	camera.zoom = play_zoom * 1.18
	camera.position = Vector2((pipe_px.x + feet.x) * 0.5 + 40.0, lerpf(pipe_px.y, feet.y, 0.48))
	# Never further left than the opening view (the pipe is near the level's left end).
	if _left_edge > -INF: camera.position.x = maxf(camera.position.x, _left_edge * SombraWall2D.PPM + get_viewport_rect().size.x * 0.5 / camera.zoom.x)
	# Sitting, slumped forward, breathing.
	var seated := Vector2(1.12, 0.56) * figure_scale
	figure.scale = seated
	figure.rotation = 0.1
	var t := 0.0
	while t < asleep_time and is_inside_tree():
		t += get_process_delta_time()
		figure.scale = seated + Vector2(0.0, sin(t * 2.4) * 0.025 * figure_scale)
		await get_tree().process_frame
	# The drop: it swells at the end of the pipe, lets go, falls and bursts on the ground beside it.
	var drop := _make_drop()
	var start := SombraWall2D.to_px(drip_origin)
	drop.position = start
	drop.scale = Vector2.ZERO
	var grow := create_tween()
	grow.tween_property(drop, "scale", Vector2.ONE, 0.7).set_trans(Tween.TRANS_SINE)
	await grow.finished
	var ground_y := _ground_at(drip_origin.x)
	var target := SombraWall2D.to_px(Vector2(drip_origin.x, ground_y if ground_y > -INF else start_y))
	# Right over the sleeping shadow: the drop lands on its head (seated height).
	if absf(drip_origin.x - shadow_x) < 1.2:
		target = SombraWall2D.to_px(Vector2(shadow_x, shadow_y + SHADOW_HEIGHT * 0.56))
	var vy_px := 0.0
	while drop.position.y < target.y and is_inside_tree():
		var dt := get_process_delta_time()
		vy_px += 25.0 * SombraWall2D.PPM * dt
		drop.position.y += vy_px * dt
		figure.scale = seated + Vector2(0.0, sin(Time.get_ticks_msec() * 0.0024) * 0.025 * figure_scale)
		await get_tree().process_frame
	drop.queue_free()
	_splash(target)
	# Startled: a jolt, then it shakes its head, looking toward the sound and back.
	var jolt := create_tween()
	jolt.tween_property(figure, "scale", Vector2(1.0, 0.7) * figure_scale, 0.08)
	jolt.tween_property(figure, "rotation", -0.06, 0.08)
	await jolt.finished
	await get_tree().create_timer(0.35).timeout
	var look := signf(drip_origin.x - shadow_x)
	if look != 0.0: model.scale.x = look
	var shakehead := create_tween()
	for i in range(3):
		shakehead.tween_property(figure, "rotation", 0.13, 0.09)
		shakehead.tween_property(figure, "rotation", -0.13, 0.09)
	shakehead.tween_property(figure, "rotation", 0.0, 0.08)
	await shakehead.finished
	await get_tree().create_timer(0.25).timeout
	model.scale.x = facing
	# It gets up: a push, a small overshoot, standing.
	var rise := create_tween()
	rise.tween_property(figure, "scale", Vector2(0.92, 1.08) * figure_scale, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	rise.tween_property(figure, "scale", Vector2.ONE * figure_scale, 0.25).set_trans(Tween.TRANS_SINE)
	await rise.finished
	figure.position = feet
	# Back to the playing frame, eased; control returns once it is there.
	var back := create_tween().set_parallel(true)
	back.tween_property(camera, "zoom", play_zoom, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	back.tween_property(camera, "position", play_pos, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await back.finished
	if finished: return
	_fall_camera = false
	_cinematic = false
	wake_left = 0.0
	_show_message(opening_message, 5.0)

## The water drop: a small bright teardrop (drawn, not ink: it catches the light).
func _make_drop() -> Node2D:
	# Final iteration 2: the drop is a SHADOW like everything on this wall — drawn in the same ink
	# (the silhouette material), only visible where the light falls.
	var drop := Node2D.new()
	drop.z_index = 12
	drop.material = SombraWall2D.silhouette_material()
	drop.draw.connect(func() -> void:
		var r := 0.16 * SombraWall2D.PPM
		drop.draw_circle(Vector2(0, r * 0.4), r, Color.WHITE)
		drop.draw_colored_polygon(PackedVector2Array([Vector2(-r * 0.85, 0.15 * r), Vector2(0, -r * 1.8), Vector2(r * 0.85, 0.15 * r)]), Color.WHITE))
	add_child(drop)
	return drop

func _splash(at: Vector2) -> void:
	var p := CPUParticles2D.new()
	p.position = at
	p.z_index = 12
	p.emitting = false
	p.one_shot = true
	p.amount = 14
	p.lifetime = 0.45
	p.explosiveness = 1.0
	p.direction = Vector2(0, -1)
	p.spread = 70.0
	p.initial_velocity_min = 60.0
	p.initial_velocity_max = 150.0
	p.gravity = Vector2(0, 900)
	p.scale_amount_min = 2.0
	p.scale_amount_max = 4.0
	p.color = Color.WHITE
	p.material = SombraWall2D.silhouette_material()
	add_child(p)
	p.emitting = true
	get_tree().create_timer(1.0).timeout.connect(p.queue_free)

## True once the stain has eaten the whole view after the fall into the hole.
var devoured := false

## Called by monsters in other sequences; unused here but keeps the group contract.
func on_player_caught(_monster: Node) -> void:
	_die("Great. It caught you. Remember you can hide.||Say goodbye to your soul.", true)

# ---------------------------------------------------------------------------------------------
## Collision view (show_collisions / F3).
func _update_debug() -> void:
	if not show_collisions:
		if _debug: _debug.visible = false
		return
	if _debug == null:
		_debug = Node2D.new()
		_debug.name = "CollisionDebug"
		_debug.z_index = 100
		_debug.draw.connect(_draw_debug)
		add_child(_debug)
	_debug.visible = true
	_debug.queue_redraw()

func _draw_debug() -> void:
	var line := 2.0 / camera_zoom
	for rect in platforms:
		_debug.draw_rect(SombraWall2D.rect_to_px(rect), Color(1, 0.2, 0.2, 0.25))
		_debug.draw_rect(SombraWall2D.rect_to_px(rect), Color(1, 0.2, 0.2), false, line)
	var body := Rect2(shadow_x - SHADOW_WIDTH * 0.5, shadow_y, SHADOW_WIDTH, SHADOW_HEIGHT)
	_debug.draw_rect(SombraWall2D.rect_to_px(body), Color(0.2, 1, 0.3, 0.25))
	_debug.draw_rect(SombraWall2D.rect_to_px(body), Color(0.2, 1, 0.3), false, line)
	var view_x := camera.position.x / SombraWall2D.PPM
	var reach := get_viewport_rect().size.x * 0.5 / camera_zoom / SombraWall2D.PPM + 1.0
	var pts := PackedVector2Array()
	var x := view_x - reach
	while x <= view_x + reach:
		var g := _ground_at(x)
		if g > -INF: pts.append(SombraWall2D.to_px(Vector2(x, g)))
		elif pts.size() > 1:
			_debug.draw_polyline(pts, Color(1, 0.9, 0.2), line)
			pts = PackedVector2Array()
		else: pts = PackedVector2Array()
		x += 0.1
	if pts.size() > 1: _debug.draw_polyline(pts, Color(1, 0.9, 0.2), line)

## Right-most point (m) of every drawn ground polygon: where the designed level ends.
func _ground_right_end() -> float:
	var best := -INF
	for g in grounds:
		for p in g.polygon:
			best = maxf(best, SombraWall2D.to_m(g.global_transform * p).x)
	return best if best > -INF else INF
