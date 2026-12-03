class_name SombraFinalChase
extends Node3D
## The last run of the game (s6_extraction_core.tscn): the core's overload wakes the Extractor and
## it comes after the body all the way to the escape portal. A controlled sequence, not free AI:
##  - the giant walks the `route` markers in order (placed in the editor: it never gets stuck);
##  - its pace answers the gap to the body: far behind it hurries (`catch_up_speed`), at a middle
##    distance it runs a little slower than the body (`pursue_speed`), close it is slower still
##    (`close_speed`) — whoever keeps running always escapes; standing still lets it arrive;
##  - within `catch_distance` it takes the body: the room restarts and the giant is placed
##    at its room's `restart_points` entry (behind the body), after `restart_delay` seconds;
##  - when the body enters `teleport_room` the giant reappears at `teleport_to` (it bursts in
##    behind the body, the camera never sees it squeeze through a door). 0 = never (final
##    iteration: the chase happens in the room before the portal and ends there);
##  - when the body reaches `safe_room` (the portal room) the chase ends: `seal_door` closes behind
##    the body, the giant stops at the threshold, roars and sinks back into the dark. The portal is
##    a place of arrival, not a place of chase;
##  - red light, fog and camera tremor grow as it nears. No screen vignette any more (final
##    iteration): nothing hides the room while running.

@export var monster: NodePath
@export var route: Array[NodePath] = []
@export var teleport_room := 5
@export var teleport_to: NodePath
## First route index after the teleport.
@export var teleport_route_index := 3
@export var rise_time := 2.6
@export var catch_up_speed := 6.5
@export var pursue_speed := 3.2
@export var close_speed := 2.6
@export var far_gap := 13.0
@export var near_gap := 6.0
@export var catch_distance := 2.6
@export var restart_delay := 1.4
## Where the giant waits after a death, one per room (the first one inside the body's room).
@export var restart_points: Array[NodePath] = []
## Red lights that pulse during the chase.
@export var red_lights: Array[NodePath] = []
@export var portal: NodePath
## Floor hazards (spike rows) hidden under the floor until the chase begins: then they burst up and
## turn the room into a zigzag run to the exit (final iteration: a longer, harder chase in the room
## before the portal). They stay up after a death.
@export var rising_hazards: Array[NodePath] = []
@export var rise_depth := 0.9
## Room (1-based) where the chase ends; 0 = it lasts until the portal.
@export var safe_room := 5
## Door that closes behind the body when it reaches the safe room.
@export var seal_door: NodePath
## Fog of the WorldEnvironment turns toward this colour as the giant nears (lighting, not overlay).
@export var chase_fog_color := Color(0.5, 0.07, 0.05)
## Gates the chase needs open: a room restart closes them again, so they are reopened after a death.
@export var keep_open: Array[NodePath] = []
## Threats switched off for the chase (the core's red windows): kept off after a death too.
@export var keep_off: Array[NodePath] = []
@export_multiline var start_message := "THE TIME HAS COME! RUN, LITTLE ONE!"

var running := false
## True once the body reached the safe room (the chase is over for good).
var escaped := false
var _game: Node
var _index := 0
var _hold := 0.0
var _teleported := false
var _clock := 0.0
var _env: Environment
var _fog_base := Color()

func _ready() -> void:
	_game = get_parent()
	if _game.has_signal("room_restarted"): _game.room_restarted.connect(_on_room_restarted)
	var m := get_node_or_null(monster) as Node3D
	if m:
		m.visible = false
		if m is SombraMonster: (m as SombraMonster).active = false
	for p in red_lights:
		var l := get_node_or_null(p) as Light3D
		if l: l.visible = false
	var portal_node := get_node_or_null(portal)
	if portal_node and portal_node.has_signal("entered"): portal_node.entered.connect(_on_escaped)
	for p in rising_hazards:
		var h := get_node_or_null(p) as Node3D
		if h == null: continue
		h.set_meta("rise_to", h.position)
		h.position.y -= rise_depth
		# Gas vents (rise_depth 0) stay visible on the floor, inert, until the core overloads.
		h.visible = rise_depth <= 0.0
		h.set("enabled", false)

func begin() -> void:
	var m := get_node_or_null(monster) as Node3D
	if m == null or running: return
	_index = 0
	var start := (get_node(route[0]) as Node3D).global_position
	m.global_position = start + Vector3(0, -10.0, 0)
	m.visible = true
	var we := get_tree().current_scene.find_child("WorldEnvironment", true, false) as WorldEnvironment
	if we and we.environment:
		_env = we.environment
		_fog_base = _env.fog_light_color
	_game.call("_show_message", start_message, 4.5)
	_game._sfx("death_sting", -2.0)
	_raise_hazards()
	for p in red_lights:
		var l := get_node_or_null(p) as Light3D
		if l: l.visible = true
	# It rises out of the core's pit before it moves.
	var tw := create_tween().set_parallel(true)
	tw.tween_property(m, "global_position:y", start.y, rise_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(_game, "cinematic_shake", 0.18, rise_time * 0.5)
	await tw.finished
	_game.cinematic_shake = 0.0
	running = true
	var state := get_node_or_null("/root/GameState")
	if state: state.chasers = 1

func _process(delta: float) -> void:
	if not running: return
	_clock += delta
	var m := get_node_or_null(monster) as SombraMonster
	var body: Node3D = _game.body
	if m == null or body == null: return
	if safe_room > 0 and _game.room_index >= safe_room and not _game.dying:
		_reach_safety(m)
		return
	if teleport_room > 0 and not _teleported and _game.room_index == teleport_room:
		_teleported = true
		_index = teleport_route_index
		m.global_position = (get_node(teleport_to) as Node3D).global_position
		_game._sfx("monster_growl", 0.0)
	if _hold > 0.0 or _game.dying:
		_hold -= delta
		_update_mood(99.0)
		return
	var gap := Vector2(body.global_position.x - m.global_position.x, body.global_position.z - m.global_position.z).length()
	var speed := close_speed
	if gap > far_gap: speed = catch_up_speed
	elif gap > near_gap: speed = pursue_speed
	# Follow the route while it leads toward the body; if the body is behind it, go straight for it.
	var target := body.global_position
	if _index < route.size():
		var rp := (get_node(route[_index]) as Node3D).global_position
		if Vector2(rp.x - m.global_position.x, rp.z - m.global_position.z).length() < 1.2:
			_index += 1
		elif rp.distance_to(body.global_position) < m.global_position.distance_to(body.global_position) - 0.5:
			target = rp
	if m.has_method("_move_to"):
		m._move_to(target, speed, delta, 0.4)
		m._animate(delta)
		m._sounds(delta)
	if gap < catch_distance:
		_hold = restart_delay + 0.8
		_game.on_player_caught(m)
	_update_mood(gap)

func _update_mood(gap: float) -> void:
	var close := clampf(1.0 - (gap - catch_distance) / (far_gap * 1.4), 0.0, 1.0)
	if _env: _env.fog_light_color = _fog_base.lerp(chase_fog_color, 0.25 + 0.45 * close)
	_game.cinematic_shake = 0.02 + close * 0.09
	var music := get_node_or_null("/root/Music")
	if music: music.set_darkness(0.3 + close * 0.6)
	for p in red_lights:
		var l := get_node_or_null(p) as Light3D
		if l: l.light_energy = (2.0 + 2.0 * sin(_clock * 6.0)) * (0.5 + close)

## A death in the chase: the body is back at its room's spawn; the giant waits at that room's
## restart point (one per room, behind the body: never between it and the way out).
func _on_room_restarted(_index_room: int) -> void:
	if not running: return
	var m := get_node_or_null(monster) as Node3D
	if m == null: return
	# The restart point inside the body's room (its whole length: a point near the room's edge
	# counts too). If none matches, the one farthest from the body: the giant must never wait
	# next to the spawn, or every restart would be another death.
	var body_now: Node3D = _game.body
	var chosen: Node3D = null
	var farthest: Node3D = null
	for p in restart_points:
		var point := get_node_or_null(p) as Node3D
		if point == null: continue
		if farthest == null or point.global_position.distance_to(body_now.global_position) > farthest.global_position.distance_to(body_now.global_position): farthest = point
		if chosen == null and _game._room().contains_z(point.global_position.z): chosen = point
	if chosen == null: chosen = farthest
	if chosen: m.global_position = chosen.global_position
	# Route points already behind the body are done.
	_index = 0
	var body: Node3D = _game.body
	while _index < route.size() and (get_node(route[_index]) as Node3D).global_position.z > body.global_position.z - 1.0:
		_index += 1
	for p in keep_off:
		var threat := get_node_or_null(p)
		if threat: threat.set("active", false)
	for p in rising_hazards:
		var h := get_node_or_null(p)
		if h: h.set("enabled", true)
	for p in keep_open:
		var gate := get_node_or_null(p)
		if gate and gate.has_method("open"): gate.call_deferred("open")
	_hold = restart_delay

func _on_escaped() -> void:
	running = false
	var state := get_node_or_null("/root/GameState")
	if state: state.chasers = 0
	_calm_down()

## The body made it into the portal room: the door slams behind it, the giant stops at the
## threshold, roars and sinks into the dark. From here on the portal room is safe.
func _reach_safety(m: SombraMonster) -> void:
	running = false
	escaped = true
	var state := get_node_or_null("/root/GameState")
	if state: state.chasers = 0
	var door := get_node_or_null(seal_door)
	if door:
		keep_open.erase(seal_door)
		if door.has_method("close"): door.call("close")
	_game._sfx("monster_growl", 2.0)
	_game.cinematic_shake = 0.35
	for p in red_lights:
		var l := get_node_or_null(p) as Light3D
		if l: create_tween().tween_property(l, "light_energy", 0.0, 1.5)
	_calm_down()
	var tw := create_tween()
	tw.tween_interval(1.6)
	tw.tween_property(m, "global_position:y", m.global_position.y - 14.0, 3.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void: m.visible = false)

func _raise_hazards() -> void:
	var delay := 0.0
	for p in rising_hazards:
		var h := get_node_or_null(p) as Node3D
		if h == null or not h.has_meta("rise_to"): continue
		h.visible = true
		var tw := create_tween()
		tw.tween_interval(delay)
		tw.tween_property(h, "position", h.get_meta("rise_to") as Vector3, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_callback(func() -> void: h.set("enabled", true))
		delay += 0.12
	_game._sfx("column_grind", -2.0)

func _calm_down() -> void:
	if _env:
		var tw := create_tween()
		tw.tween_property(_env, "fog_light_color", _fog_base, 2.5)
	var t2 := create_tween()
	t2.tween_property(_game, "cinematic_shake", 0.0, 1.2)
