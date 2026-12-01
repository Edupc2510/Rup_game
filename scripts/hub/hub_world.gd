extends Node3D
## SEQUENCE 3 — The underground crater (scenes/sequences/s3_underground_hub.tscn): a small open
## world explored with the body. Everything is authored in the scene; this script only drives the
## body, the follow camera, interactions and deaths:
## - SombraSpawnPoint: where the body appears (GameState.hub_spawn picks one, "arrival" first).
## - SombraSequenceDoor: entrances to the installations and the central core (E).
## - SombraHideSpot: lockers and wrecks to hide from the monster (E).
## - SombraMonster: the patrolling Extractor. Caught = back to the last spawn point.
## - SombraHazard / SombraHintTrigger: as everywhere else.
## The shadow cannot be released here: the crater has no surface that holds a silhouette.

const BODY_SPEED := 3.8
## Noise per second of walking (the monster only fills its meter with it when nearby).
const FOOTSTEP_NOISE := 15.0
## Follow camera behind the body's back (iteration 8): A/D (and the arrow keys) turn the body,
## W walks forward, S steps back; the camera eases in behind it, so the body is always seen
## from behind. Low and slightly tilted: the crater horizon and the central tower stay in frame.
## Height matches the levels' camera (SombraRoom.front_camera_height): keep both in step.
## Was (0, 5.0, 10.0) / 2.4, then (0, 3.9, 8.2) / 2.1.
const CAMERA_OFFSET := Vector3(0, 3.4, 7.2)
const CAMERA_LOOK_HEIGHT := 1.9
## Turning speed (rad/s) of A/D, how fast the camera swings in behind, and the backward pace.
const TURN_SPEED := 2.4
const CAMERA_FOLLOW := 3.5
const BACK_SPEED_FACTOR := 0.55
## Distances (m) at which the giant starts to and fully takes over the framing.
const PRESENCE_FAR := 42.0
const PRESENCE_NEAR := 16.0

@export_multiline var star_complete_message := "Los dos fragmentos se buscan en tu tela... y se funden. La estrella vuelve a estar entera."

var body: CharacterBody3D
var model: Node3D
var camera: Camera3D
var cam_angle := 0.0
var cam_target := 0.0
var prompt: Label
var message: Label
var message_timer := 0.0
var audio: SombraAudio
var hiding_in: SombraHideSpot
var spawn: SombraSpawnPoint
var dying := false
var step_distance := 0.0
var idle_phase := 0.0
## Camera tremor from the giant's footfalls (see on_monster_footfall); decays in a fraction of a second.
var tremor := 0.0
## 0..1: how much the nearby giant pulls the camera framing (see _update_camera).
var presence := 0.0
## The edge-of-screen darkness (devouring_darkness.gdshader) and how far it reaches at its worst.
var _dread_mat: ShaderMaterial
const DREAD_MAX := 0.42
var _tremor_clock := 0.0

func _ready() -> void:
	add_to_group("sombra_game")
	_setup_input()
	_build_body()
	_build_camera()
	_build_ui()
	audio = SombraAudio.new()
	audio.name = "Audio"
	add_child(audio)
	audio.ambience_to(-20.0, 3.0)
	# The cold wind of the open world (CC0, assets/audio/external/CREDITS.md).
	_loop_path("res://assets/audio/external/cold_wind.wav", -20.0)
	spawn = _pick_spawn()
	_place_at_spawn()
	var game := get_node_or_null("/root/GameState")
	if spawn and spawn.arrival_message != "": _show_message(spawn.arrival_message, 5.0)
	if game and game.has_star() and not game.learned_hints.has("star_complete"):
		game.learn_hint("star_complete")
		_show_message(star_complete_message, 6.0)
		audio.play("star_combine", -4.0)
	for door in get_tree().get_nodes_in_group("sombra_sequence_door"): door.refresh_visuals()

func _setup_input() -> void:
	var actions := {"move_forward": [KEY_W], "move_back": [KEY_S], "move_left": [KEY_A], "move_right": [KEY_D],
		"jump": [KEY_SPACE], "shadow_switch": [KEY_Q], "interact": [KEY_E], "restart_room": [KEY_R],
		"camera_left": [KEY_LEFT], "camera_right": [KEY_RIGHT]}
	for action in actions:
		if not InputMap.has_action(action): InputMap.add_action(action)
		for keycode in actions[action]:
			var event := InputEventKey.new()
			event.physical_keycode = keycode
			if not InputMap.action_has_event(action, event): InputMap.action_add_event(action, event)

func _build_body() -> void:
	body = CharacterBody3D.new()
	body.name = "PhysicalPlush"
	body.floor_snap_length = 0.4
	body.floor_max_angle = deg_to_rad(40.0)
	body.collision_mask = 3
	add_child(body)
	body.add_to_group("sombra_player")
	body.add_to_group("plate_presser")
	var collider := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.38
	capsule.height = 1.45
	collider.shape = capsule
	collider.position.y = 0.73
	body.add_child(collider)
	var scene: PackedScene = load("res://scenes/characters/protagonist_visual.tscn")
	if scene:
		model = scene.instantiate()
		model.name = "ProtagonistVisual"
		body.add_child(model)

func _build_camera() -> void:
	camera = Camera3D.new()
	camera.fov = 48.0
	camera.far = 260.0
	add_child(camera)
	camera.make_current()

func _build_ui() -> void:
	# The Extractor's darkness at the edges of the screen: it grows as you walk into its reach
	# (warning before any detection) and turns red when its sensor starts to fill.
	var dread_layer := CanvasLayer.new()
	dread_layer.layer = 0
	add_child(dread_layer)
	var dread := ColorRect.new()
	dread.set_anchors_preset(Control.PRESET_FULL_RECT)
	dread.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dread_mat = ShaderMaterial.new()
	_dread_mat.shader = load("res://shaders/devouring_darkness.gdshader")
	dread.material = _dread_mat
	dread_layer.add_child(dread)
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	prompt = Label.new()
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.anchor_left = 0.25
	prompt.anchor_right = 0.75
	prompt.anchor_top = 0.86
	prompt.anchor_bottom = 0.94
	prompt.add_theme_font_size_override("font_size", 18)
	prompt.add_theme_color_override("font_color", Color(0.83, 0.77, 0.64))
	prompt.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 1))
	root.add_child(prompt)
	message = Label.new()
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.autowrap_mode = TextServer.AUTOWRAP_WORD
	message.anchor_left = 0.15
	message.anchor_right = 0.85
	message.anchor_top = 0.72
	message.anchor_bottom = 0.84
	message.add_theme_font_size_override("font_size", 20)
	message.add_theme_color_override("font_color", Color(0.95, 0.7, 0.43))
	message.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 1))
	root.add_child(message)
	if ResourceLoader.exists("res://scenes/ui/stealth_meter.tscn"):
		root.add_child((load("res://scenes/ui/stealth_meter.tscn") as PackedScene).instantiate())

func _show_message(text: String, seconds: float = 3.0) -> void:
	message.text = text
	message_timer = seconds

func _pick_spawn() -> SombraSpawnPoint:
	var game := get_node_or_null("/root/GameState")
	var wanted: String = game.hub_spawn if game and game.hub_spawn != "" else "cave"
	var fallback: SombraSpawnPoint
	for node in find_children("*", "Marker3D", true, false):
		if node is SombraSpawnPoint:
			if (node as SombraSpawnPoint).spawn_id == wanted: return node
			if fallback == null or (node as SombraSpawnPoint).spawn_id == "arrival": fallback = node
	return fallback

func _place_at_spawn() -> void:
	if spawn:
		body.global_position = spawn.global_position
		var forward := -spawn.global_basis.z
		body.rotation.y = atan2(forward.x, forward.z)
	body.velocity = Vector3.ZERO
	cam_target = body.rotation.y + PI
	cam_angle = cam_target
	camera.global_position = body.global_position + CAMERA_OFFSET.rotated(Vector3.UP, cam_angle)
	camera.look_at(body.global_position + Vector3.UP * CAMERA_LOOK_HEIGHT, Vector3.UP)

# ---------------------------------------------------------------------------------------------
func _process(delta: float) -> void:
	_update_dread(delta)
	if message_timer > 0.0:
		message_timer -= delta
		if message_timer <= 0.0: message.text = ""
	SombraHintTrigger.focus_position = body.global_position
	_animate_model(delta)
	_update_camera(delta)
	if dying: return
	if Input.is_action_just_pressed("shadow_switch") and hiding_in == null:
		_show_message("Aquí abajo nada sostiene la silueta. La sombra se queda pegada al cuerpo.", 2.6)
	if Input.is_action_just_pressed("restart_room"): _respawn("")
	var door := _door_in_reach()
	var spot := _hide_spot_in_reach()
	if hiding_in: prompt.text = "E   Salir del escondite"
	elif spot: prompt.text = spot.prompt_text
	elif door and not door.auto_enter: prompt.text = door.prompt_text
	else: prompt.text = ""
	if door and door.auto_enter: _use_door(door)
	if Input.is_action_just_pressed("interact"):
		if hiding_in: _leave_hiding()
		elif spot: _enter_hiding(spot)
		elif door: _use_door(door)

func _physics_process(delta: float) -> void:
	if dying or hiding_in:
		body.velocity = Vector3.ZERO
		return
	# A/D (or the arrows) turn the body; W/S walk along where it faces. The camera follows behind.
	var turn := Input.get_axis("move_left", "move_right") + Input.get_axis("camera_left", "camera_right")
	body.rotation.y -= clampf(turn, -1.0, 1.0) * TURN_SPEED * delta
	var walk := Input.get_axis("move_back", "move_forward")
	if walk < 0.0: walk *= BACK_SPEED_FACTOR
	var facing := Vector3(sin(body.rotation.y), 0.0, cos(body.rotation.y))
	var direction := facing * walk
	body.velocity.x = direction.x * BODY_SPEED
	body.velocity.z = direction.z * BODY_SPEED
	if body.is_on_floor(): body.velocity.y = -0.5
	else: body.velocity.y -= 25.0 * delta
	body.move_and_slide()
	var moved := Vector2(body.velocity.x, body.velocity.z).length() * delta
	if body.is_on_floor() and moved > 0.0005:
		# Footsteps on scrap are faint, but the Extractor hears them when it is close.
		get_tree().call_group("sombra_monster", "hear_noise", body.global_position, FOOTSTEP_NOISE * delta)
		step_distance += moved
		if step_distance > 0.72:
			step_distance = 0.0
			audio.footstep(-19.0)
	if body.global_position.y < -30.0: _respawn("La oscuridad del fondo te devuelve al camino.")
	for hazard in get_tree().get_nodes_in_group("sombra_hazard"):
		if hazard.affects_body and hazard.is_active() and hazard.contains_point(body.global_position + Vector3.UP * 0.4):
			_die(hazard.death_message, Color(0.9, 0.6, 0.35))
			return

func _update_camera(delta: float) -> void:
	# Always behind the body's back, easing in as it turns.
	cam_target = body.rotation.y + PI
	cam_angle = lerp_angle(cam_angle, cam_target, minf(1.0, delta * CAMERA_FOLLOW))
	# When the giant is near, the camera sinks and tilts up so its silhouette fills the fog
	# above the body (it is many metres tall); far away, the usual framing.
	var wanted := 0.0
	for m in get_tree().get_nodes_in_group("sombra_monster"):
		var monster := m as Node3D
		if monster == null or not monster.is_visible_in_tree() or not monster.get("active"): continue
		var d := monster.global_position.distance_to(body.global_position)
		wanted = maxf(wanted, smoothstep(PRESENCE_FAR, PRESENCE_NEAR, d))
	presence = lerpf(presence, wanted, minf(1.0, delta * 0.9))
	var offset := CAMERA_OFFSET + Vector3(0, -1.2, 1.8) * presence
	var desired := body.global_position + offset.rotated(Vector3.UP, cam_angle)
	# Never behind a rock or a post: if something stands between the body and the camera, the
	# camera comes in front of it.
	var head := body.global_position + Vector3.UP * 1.4
	var ray := PhysicsRayQueryParameters3D.create(head, desired)
	ray.exclude = [body.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty():
		desired = (hit.position as Vector3) + (head - desired).normalized() * 0.35
	camera.global_position = camera.global_position.lerp(desired, minf(1.0, delta * 4.0))
	camera.look_at(body.global_position + Vector3.UP * (CAMERA_LOOK_HEIGHT + 2.4 * presence), Vector3.UP)
	# Footfall tremor: a short, damped jolt (mostly vertical), never a constant shake.
	tremor = maxf(0.0, tremor - delta * 2.6)
	_tremor_clock += delta
	var jolt := tremor * tremor
	camera.v_offset = sin(_tremor_clock * 47.0) * jolt * 0.22
	camera.h_offset = sin(_tremor_clock * 31.0 + 1.3) * jolt * 0.09

## A footfall of the giant (SombraMonster with stomp_shake): far away nothing, closer a small
## tremor, right next to it a hard jolt. Synced with the step sound.
func on_monster_footfall(at: Vector3, strength: float, reach: float) -> void:
	if not is_instance_valid(body): return
	var near := clampf(1.0 - body.global_position.distance_to(at) / maxf(1.0, reach), 0.0, 1.0)
	tremor = maxf(tremor, strength * near * near * 2.2)
	_tremor_clock = 0.0

func _animate_model(delta: float) -> void:
	if model == null: return
	(model as SombraCharacterVisual).update_motion(body.velocity, false, camera.global_rotation.y, delta)

# ---------------------------------------------------------------------------------------------
func _door_in_reach() -> SombraSequenceDoor:
	for door in get_tree().get_nodes_in_group("sombra_sequence_door"):
		if door.is_in_reach(body.global_position): return door
	return null

func _use_door(door: SombraSequenceDoor) -> void:
	var text := door.try_enter()
	if text != "":
		if message.text != text: _show_message(text, 3.0)
		return
	dying = true
	audio.play("door_open", -4.0, door.global_position)
	if door.required_fragments >= 2: audio.play("portal_open", -6.0)

func _hide_spot_in_reach() -> SombraHideSpot:
	for spot in get_tree().get_nodes_in_group("sombra_hide_spot"):
		if spot.is_in_reach(body.global_position): return spot
	return null

func _enter_hiding(spot: SombraHideSpot) -> void:
	hiding_in = spot
	spot.set_occupied(true)
	body.set_meta("hidden", true)
	body.global_position = Vector3(spot.global_position.x, body.global_position.y, spot.global_position.z)
	if model: model.visible = false
	audio.play("hide_in", -6.0, spot.global_position)
	get_tree().call_group("sombra_hint", "notify_event", "hide")

func _leave_hiding() -> void:
	var spot := hiding_in
	hiding_in = null
	spot.set_occupied(false)
	body.set_meta("hidden", false)
	var out := spot.get_exit_position()
	body.global_position = Vector3(out.x, body.global_position.y, out.z)
	if model: model.visible = true
	audio.play("hide_out", -6.0, spot.global_position)

func on_player_caught(_monster: Node) -> void:
	_die("La máquina te arrastra hacia la oscuridad... Despiertas otra vez en el camino.", Color(0.55, 0.05, 0.03))

func _die(text: String, color: Color) -> void:
	if dying: return
	dying = true
	audio.play("death_sting", -4.0)
	var game := get_node_or_null("/root/GameState")
	if game: game.flash(color, 1.3)
	await get_tree().create_timer(0.75).timeout
	if not is_inside_tree(): return
	_respawn(text)
	dying = false

func _respawn(text: String) -> void:
	if hiding_in: _leave_hiding()
	_place_at_spawn()
	for monster in get_tree().get_nodes_in_group("sombra_monster"): monster.reset_state()
	if text != "": _show_message(text, 3.5)

func _loop_2d(key: String, volume_db: float) -> void:
	var path := "res://assets/audio/%s.wav" % key
	if not ResourceLoader.exists(path): return
	var player := AudioStreamPlayer.new()
	player.stream = load(path)
	player.volume_db = volume_db
	add_child(player)
	player.finished.connect(player.play)
	player.play()

func _loop_path(path: String, volume_db: float) -> void:
	if not ResourceLoader.exists(path): return
	var player := AudioStreamPlayer.new()
	player.stream = load(path)
	player.volume_db = volume_db
	player.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	add_child(player)
	player.finished.connect(player.play)
	player.play()

func _update_dread(delta: float) -> void:
	if _dread_mat == null: return
	var near := 0.0
	var threat := 0.0
	for s in get_tree().get_nodes_in_group("sombra_shroud"):
		if (s as Node3D).is_visible_in_tree(): near = maxf(near, float(s.get("proximity")))
	for m in get_tree().get_nodes_in_group("sombra_monster"):
		if m.has_method("get_threat"): threat = maxf(threat, float(m.get_threat()))
	var current: float = _dread_mat.get_shader_parameter("progress") if _dread_mat.get_shader_parameter("progress") != null else 0.0
	_dread_mat.set_shader_parameter("progress", move_toward(current, near * DREAD_MAX, delta * 0.4))
	_dread_mat.set_shader_parameter("red", threat)
