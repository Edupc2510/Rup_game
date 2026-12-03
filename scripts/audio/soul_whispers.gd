class_name SombraSoulWhispers
extends Node3D
## Final iteration 2 — the boss room's (04_TheCore) ambience of souls: whispers and distant cries
## from inside the core, heard from different points of the room (3D), with random gaps, pitch and
## volume so they never repeat the same way. They only sound while the player is in this room
## (the parent SombraRoom is the active room of the sequence) and fade out when they leave.
## Every value is editable in the Inspector; the emitter points are the Marker3D children.

@export var sounds: Array[AudioStream] = []
## Random gap between two voices (seconds).
@export var min_gap := 6.0
@export var max_gap := 13.0
@export var volume_db := -4.0
## Random extra volume per voice (± dB).
@export var volume_jitter := 5.0
@export var pitch_min := 0.82
@export var pitch_max := 1.08
@export var max_distance := 34.0

var _players: Array[AudioStreamPlayer3D] = []
var _wait := 3.0
var _last := -1

func _ready() -> void:
	var points: Array[Node3D] = []
	for c in get_children():
		if c is Marker3D: points.append(c)
	if points.is_empty(): points.append(self)
	for p in points:
		var a := AudioStreamPlayer3D.new()
		a.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
		a.max_distance = max_distance
		a.unit_size = 6.0
		a.attenuation_filter_cutoff_hz = 3500.0
		p.add_child(a)
		_players.append(a)
	_wait = randf_range(2.0, 5.0)

func _process(delta: float) -> void:
	var active := _room_active()
	for a in _players:
		# Leaving the room: the voices fade out instead of being cut.
		if not active and a.playing:
			a.volume_db -= delta * 30.0
			if a.volume_db < -50.0: a.stop()
	if not active or sounds.is_empty() or _players.is_empty(): return
	_wait -= delta
	if _wait > 0.0: return
	_wait = randf_range(min_gap, max_gap)
	var free := _players.filter(func(a: AudioStreamPlayer3D) -> bool: return not a.playing)
	if free.is_empty(): return
	var player: AudioStreamPlayer3D = free[randi() % free.size()]
	var k := randi() % sounds.size()
	if k == _last and sounds.size() > 1: k = (k + 1) % sounds.size()
	_last = k
	player.stream = sounds[k]
	player.pitch_scale = randf_range(pitch_min, pitch_max)
	player.volume_db = volume_db + randf_range(-volume_jitter, volume_jitter * 0.4)
	player.play()

func _room_active() -> bool:
	var room := get_parent() as Node3D
	var game := get_tree().current_scene
	if game == null or room == null: return false
	if game.has_method("_in_active_room"): return game._in_active_room(room)
	return true
