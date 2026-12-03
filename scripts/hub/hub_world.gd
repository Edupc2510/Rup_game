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
## Follow camera (final iteration): the MOUSE turns the camera around the body (horizontal motion
## only, eased, no sudden turns); W/A/S/D walk relative to the camera (A/D no longer turn anything,
## so the view never spins with the walk) and the body turns to face where it walks. The mouse is
## captured while playing; Esc frees it (a click captures it again).
## Height matches the levels' camera (SombraRoom.front_camera_height): keep both in step.
const CAMERA_OFFSET := Vector3(0, 3.4, 7.2)
const CAMERA_LOOK_HEIGHT := 1.9
## Radians per pixel of mouse motion, how fast the camera catches up with the mouse (1/s) and how
## fast the body turns toward its walking direction (1/s).
const MOUSE_SENSITIVITY := 0.0026
const CAMERA_SMOOTHING := 10.0
const BODY_TURN := 10.0
## Keys that still turn the camera for players without a mouse (arrows; never A/D).
const KEY_TURN_SPEED := 1.8
## Distances (m) at which the giant starts to and fully takes over the framing.
const PRESENCE_FAR := 42.0
const PRESENCE_NEAR := 16.0

@export_multiline var star_complete_message := "You're the only one who can complete it. Can you feel it in your cloth?"

var body: CharacterBody3D
var model: Node3D
var camera: Camera3D
var cam_angle := 0.0
var cam_target := 0.0
var prompt: Label
var message: Label
var message_timer := 0.0
var message_queue := SombraText.Queue.new()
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
## Final iteration: no black/red vignette any more. Danger is told by the world itself: the fog and
## the light turn red while the giant has spotted the body (see _update_danger_light), the camera
## shakes with its footfalls and the music layers rise.
var _env: Environment
var _fog_base := Color()
var _vol_base := Color()
var _danger := 0.0
const DANGER_FOG := Color(0.42, 0.08, 0.06)
var _tremor_clock := 0.0
## First-arrival presentation of the giant (see _present_monster).
var _intro_running := false
## Markers in the scene: where the camera stands and what it frames during the presentation.
@export var intro_duration := 7.0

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
	var we := find_child("WorldEnvironment", true, false) as WorldEnvironment
	if we and we.environment:
		_env = we.environment.duplicate()
		we.environment = _env
		_fog_base = _env.fog_light_color
		_vol_base = _env.volumetric_fog_albedo
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var game := get_node_or_null("/root/GameState")
	# The first time the body comes out of the cave, the camera presents the giant (once per game).
	if game and spawn and spawn.spawn_id == "cave" and not game.has_flag("hub_monster_intro"):
		_present_monster.call_deferred()
	elif spawn and spawn.arrival_message != "": _show_message(spawn.arrival_message, 5.0)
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
	message_queue.show(text, seconds)
	message.text = message_queue.current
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
	cam_target = body.rotation.y
	cam_angle = cam_target
	camera.global_position = body.global_position + CAMERA_OFFSET.rotated(Vector3.UP, cam_angle + PI)
	camera.look_at(body.global_position + Vector3.UP * CAMERA_LOOK_HEIGHT, Vector3.UP)

# ---------------------------------------------------------------------------------------------
func _input(event: InputEvent) -> void:
	# Horizontal mouse motion turns the camera around the body (only while the mouse is captured).
	var motion := event as InputEventMouseMotion
	if motion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not _intro_running:
		cam_target -= motion.relative.x * MOUSE_SENSITIVITY
	elif event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _process(delta: float) -> void:
	_update_danger_light(delta)
	message.text = message_queue.update(delta)
	SombraHintTrigger.focus_position = body.global_position
	_animate_model(delta)
	_update_camera(delta)
	if dying or _intro_running: return
	if Input.is_action_just_pressed("shadow_switch") and hiding_in == null:
		_show_message("There's nowhere to cast your shadow here. Keep going.", 2.6)
	if Input.is_action_just_pressed("restart_room"): _respawn("")
	var door := _door_in_reach()
	var spot := _hide_spot_in_reach()
	if hiding_in: prompt.text = "E   Leave the hiding spot"
	elif spot: prompt.text = spot.prompt_text
	elif door and not door.auto_enter: prompt.text = door.prompt_text
	else: prompt.text = ""
	if door and door.auto_enter: _use_door(door)
	if Input.is_action_just_pressed("interact"):
		if hiding_in: _leave_hiding()
		elif spot: _enter_hiding(spot)
		elif door: _use_door(door)

func _physics_process(delta: float) -> void:
	if dying or hiding_in or _intro_running:
		body.velocity = Vector3.ZERO
		return
	# The arrows can still turn the camera (no mouse); A/D never do.
	cam_target -= Input.get_axis("camera_left", "camera_right") * KEY_TURN_SPEED * delta
	# W/A/S/D walk relative to the camera; the body turns smoothly toward where it walks.
	var input := Input.get_vector("move_left", "move_right", "move_back", "move_forward")
	var forward := Vector3(sin(cam_angle), 0.0, cos(cam_angle))
	var right := Vector3(-forward.z, 0.0, forward.x)
	var direction := forward * input.y + right * input.x
	if direction.length_squared() > 1.0: direction = direction.normalized()
	if direction.length_squared() > 0.01:
		body.rotation.y = lerp_angle(body.rotation.y, atan2(direction.x, direction.z), minf(1.0, delta * BODY_TURN))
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
	if body.global_position.y < -30.0: _respawn("Let's not do that again.")
	for hazard in get_tree().get_nodes_in_group("sombra_hazard"):
		if hazard.affects_body and hazard.is_active() and hazard.contains_point(body.global_position + Vector3.UP * 0.4):
			_die(hazard.death_message, Color(0.9, 0.6, 0.35))
			return

func _update_camera(delta: float) -> void:
	if _intro_running: return
	# The mouse sets where the camera wants to be; it eases there (no sudden turns).
	cam_angle = lerp_angle(cam_angle, cam_target, minf(1.0, delta * CAMERA_SMOOTHING))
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
	var desired := body.global_position + offset.rotated(Vector3.UP, cam_angle + PI)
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
	_update_tremor(delta)

## Footfall tremor: a short, damped jolt (mostly vertical), never a constant shake.
func _update_tremor(delta: float) -> void:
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
		if not message_queue.busy(): _show_message(text, 3.0)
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
	_die("The machine devoured what little was left of you, but you get another chance.", Color(0.55, 0.05, 0.03))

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

## Danger told by the world, not by a screen overlay: while the giant's sensor fills or it hunts, the
## cold fog and the volumetric light turn toward a dark red (eased in and out).
func _update_danger_light(delta: float) -> void:
	if _env == null: return
	var threat := 0.0
	for m in get_tree().get_nodes_in_group("sombra_monster"):
		if m.has_method("get_threat"): threat = maxf(threat, float(m.get_threat()))
		if m.has_method("is_chasing") and m.is_chasing(): threat = 1.0
	_danger = move_toward(_danger, threat, delta * (1.5 if threat > _danger else 0.5))
	var k := _danger * 0.55
	_env.fog_light_color = _fog_base.lerp(DANGER_FOG, k)
	_env.volumetric_fog_albedo = _vol_base.lerp(Color(0.85, 0.35, 0.3), k)

## First arrival from the cave (once per game, saved): a short, controlled camera move that shows
## the giant patrolling the crater at a distance, so the player knows it exists. The body cannot be
## seen during it (and cannot move); the camera then eases back to the normal follow view.
## Editable in the scene: the Marker3D "MonsterIntro" (where the giant is brought into view; the
## nearest patrol waypoint is used) and `intro_duration`.
func _present_monster() -> void:
	var game := get_node_or_null("/root/GameState")
	var monster: SombraMonster = null
	for m in get_tree().get_nodes_in_group("sombra_monster"):
		if m is SombraMonster and (m as SombraMonster).is_visible_in_tree(): monster = m
	if monster == null or game == null:
		if spawn and spawn.arrival_message != "": _show_message(spawn.arrival_message, 5.0)
		return
	game.set_flag("hub_monster_intro")
	game.save_checkpoint()
	_intro_running = true
	body.set_meta("hidden", true)
	var marker := find_child("MonsterIntro", true, false) as Node3D
	var ahead := marker.global_position if marker else body.global_position + Vector3(sin(body.rotation.y), 0, cos(body.rotation.y)) * 24.0
	monster.place_on_patrol(monster.nearest_patrol_point(ahead))
	var music := get_node_or_null("/root/Music")
	var start_pos := camera.global_position
	var head := body.global_position + Vector3.UP * CAMERA_LOOK_HEIGHT
	var t := 0.0
	var growled := false
	while t < intro_duration and is_inside_tree():
		var dt := get_process_delta_time()
		t += dt
		var giant := monster.global_position
		var to_giant := Vector3(giant.x - body.global_position.x, 0, giant.z - body.global_position.z).normalized()
		var side := Vector3(-to_giant.z, 0, to_giant.x)
		# Low, over the shoulder, looking up at the giant (its height reads against the fog).
		var reveal := body.global_position - to_giant * 2.6 + side * 1.4 + Vector3.UP * 1.1
		var look := giant + Vector3.UP * 5.5 * monster.scale.y / 3.4
		var k_in := smoothstep(0.0, 1.6, t)
		var k_out := smoothstep(intro_duration - 1.5, intro_duration, t)
		var k := k_in * (1.0 - k_out)
		var follow := body.global_position + CAMERA_OFFSET.rotated(Vector3.UP, cam_angle + PI)
		camera.global_position = (start_pos if t < 1.6 else follow).lerp(reveal, k)
		var target := head.lerp(look, k)
		if camera.global_position.distance_to(target) > 0.1: camera.look_at(target, Vector3.UP)
		if music: music.forced_near = 0.75 * k
		if not growled and t > 2.0:
			growled = true
			monster._play_growl()
		_update_tremor(dt)
		await get_tree().process_frame
	if music: music.forced_near = 0.0
	# Back to normal: the camera stays behind the body, now facing the giant's side of the crater.
	cam_target = cam_angle
	body.set_meta("hidden", false)
	_intro_running = false
	if spawn and spawn.arrival_message != "": _show_message(spawn.arrival_message, 5.0)
