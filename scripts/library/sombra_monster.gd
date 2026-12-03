@tool
class_name SombraMonster
extends Node3D
## The Extractor: the single enemy of the whole game (stealth rooms, the underground world and the
## final boss all use this script with different settings).
##
## States: DORMANT (waits out of sight at `dormant_point` until noise fills its alert meter),
## PATROL (walks `patrol_points` in order), INVESTIGATE (goes to a noise), CHASE (sees the body),
## SEARCH (looks around the last known position for `search_time`), RETURN (back to its route).
##
## The player is the node in group "sombra_player"; it is invisible to the monster while it has
## metadata hidden = true (inside a SombraHideSpot). Vision is a cone (`vision_range`,
## `vision_angle`) with a line-of-sight ray against collision layer 1, so crates, walls and
## machinery give cover. Noise arrives through hear_noise(position, amount) (pushing crates).
## Catching the body calls on_player_caught(monster) on group "sombra_game".
##
## Movement is kinematic (no navmesh): keep patrol routes clear and set `bounds` to the playable
## area. Visual children are optional and replaceable: "Body" (bobs), "Legs/*" (swing),
## "Arm" (reaches while chasing), "Eye" (MeshInstance3D, recolored by state) and
## "Searchlight" (SpotLight3D that shows where it looks).

signal state_changed(new_state: int)
signal caught_player

enum State { DORMANT, PATROL, INVESTIGATE, CHASE, SEARCH, RETURN }
const STATE_NAMES := ["DORMANT", "PATROL", "INVESTIGATE", "CHASE", "SEARCH", "RETURN"]

@export var active := true:
	set(value):
		if value and not active: _grace = grace_time
		active = value
## Seconds after it becomes active (entering its room, a restart) in which it cannot notice
## the body: the player always gets a moment to read the room.
@export var grace_time := 2.0
## Driven by a director or a cinematic (the boss appearance, the final chase): rooms never wake,
## show or hide it by themselves.
@export var scripted := false
## Marker3D (or any Node3D) waypoints, walked in order and looped.
@export var patrol_points: Array[NodePath] = []
## Pause at each waypoint, in seconds.
@export var waypoint_pause := 1.4
## Start asleep out of sight; only noise (or `wake()`) brings it in.
@export var start_dormant := false
## Where it waits while dormant and goes back to after a search. Empty: its start position.
@export var dormant_point: NodePath
@export_group("Senses")
@export var vision_range := 12.0
@export_range(10.0, 180.0) var vision_angle := 70.0
## Height of the eye, used for the line-of-sight ray.
@export var eye_height := 4.2
## Seconds of continuous sight needed to start a chase at mid range (faster when close).
@export var notice_time := 1.3
## The player is always noticed inside this distance (if not hidden), whatever the angle.
@export var sense_radius := 2.6
@export var hearing_range := 40.0
## Alert meter: noise fills it; full = it comes to the noise. Decays per second.
@export var alert_threshold := 100.0
@export var alert_decay := 9.0
## Final chase: always knows where the body is (hiding still works unless `ignore_hiding`).
@export var always_hunt := false
@export var ignore_hiding := false
## Standing guard (no patrol points): sweeps its gaze left and right by this angle.
@export var sweep_degrees := 0.0
@export var sweep_period := 7.0
## Strikes the moment it spots the body, wherever it is (a claw through a grate, the boss).
@export var ranged_catch := false
## The head scans left and right while it is not chasing (degrees each side, seconds per sweep).
@export var scan_degrees := 32.0
@export var scan_period := 5.0
## Draws the real detection area on the floor (red fan) and keeps the eye a red sensor.
@export var show_vision := true
@export var vision_color := Color(1.0, 0.08, 0.05)
@export_group("Movement")
@export var walk_speed := 2.0
@export var investigate_speed := 2.8
@export var chase_speed := 3.5
@export var turn_speed := 3.0
@export var catch_distance := 1.9
@export var lose_sight_time := 2.2
@export var search_time := 6.0
## Playable area (XZ, world). Size 0 disables the clamp.
@export var bounds := Rect2(0, 0, 0, 0)
## Optional chase route (Marker3D, in order) threading the room's openings. While chasing, the
## monster runs straight at the body only when the way is clear; otherwise it walks the route
## toward the body's stretch of it, so it never grinds against walls or machine rows.
@export var chase_route: Array[NodePath] = []
@export_group("Sound")
@export var step_stride := 2.2
@export var growl_interval := Vector2(9.0, 17.0)
## Footfall sound (a key of assets/audio/<key>.wav or a full res:// path) and how far it carries.
@export var step_sound := "res://assets/audio/soundtrack/monster_metal_step.wav"
@export var step_volume_db := -2.0
@export var step_audible_distance := 60.0
## Final iteration 2: recorded footfalls (one is picked at random on each step), breaths (its growl)
## and the whispers of the souls inside it (heard now and then when the player is close).
@export var model_material: Material = preload("res://materials/enemy/extractor_skin.tres")
@export var step_sounds: Array[AudioStream] = [preload("res://assets/audio/enemy/extractor_step_1.wav"), preload("res://assets/audio/enemy/extractor_step_2.wav"), preload("res://assets/audio/enemy/extractor_step_3.wav"), preload("res://assets/audio/enemy/extractor_step_4.wav")]
@export var breath_sounds: Array[AudioStream] = [preload("res://assets/audio/enemy/extractor_breath_1.mp3"), preload("res://assets/audio/enemy/extractor_breath_2.mp3"), preload("res://assets/audio/enemy/extractor_breath_3.mp3")]
@export var whisper_sounds: Array[AudioStream] = [preload("res://assets/audio/enemy/soul_whisper_1.mp3"), preload("res://assets/audio/enemy/soul_whisper_2.mp3"), preload("res://assets/audio/enemy/soul_whisper_3.mp3"), preload("res://assets/audio/enemy/soul_whisper_4.mp3")]
@export var whisper_distance := 14.0
var _whisper_left := 6.0
var _whisper_player: AudioStreamPlayer3D
## Mechanical sound between footfalls (empty: none).
@export var servo_sound := ""
## Each footfall shakes the camera of the game (0 = never). The game scales it by distance:
## nothing beyond `stomp_reach` metres, strongest next to the foot.
@export_range(0.0, 2.0, 0.01) var stomp_shake := 0.0
@export var stomp_reach := 32.0

var state: int = State.PATROL
var alert := 0.0
var sight := 0.0
var last_known := Vector3.ZERO
var player: Node3D

var _waypoint := 0
var _pause := 0.0
var _lost := 0.0
var _search_left := 0.0
var _search_target := Vector3.ZERO
var _catch_cooldown := 0.0
var _counted_chase := false
var _initial_transform: Transform3D
var _walk_phase := 0.0
var _step_accum := 0.0
var _growl_timer := 10.0
var _eye_material: StandardMaterial3D
var _arm_rest := Vector3.ZERO
var _body_rest := Vector3.ZERO
var _model_scale := Vector3.ONE
var _step_player: AudioStreamPlayer3D
var _servo_player: AudioStreamPlayer3D
## Gait of a scaled-up machine: longer strides, slower legs and wider steering (1 up to scale 2).
var _gait := 1.0
var _servo_done := false
var _growl_player: AudioStreamPlayer3D
var _chase_player: AudioStreamPlayer
var _moving := false
var _sweep_clock := 0.0
var _scan := 0.0
var _scan_clock := 0.0
var _fan: MeshInstance3D
var _fan_material: StandardMaterial3D
var _grace := 0.0
var _route_points: Array[Vector3] = []
var _route_index := -1

func _ready() -> void:
	if Engine.is_editor_hint(): return
	add_to_group("sombra_monster")
	add_to_group("sombra_threat")
	_initial_transform = global_transform
	for path in chase_route:
		var point := get_node_or_null(path) as Node3D
		if point: _route_points.append(point.global_position)
	var eye := find_child("Eye", true, false) as MeshInstance3D
	if eye and eye.material_override is StandardMaterial3D:
		_eye_material = (eye.material_override as StandardMaterial3D).duplicate()
		eye.material_override = _eye_material
	var arm := find_child("Arm", true, false) as Node3D
	if arm: _arm_rest = arm.rotation
	# The searchlight is the visible cone of its real vision (same angle and reach).
	var beam := find_child("Searchlight", true, false) as SpotLight3D
	if beam:
		beam.spot_angle = clampf(vision_angle * 0.5, 5.0, 80.0)
		beam.spot_range = vision_range + 6.0
		beam.light_color = vision_color
		beam.light_volumetric_fog_energy = 2.5
	var body := get_node_or_null("Body") as Node3D
	if body: _body_rest = body.position
	if has_node("Body/Model"): _model_scale = (get_node("Body/Model") as Node3D).scale
	# Final iteration 2: the team's 3D model (Body/Model) wears its own textured material.
	var model := get_node_or_null("Body/Model")
	if model:
		for mi in model.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).material_override = model_material
	_gait = maxf(1.0, global_transform.basis.get_scale().x * 0.5)
	_step_player = _make_3d_player(step_sound, step_volume_db, step_audible_distance)
	if servo_sound != "": _servo_player = _make_3d_player(servo_sound, step_volume_db - 9.0, step_audible_distance * 0.6)
	_growl_player = _make_3d_player("monster_growl", 0.0, 90.0)
	_chase_player = AudioStreamPlayer.new()
	# With the adaptive music (autoload "Music") the chase music lives there; this one stays silent.
	_chase_player.stream = null if get_node_or_null("/root/Music") else _load_sound("chase_loop")
	_chase_player.volume_db = -60.0
	_chase_player.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	add_child(_chase_player)
	_reset_runtime()

func _reset_runtime() -> void:
	alert = 0.0
	sight = 0.0
	_grace = grace_time
	_waypoint = 0
	_pause = 0.0
	_catch_cooldown = 0.0
	_route_index = -1
	if start_dormant:
		global_position = _dormant_position()
		_set_state(State.DORMANT)
	else:
		_set_state(State.PATROL)

## Puts the giant on its patrol at waypoint `index`, walking on to the next one (used by the hub's
## first-arrival presentation to bring it into view).
func place_on_patrol(index: int) -> void:
	var points := _patrol_positions()
	if points.is_empty(): return
	index = clampi(index, 0, points.size() - 1)
	global_position = points[index]
	_waypoint = (index + 1) % points.size()
	_pause = 0.0
	var next := points[_waypoint]
	rotation.y = atan2(next.x - global_position.x, next.z - global_position.z)
	_set_state(State.PATROL)

## Index of the patrol waypoint nearest to `at`.
func nearest_patrol_point(at: Vector3) -> int:
	var points := _patrol_positions()
	var best := 0
	for i in range(points.size()):
		if points[i].distance_to(at) < points[best].distance_to(at): best = i
	return best

func reset_state() -> void:
	if Engine.is_editor_hint(): return
	global_transform = _initial_transform
	_reset_runtime()

## Noise from the world (pushing a crate, a dropped object). `amount` is added to the alert meter
## at the source, fading with distance.
func hear_noise(at: Vector3, amount: float) -> void:
	if not active or state == State.CHASE: return
	var falloff := clampf(1.0 - global_position.distance_to(at) / hearing_range, 0.25, 1.0)
	alert = minf(alert_threshold * 1.05, alert + amount * falloff)
	if alert >= alert_threshold:
		last_known = player.global_position if is_instance_valid(player) else at
		alert = alert_threshold
		_play_growl()
		if state != State.INVESTIGATE: _set_state(State.INVESTIGATE)

## Brings a dormant monster in toward `at` (scripted moments, the boss).
func wake(at: Vector3) -> void:
	last_known = at
	_set_state(State.INVESTIGATE)

func force_chase() -> void:
	if is_instance_valid(player): last_known = player.global_position
	_set_state(State.CHASE)

func get_state_name() -> String:
	return STATE_NAMES[state]

func is_chasing() -> bool:
	return state == State.CHASE

## 0..1 for the stealth meter: the highest of noise alert and sight.
func get_threat() -> float:
	if state == State.CHASE: return 1.0
	return clampf(maxf(alert / alert_threshold, sight), 0.0, 1.0)

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or not active: return
	player = _find_player()
	_update_scan(delta)
	_catch_cooldown = maxf(0.0, _catch_cooldown - delta)
	if state != State.CHASE and state != State.INVESTIGATE: alert = maxf(0.0, alert - alert_decay * delta)
	var sees := _sees_player()
	_moving = false
	match state:
		State.DORMANT:
			if sees: _notice(delta, 1.0)
		State.PATROL:
			_patrol(delta)
			_notice(delta, 1.0 if sees else -1.0)
		State.INVESTIGATE:
			if _move_to(last_known, investigate_speed, delta, 1.2): _start_search()
			_notice(delta, 1.6 if sees else -0.5)
		State.CHASE:
			_chase(delta, sees)
		State.SEARCH:
			_search(delta)
			_notice(delta, 2.0 if sees else -0.6)
		State.RETURN:
			if _move_to(_home_position(), walk_speed, delta, 1.0):
				_set_state(State.DORMANT if start_dormant else State.PATROL)
			_notice(delta, 1.0 if sees else -1.0)
	_animate(delta)
	_sounds(delta)

## Head scan while not chasing (a standing sentry with sweep_degrees turns its whole body instead).
func _update_scan(delta: float) -> void:
	_scan_clock += delta
	var target := 0.0
	if state != State.CHASE and state != State.DORMANT and sweep_degrees <= 0.0 and scan_degrees > 0.0:
		# Stopped at a waypoint or searching, it looks around wider and faster: it is hunting.
		var searching := _pause > 0.0 or state == State.SEARCH
		var amplitude := scan_degrees * (1.6 if searching else 1.0)
		var period := scan_period * (0.7 if searching else 1.0)
		target = deg_to_rad(amplitude) * sin(TAU * _scan_clock / maxf(0.5, period))
	_scan = lerpf(_scan, target, minf(1.0, delta * 4.0))
	_update_vision_fan()

## Red fan on the floor with exactly the detection range and angle; brighter as `sight` fills.
func _update_vision_fan() -> void:
	if not show_vision: return
	if _fan == null:
		_fan = MeshInstance3D.new()
		_fan.top_level = true
		_fan.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var half := deg_to_rad(vision_angle * 0.5)
		var steps := 24
		for i in range(steps):
			var a0 := -half + 2.0 * half * i / steps
			var a1 := -half + 2.0 * half * (i + 1) / steps
			st.set_color(Color(1, 1, 1, 1)); st.add_vertex(Vector3.ZERO)
			st.set_color(Color(1, 1, 1, 0.15)); st.add_vertex(Vector3(sin(a1), 0, cos(a1)) * vision_range)
			st.set_color(Color(1, 1, 1, 0.15)); st.add_vertex(Vector3(sin(a0), 0, cos(a0)) * vision_range)
		_fan.mesh = st.commit()
		_fan_material = StandardMaterial3D.new()
		_fan_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_fan_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_fan_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_fan_material.vertex_color_use_as_albedo = true
		_fan_material.cull_mode = BaseMaterial3D.CULL_DISABLED
		# The fan fades in the fog like everything else: out there it is seen only up close.
		_fan_material.disable_fog = false
		_fan.material_override = _fan_material
		add_child(_fan, false, Node.INTERNAL_MODE_BACK)
	_fan.visible = visible and active and state != State.DORMANT
	var floor_y := global_position.y + 0.05
	_fan.global_transform = Transform3D(Basis(Vector3.UP, rotation.y + _scan), Vector3(global_position.x, floor_y, global_position.z))
	var strength := 0.22 + 0.5 * clampf(sight, 0.0, 1.0)
	_fan_material.albedo_color = Color(vision_color.r, vision_color.g, vision_color.b, strength)

func _notice(delta: float, direction: float) -> void:
	if _grace > 0.0:
		_grace -= delta
		return
	if direction > 0.0:
		var distance := global_position.distance_to(player.global_position)
		var closeness := clampf(1.6 - distance / vision_range, 0.6, 1.6)
		sight += delta * direction * closeness / maxf(0.05, notice_time)
		if sight >= 1.0:
			if ranged_catch:
				_play_one_shot_2d("monster_alert", -4.0)
				_catch()
			else: force_chase()
	else:
		sight = maxf(0.0, sight + delta * direction * 0.6)

func _patrol(delta: float) -> void:
	var points := _patrol_positions()
	if points.is_empty():
		if sweep_degrees > 0.0:
			_sweep_clock += delta
			var base := _initial_transform.basis.get_euler().y
			rotation.y = base + deg_to_rad(sweep_degrees) * sin(TAU * _sweep_clock / maxf(0.5, sweep_period))
		return
	if _pause > 0.0:
		_pause -= delta
		return
	_waypoint = _waypoint % points.size()
	if _move_to(points[_waypoint], walk_speed, delta, 0.6):
		_waypoint = (_waypoint + 1) % points.size()
		_pause = waypoint_pause

func _chase(delta: float, sees: bool) -> void:
	var hidden := _player_hidden()
	if is_instance_valid(player) and (sees or (always_hunt and not hidden)):
		last_known = player.global_position
		_lost = 0.0
	else:
		_lost += delta
	if hidden or _lost > lose_sight_time:
		_start_search()
		return
	_move_to(_chase_target(last_known), chase_speed, delta, 0.2)
	if is_instance_valid(player) and not hidden and _catch_cooldown <= 0.0:
		var flat := Vector2(player.global_position.x - global_position.x, player.global_position.z - global_position.z)
		if flat.length() < catch_distance: _catch()

## Where to run this frame: the body itself when nothing stands between, else the next point of
## the chase route that leads toward the stretch of route closest to the body.
func _chase_target(goal: Vector3) -> Vector3:
	if _route_points.is_empty() or _path_clear(goal):
		_route_index = -1
		return goal
	if _route_index < 0: _route_index = _closest_route_point(global_position)
	var goal_at := _route_param(goal)
	var here := _route_points[_route_index]
	if Vector2(here.x - global_position.x, here.z - global_position.z).length() < 0.8:
		if float(_route_index) + 1.0 <= goal_at: _route_index += 1
		elif float(_route_index) - 1.0 >= goal_at: _route_index -= 1
		else: return goal
	return _route_points[_route_index]

## True when a body-wide corridor to `goal` is free of solid scenery.
func _path_clear(goal: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var to := Vector3(goal.x - global_position.x, 0.0, goal.z - global_position.z)
	if to.length() < 0.5: return true
	var side := to.normalized().cross(Vector3.UP) * 0.6 * _gait
	for offset in [Vector3.ZERO, side, -side]:
		var from: Vector3 = global_position + Vector3.UP * 1.0 + offset
		var query := PhysicsRayQueryParameters3D.create(from, from + to, 1)
		query.exclude = _exclusions()
		if not space.intersect_ray(query).is_empty(): return false
	return true

func _closest_route_point(at: Vector3) -> int:
	var best := 0
	for i in range(_route_points.size()):
		if _flat_distance(_route_points[i], at) < _flat_distance(_route_points[best], at): best = i
	return best

## Position of `at` along the route, as a fractional waypoint index.
func _route_param(at: Vector3) -> float:
	var best := 0.0
	var best_distance := INF
	for i in range(_route_points.size() - 1):
		var a := Vector2(_route_points[i].x, _route_points[i].z)
		var b := Vector2(_route_points[i + 1].x, _route_points[i + 1].z)
		var p := Vector2(at.x, at.z)
		var t := clampf((p - a).dot(b - a) / maxf(0.0001, (b - a).length_squared()), 0.0, 1.0)
		var d := p.distance_to(a.lerp(b, t))
		if d < best_distance:
			best_distance = d
			best = i + t
	return best

func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func _catch() -> void:
	_catch_cooldown = 3.0
	sight = 0.0
	alert = 0.0
	caught_player.emit()
	get_tree().call_group("sombra_game", "on_player_caught", self)
	_set_state(State.RETURN)

func _start_search() -> void:
	_search_left = search_time
	_search_target = last_known
	_set_state(State.SEARCH)

func _search(delta: float) -> void:
	_search_left -= delta
	if _search_left <= 0.0:
		_set_state(State.RETURN)
		return
	if _move_to(_search_target, investigate_speed * 0.8, delta, 0.8):
		# Sniff around: a new nearby point every time it reaches one.
		var angle := randf() * TAU
		_search_target = last_known + Vector3(cos(angle), 0, sin(angle)) * randf_range(2.0, 4.5)
		_search_target = _clamp_to_bounds(_search_target)

## Moves toward `target` on the ground plane, steering around walls. True once within `arrive`.
func _move_to(target: Vector3, speed: float, delta: float, arrive: float) -> bool:
	var to := Vector3(target.x - global_position.x, 0.0, target.z - global_position.z)
	if to.length() <= arrive: return true
	var direction := _steer(to.normalized())
	var yaw := atan2(direction.x, direction.z)
	rotation.y = lerp_angle(rotation.y, yaw, minf(1.0, delta * turn_speed))
	var step := minf(speed * delta, to.length())
	var next := global_position + direction * step
	global_position = _clamp_to_bounds(next)
	_moving = true
	_walk_phase += step / _gait
	_step_accum += step / _gait
	return false

func _steer(wanted: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	var origin := global_position + Vector3.UP * 1.4
	var best := wanted
	for angle in [0.0, 0.5, -0.5, 1.0, -1.0, 1.5, -1.5]:
		var dir := wanted.rotated(Vector3.UP, angle)
		var query := PhysicsRayQueryParameters3D.create(origin, origin + dir * 2.6 * _gait, 1)
		query.exclude = _exclusions()
		if space.intersect_ray(query).is_empty():
			best = dir
			break
	return best

func _sees_player() -> bool:
	if not is_instance_valid(player) or (_player_hidden()): return false
	var eye := global_position + Vector3.UP * eye_height
	var chest := player.global_position + Vector3.UP * 0.8
	var to := chest - eye
	var flat := Vector2(to.x, to.z)
	if flat.length() > vision_range: return false
	var yaw := rotation.y + _scan
	var forward := Vector2(sin(yaw), cos(yaw))
	var in_cone := flat.length() < sense_radius or rad_to_deg(forward.angle_to(flat.normalized())) < vision_angle * 0.5
	if not in_cone and state != State.CHASE: return false
	var query := PhysicsRayQueryParameters3D.create(eye, chest, 1)
	query.exclude = _exclusions()
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or hit.collider == player

func _player_hidden() -> bool:
	return is_instance_valid(player) and bool(player.get_meta("hidden", false)) and not ignore_hiding

func _exclusions() -> Array[RID]:
	var result: Array[RID] = []
	if is_instance_valid(player) and player is CollisionObject3D: result.append((player as CollisionObject3D).get_rid())
	return result

func _find_player() -> Node3D:
	if is_instance_valid(player) and player.is_inside_tree(): return player
	return get_tree().get_first_node_in_group("sombra_player") as Node3D

func _patrol_positions() -> Array[Vector3]:
	var result: Array[Vector3] = []
	for path in patrol_points:
		var node := get_node_or_null(path) as Node3D
		if node: result.append(node.global_position)
	return result

func _dormant_position() -> Vector3:
	var node := get_node_or_null(dormant_point) as Node3D
	return node.global_position if node else _initial_transform.origin

func _home_position() -> Vector3:
	if start_dormant: return _dormant_position()
	var points := _patrol_positions()
	if points.is_empty(): return _initial_transform.origin
	var best := points[0]
	for p in points:
		if p.distance_to(global_position) < best.distance_to(global_position): best = p
	return best

func _clamp_to_bounds(p: Vector3) -> Vector3:
	if bounds.size.x <= 0.0 or bounds.size.y <= 0.0: return p
	p.x = clampf(p.x, bounds.position.x, bounds.end.x)
	p.z = clampf(p.z, bounds.position.y, bounds.end.y)
	return p

func _set_state(new_state: int) -> void:
	var was_chasing := state == State.CHASE
	state = new_state
	if new_state == State.CHASE:
		sight = 1.0
		_lost = 0.0
		if not was_chasing:
			_play_one_shot_2d("monster_alert", -4.0)
			_play_growl()
	elif new_state != State.SEARCH:
		sight = minf(sight, 0.5)
	_update_chase_count(new_state == State.CHASE)
	if _eye_material:
		var color := vision_color * (1.6 if new_state == State.CHASE else 1.0)
		_eye_material.emission = color
		_eye_material.albedo_color = color
	var light := find_child("Searchlight", true, false) as SpotLight3D
	if light:
		light.light_color = vision_color
		light.light_energy = 6.0 if new_state == State.CHASE else 3.5
		light.visible = new_state != State.DORMANT
	state_changed.emit(new_state)

func _update_chase_count(chasing: bool) -> void:
	var game := get_node_or_null("/root/GameState")
	if chasing == _counted_chase: return
	_counted_chase = chasing
	if game: game.chasers = maxi(0, game.chasers + (1 if chasing else -1))

func _exit_tree() -> void:
	if not Engine.is_editor_hint(): _update_chase_count(false)

func _animate(delta: float) -> void:
	var legs := get_node_or_null("Legs")
	if legs:
		var i := 0
		for leg in legs.get_children():
			if leg is Node3D:
				var swing := sin(_walk_phase * 1.6 + float(i) * PI) * (0.32 if _moving else 0.0)
				(leg as Node3D).rotation.x = lerpf((leg as Node3D).rotation.x, swing, minf(1.0, delta * 8.0))
				i += 1
	var body := get_node_or_null("Body") as Node3D
	var model := get_node_or_null("Body/Model") as Node3D
	if body and model == null: body.position = _body_rest + Vector3.UP * (absf(sin(_walk_phase * 1.6)) * 0.18 if _moving else sin(Time.get_ticks_msec() * 0.0012) * 0.05)
	if body: body.rotation.y = _scan
	# The team's model has no rig. Its feet stay on the ground (the model's origin is at its soles):
	# each footfall (the same walk phase that triggers the step sound) is a heavy stomp, the whole
	# body squashing down onto its legs and widening; it rocks from side to side, dips its head,
	# leans forward when it hunts, and breathes slowly when still.
	if body and model:
		var step := 1.0 - absf(sin(_walk_phase * 1.6))
		var squash := (step * step * 0.06) if _moving else (0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.0011)) * 0.018
		model.scale = _model_scale * Vector3(1.0 + squash * 0.45, 1.0 - squash, 1.0 + squash * 0.45)
		var sway := sin(_walk_phase * 1.6 * 0.5) * 0.05 if _moving else sin(Time.get_ticks_msec() * 0.0011) * 0.01
		var nod := (step * 0.045 if _moving else 0.0) + (0.1 if state == State.CHASE else 0.0)
		body.rotation.z = lerpf(body.rotation.z, sway, minf(1.0, delta * 6.0))
		body.rotation.x = lerpf(body.rotation.x, nod, minf(1.0, delta * 6.0))
	var arm := find_child("Arm", true, false) as Node3D
	if arm:
		var reach := -0.9 if state == State.CHASE else 0.0
		arm.rotation.x = lerpf(arm.rotation.x, _arm_rest.x + reach + sin(Time.get_ticks_msec() * 0.004) * 0.08, minf(1.0, delta * 3.0))
	if _chase_player:
		var target := -9.0 if state == State.CHASE else -60.0
		_chase_player.volume_db = lerpf(_chase_player.volume_db, target, minf(1.0, delta * (3.0 if state == State.CHASE else 0.8)))
		if _chase_player.stream and _chase_player.volume_db > -55.0 and not _chase_player.playing: _chase_player.play()
		elif _chase_player.volume_db <= -58.0 and _chase_player.playing: _chase_player.stop()

## Index of the current foot strike of the walk cycle (final iteration): the legs swing with
## sin(phase * 1.6) and two legs are always in phase opposition, so a foot lands every PI / 1.6 of
## phase — exactly when the body bob (abs(sin)) touches its lowest point. Steps sound then, in sync
## with the animation, instead of after an unrelated distance.
var _strike := 0

func _sounds(delta: float) -> void:
	var strike := int(floor(_walk_phase * 1.6 / PI))
	if _moving and strike != _strike:
		_strike = strike
		_step_accum = 0.0
		_servo_done = false
		if _step_player:
			if not step_sounds.is_empty(): _step_player.stream = step_sounds[randi() % step_sounds.size()]
			if _step_player.stream:
				_step_player.pitch_scale = randf_range(0.9, 1.05)
				_step_player.play()
		# The ground answers every footfall: the game shakes its camera by proximity.
		if stomp_shake > 0.0:
			get_tree().call_group("sombra_game", "on_monster_footfall", global_position, stomp_shake, stomp_reach)
	elif _moving and not _servo_done and _step_accum >= step_stride * 0.5:
		_servo_done = true
		if _servo_player and _servo_player.stream:
			_servo_player.pitch_scale = randf_range(0.9, 1.08)
			_servo_player.play()
	if state != State.DORMANT:
		_growl_timer -= delta
		if _growl_timer <= 0.0:
			_growl_timer = randf_range(growl_interval.x, growl_interval.y)
			_play_growl()
		# The souls it carries: a faint whisper from its body now and then, only when close.
		_whisper_left -= delta
		var p := _find_player()
		if _whisper_left <= 0.0 and p and global_position.distance_to(p.global_position) < whisper_distance * _gait and not whisper_sounds.is_empty():
			_whisper_left = randf_range(7.0, 14.0)
			if _whisper_player == null:
				_whisper_player = AudioStreamPlayer3D.new()
				_whisper_player.unit_size = 6.0 * _gait
				_whisper_player.max_distance = whisper_distance * _gait
				_whisper_player.position = Vector3.UP * 3.0
				_whisper_player.bus = "SFX"
				add_child(_whisper_player)
			_whisper_player.stream = whisper_sounds[randi() % whisper_sounds.size()]
			_whisper_player.volume_db = 14.0
			_whisper_player.pitch_scale = randf_range(0.85, 1.0)
			_whisper_player.play()

func _play_growl() -> void:
	if _growl_player and not breath_sounds.is_empty(): _growl_player.stream = breath_sounds[randi() % breath_sounds.size()]
	if _growl_player and _growl_player.stream:
		_growl_player.pitch_scale = randf_range(0.8, 1.0)
		_growl_player.play()

func _play_one_shot_2d(key: String, volume_db: float) -> void:
	var stream := _load_sound(key)
	if stream == null: return
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = volume_db
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)

func _make_3d_player(key: String, volume_db: float, max_distance: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = _load_sound(key)
	p.volume_db = volume_db
	p.max_distance = max_distance
	p.unit_size = 8.0 * _gait
	p.position = Vector3.UP * 2.0
	add_child(p)
	return p

static func _load_sound(key: String) -> AudioStream:
	# A key, or a full path to any sound (e.g. the mp3s in assets/audio/musicalización y sonidos).
	var path := key if key.begins_with("res://") else "res://assets/audio/%s.wav" % key
	return load(path) as AudioStream if ResourceLoader.exists(path) else null
