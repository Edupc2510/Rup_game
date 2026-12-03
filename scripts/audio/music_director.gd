extends Node
## Adaptive music (autoload "Music", scene scenes/audio/music_director.tscn). Final iteration: the
## new soundtrack (assets/audio/soundtrack/, copied from references/Assets/Audio). Layers never
## restart on an event: each one fades toward a target level, every frame, through the buses
## Music > Layers (default_bus_layout.tres). Every player is a child of the scene (swap streams,
## change volumes and fade times in the Inspector).
##   Base      — the music of the place. Two players cross-fade when the place changes:
##               `fondo_mundoAbierto` in the open world, the exploration track everywhere else.
##   Room      — the ambience of the room the body is in (`sala_1`..`sala_4` in the installations and
##               the core, `puerta` in the Star Gate hall); cross-fades between rooms (two players).
##   Menu      — the main menu.   Credits — the ending and its credits.
##   Tension   — a dark drone: a red light searching, the giant's sensor filling.
##   Heartbeat — `latidos_corazon`: only while the giant (or its darkness) is near. Never constant.
##   Souls     — `gritos_almas`: the souls trapped in the giant. Faint, only when it is close.
##   Alert     — `alerta_enemigo`: while something has spotted the body (detection).
##   Chase     — `persecucion`: any chase (2D devourer, hub hunt, final chase).
##   Dread     — darkness consuming the world (cinematics set `darkness`).
## The game is read, not told: threat = get_threat() of the "sombra_threat" group, chasing =
## GameState.chasers or a monster is_chasing(), nearness = distance to an active giant and
## SombraSoulShroud.proximity, the room = room_index of the "sombra_game" node.

## Loudest volume (dB) of each layer when it is fully in.
@export var base_db := -10.0
@export var base_in_rooms_db := -16.0
@export var base_ducked_db := -24.0
@export var room_db := -9.0
@export var menu_db := -7.0
@export var credits_db := -6.0
@export var tension_db := -14.0
@export var heartbeat_db := -6.0
@export var souls_db := -15.0
@export var alert_db := -11.0
@export var chase_db := -5.0
@export var dread_db := -10.0
## Seconds a layer takes to come in / go out completely.
@export var fade_in := 2.5
@export var fade_out := 4.0
@export var chase_fade_in := 1.0
@export var crossfade := 3.0
## Distances (m) to an active giant: the heartbeat starts at `near_far` and is full at `near_close`.
@export var near_far := 26.0
@export var near_close := 7.0
## Base track per sequence id (missing = default_base; null = no base music, ambience only).
@export var default_base: AudioStream
@export var hub_base: AudioStream
@export var sequence_music: Dictionary = {}
## Ambience per sequence: an array; room N of the sequence plays entry N-1 (wrapping). Sequences
## without rooms (the 2D tutorial, the hub) play entry 0. A null entry = no ambience in that room.
@export var sequence_ambience: Dictionary = {}
## Rooms whose ambience is music (it replaces the base instead of sitting under it): "seq:room".
@export var music_rooms: PackedStringArray = ["discovery:2"]
## Old single-sequence setup (kept for compatibility; sequence_ambience takes precedence).
@export var room_streams: Array[AudioStream] = []
@export var door_hall_stream: AudioStream
@export var room_sequences: PackedStringArray = ["installation_1", "installation_2", "boss"]
@export var sting_spotted := "res://assets/audio/enemy/spotted_1.mp3"
@export var sting_chase := "res://assets/audio/enemy/spotted_2.mp3"
## Heartbeat while hidden (final iteration 2): its level follows how close the enemy's eyes are.
@export var hidden_heartbeat_db := -2.0
@export var sting_cooldown := 9.0
@export var menu_sequences: PackedStringArray = ["title", ""]
@export var credits_sequences: PackedStringArray = ["ending"]

## 0..1 set by cinematics (the Star Gate darkness, the final chase).
var darkness := 0.0
## 0..1 forced from outside (a cinematic can hold the heartbeat, e.g. the giant's presentation).
var forced_near := 0.0
var _levels: Dictionary = {}
var _was_chasing := false
var _was_spotted := false
var _sting_left := 0.0
var _duck := 0.0
var _base_slot := 0
var _room_slot := 0
var _base_stream: AudioStream
var _room_stream: AudioStream
var _room_ab := [0.0, 0.0]
var _base_ab := [0.0, 0.0]

const LAYERS := ["Menu", "Credits", "Tension", "Heartbeat", "Souls", "Alert", "Chase", "Dread"]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for n in LAYERS + ["BaseA", "BaseB", "RoomA", "RoomB"]:
		var p := get_node_or_null(n) as AudioStreamPlayer
		if p == null: continue
		_levels[n] = 0.0
		p.volume_db = -80.0
		_loop(p.stream)
		if p.stream and n in LAYERS: p.play()
	for s in room_streams + [default_base, hub_base, door_hall_stream]: _loop(s)
	for s in sequence_music.values(): _loop(s)
	for list in sequence_ambience.values():
		for s in list: _loop(s)

func _loop(stream: AudioStream) -> void:
	if stream is AudioStreamMP3: (stream as AudioStreamMP3).loop = true
	elif stream is AudioStreamOggVorbis: (stream as AudioStreamOggVorbis).loop = true

func _process(delta: float) -> void:
	var state := get_node_or_null("/root/GameState")
	var seq: String = state.current_sequence if state else ""
	var menu := seq in menu_sequences
	var credits := seq in credits_sequences
	var quiet := menu or credits
	var threat := 0.0
	var chasing := state != null and int(state.chasers) > 0
	for t in get_tree().get_nodes_in_group("sombra_threat"):
		var node := t as Node3D
		if node and not node.is_visible_in_tree(): continue
		if t.has_method("get_threat"): threat = maxf(threat, float(t.get_threat()))
		if t.has_method("is_chasing") and t.is_chasing(): chasing = true
	var near := _giant_nearness()
	for s in get_tree().get_nodes_in_group("sombra_shroud"):
		if (s as Node3D).is_visible_in_tree(): near = maxf(near, float(s.get("proximity")))
	near = maxf(near, forced_near)
	darkness = move_toward(darkness, 0.0, delta * 0.05)
	_update_base(seq, quiet, delta)
	_update_room(seq, quiet, delta)
	var spotted := threat > 0.55
	# Hidden in a locker: the heartbeat answers the enemy's eyes — loud when they sweep close, fading
	# as they move away, gone when the danger has passed.
	var player := get_tree().get_first_node_in_group("sombra_player") as Node3D
	hidden = player != null and bool(player.get_meta("hidden", false))
	eye_level = _eye_level(player) if hidden else 0.0
	var targets := {
		"Menu": 1.0 if menu else 0.0,
		"Credits": 1.0 if credits else 0.0,
		"Tension": 0.0 if quiet else clampf(maxf(threat * 0.8, darkness * 0.7), 0.0, 1.0),
		# The heartbeat answers nearness only (above a threshold): never a constant bed.
		"Heartbeat": 0.0 if quiet else (smoothstep(0.05, 0.85, eye_level) if hidden else clampf(maxf(smoothstep(0.35, 0.95, near), 1.0 if chasing else 0.0), 0.0, 1.0)),
		"Souls": 0.0 if quiet else clampf(smoothstep(0.45, 1.0, near) * 0.8 + darkness * 0.3, 0.0, 1.0),
		"Alert": 0.0 if quiet else (1.0 if spotted and not chasing else clampf(threat - 0.2, 0.0, 0.6)),
		"Chase": 1.0 if chasing and not quiet else 0.0,
		"Dread": 0.0 if quiet else clampf(darkness, 0.0, 1.0),
	}
	_duck = move_toward(_duck, 1.0 if chasing else 0.0, delta / (chase_fade_in if chasing else fade_out))
	for n in targets:
		if not _levels.has(n): continue
		var target: float = targets[n]
		var up := chase_fade_in if n == "Chase" or n == "Alert" else fade_in
		var rate := 1.0 / maxf(0.05, up if target > _levels[n] else fade_out)
		_levels[n] = move_toward(_levels[n], target, delta * rate)
		_apply(n, _top_db(n))
	_sting_left = maxf(0.0, _sting_left - delta)
	if chasing and not _was_chasing: _sting(sting_chase, -3.0, true)
	elif spotted and not _was_spotted: _sting(sting_spotted, -6.0, false)
	_was_chasing = chasing
	_was_spotted = spotted

func _apply(n: String, top: float) -> void:
	var p := get_node_or_null(n) as AudioStreamPlayer
	if p == null: return
	var level: float = _levels[n]
	p.volume_db = -80.0 if level < 0.002 else top + linear_to_db(level)
	# Layers that are out stay silent but keep their place in the track (no restart on return).
	p.stream_paused = level < 0.002

func _top_db(n: String) -> float:
	match n:
		"Menu": return menu_db
		"Credits": return credits_db
		"Tension": return tension_db
		"Heartbeat": return hidden_heartbeat_db if hidden else heartbeat_db
		"Souls": return souls_db
		"Alert": return alert_db
		"Chase": return chase_db
		"Dread": return dread_db
	return -80.0

## True while the player hides; 0..1 how close the enemy's eyes are (red lights, the giant's gaze).
var hidden := false
var eye_level := 0.0

func _eye_level(player: Node3D) -> float:
	if player == null: return 0.0
	var level := 0.0
	for light in get_tree().get_nodes_in_group("sombra_red_light"):
		if not light.get("active") or not light.get("in_active_room"): continue
		var spot: Dictionary = light.get_spot()
		if not spot.get("lit", false): continue
		var c: Vector3 = spot.center
		var d := Vector2(c.x - player.global_position.x, c.z - player.global_position.z).length() - float(spot.radius)
		level = maxf(level, clampf(1.0 - d / 7.0, 0.0, 1.0))
	for m in get_tree().get_nodes_in_group("sombra_monster"):
		var monster := m as Node3D
		if monster == null or not monster.is_visible_in_tree() or not bool(monster.get("active")): continue
		level = maxf(level, smoothstep(22.0, 5.0, monster.global_position.distance_to(player.global_position)))
		if monster.has_method("get_threat"): level = maxf(level, float(monster.get_threat()))
	return level

func _current_room() -> int:
	var game := get_tree().get_first_node_in_group("sombra_game")
	return int(game.get("room_index")) if game and game.get("room_index") != null else 0

## The place's music: a cross-fade between two players when the wanted track changes.
func _update_base(seq: String, quiet: bool, delta: float) -> void:
	var wanted: AudioStream = null if quiet else (hub_base if seq == "hub" and hub_base else default_base)
	if not quiet and sequence_music.has(seq): wanted = sequence_music[seq]
	if not quiet and ("%s:%d" % [seq, _current_room()]) in music_rooms: wanted = null
	if wanted != _base_stream:
		_base_stream = wanted
		if wanted:
			_base_slot = 1 - _base_slot
			var p := get_node_or_null(["BaseA", "BaseB"][_base_slot]) as AudioStreamPlayer
			if p:
				p.stream = wanted
				p.play()
	var top := base_in_rooms_db if seq in room_sequences else base_db
	top = lerpf(top, base_ducked_db, _duck)
	for i in range(2):
		var target := 1.0 if i == _base_slot and _base_stream != null else 0.0
		_base_ab[i] = move_toward(_base_ab[i], target, delta / crossfade)
		var p := get_node_or_null(["BaseA", "BaseB"][i]) as AudioStreamPlayer
		if p == null: continue
		p.volume_db = -80.0 if _base_ab[i] < 0.002 else top + linear_to_db(_base_ab[i])
		if _base_ab[i] < 0.002 and p.playing and i != _base_slot: p.stop()

## The room's ambience (installations, the core, the Star Gate hall).
func _update_room(seq: String, quiet: bool, delta: float) -> void:
	var wanted: AudioStream = null
	if not quiet and sequence_ambience.has(seq):
		var list: Array = sequence_ambience[seq]
		var room := _current_room()
		if not list.is_empty(): wanted = list[(maxi(room, 1) - 1) % list.size()]
	elif not quiet:
		var game := get_tree().get_first_node_in_group("sombra_game")
		var room := int(game.get("room_index")) if game and game.get("room_index") != null else 0
		if seq in room_sequences and room > 0 and not room_streams.is_empty():
			wanted = room_streams[(room - 1) % room_streams.size()]
			# The portal room of the core is the arrival: no room drone there.
			if seq == "boss" and room >= 5: wanted = null
		elif seq == "discovery" and room == 2:
			wanted = door_hall_stream
	if wanted != _room_stream:
		_room_stream = wanted
		if wanted:
			_room_slot = 1 - _room_slot
			var p := get_node_or_null(["RoomA", "RoomB"][_room_slot]) as AudioStreamPlayer
			if p:
				p.stream = wanted
				p.play()
	for i in range(2):
		var target := 1.0 if i == _room_slot and _room_stream != null else 0.0
		_room_ab[i] = move_toward(_room_ab[i], target, delta / crossfade)
		var p := get_node_or_null(["RoomA", "RoomB"][i]) as AudioStreamPlayer
		if p == null: continue
		p.volume_db = -80.0 if _room_ab[i] < 0.002 else lerpf(room_db, room_db - 8.0, _duck) + linear_to_db(_room_ab[i])
		if _room_ab[i] < 0.002 and p.playing and i != _room_slot: p.stop()

## 0..1: how close the nearest active, visible giant (SombraMonster) is to the player.
func _giant_nearness() -> float:
	var player := get_tree().get_first_node_in_group("sombra_player") as Node3D
	if player == null: return 0.0
	var best := 0.0
	for m in get_tree().get_nodes_in_group("sombra_monster"):
		var monster := m as Node3D
		if monster == null or not monster.is_visible_in_tree() or not bool(monster.get("active")): continue
		var d := monster.global_position.distance_to(player.global_position)
		best = maxf(best, smoothstep(near_far, near_close, d))
	return best

func _sting(path: String, volume: float, force: bool) -> void:
	if path == "" or not ResourceLoader.exists(path): return
	if _sting_left > 0.0 and not force: return
	_sting_left = sting_cooldown
	var p := AudioStreamPlayer.new()
	p.stream = load(path)
	p.volume_db = volume
	p.bus = "Layers"
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()

## For cinematics: raise the darkness layer (it decays by itself).
func set_darkness(v: float) -> void:
	darkness = maxf(darkness, clampf(v, 0.0, 1.0))

## Debug/inspection: the current level (0..1) of a layer.
func level(layer: String) -> float:
	if layer in ["BaseA", "BaseB"]: return _base_ab[0 if layer == "BaseA" else 1]
	if layer in ["RoomA", "RoomB"]: return _room_ab[0 if layer == "RoomA" else 1]
	return float(_levels.get(layer, 0.0))
