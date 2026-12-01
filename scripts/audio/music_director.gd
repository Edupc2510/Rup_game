extends Node
## Adaptive music (autoload "Music", scene scenes/audio/music_director.tscn). The base track never
## stops between sequences; danger layers fade in and out on top of it. Every player is a child of
## the scene (swap streams, change volumes and fade times in the Inspector).
##   Explore  — the base music during the game (fundamento; ducks under the chase).
##   Menu     — the base on the title and the ending.
##   Tension  — a dark drone: the red light searching, the Extractor's sensor filling, its nearness.
##   Souls    — the voices inside the Extractor: how close its darkness is.
##   Chase    — the chase music: any chase (2D devourer, final chase, hub hunt).
##   Dread    — darkness consuming the world (cinematics set `darkness`).
## The game is read, not told: threat = SombraRedLight/SombraMonster get_threat(), chasing =
## GameState.chasers or a monster is_chasing(), nearness = SombraSoulShroud.proximity. Stingers mark
## the moments (being spotted, a chase starting). Buses: Music > Layers (default_bus_layout.tres).

## Loudest volume (dB) of each layer when it is fully in.
@export var explore_db := -9.0
@export var explore_ducked_db := -21.0
@export var menu_db := -8.0
@export var tension_db := -12.0
@export var souls_db := -10.0
@export var chase_db := -6.0
@export var dread_db := -8.0
## Seconds a layer takes to come in / go out completely.
@export var fade_in := 2.5
@export var fade_out := 4.0
@export var chase_fade_in := 1.2
@export var sting_spotted := "res://assets/audio/musicalización y sonidos/SONIDOS GENERAL/sonidotension2.mp3"
@export var sting_chase := "res://assets/audio/musicalización y sonidos/SONIDOS GENERAL/sonidotension1.mp3"
@export var sting_cooldown := 9.0
@export var menu_sequences: PackedStringArray = ["title", "ending", ""]

## 0..1 set by cinematics (the Star Gate darkness, the final chase).
var darkness := 0.0
var _levels: Dictionary = {}
var _was_chasing := false
var _was_spotted := false
var _sting_left := 0.0
## 0..1: how much the base is ducked under the chase (eased, never a jump).
var _duck := 0.0

const LAYERS := ["Explore", "Menu", "Tension", "Souls", "Chase", "Dread"]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for n in LAYERS:
		var p := get_node_or_null(n) as AudioStreamPlayer
		if p == null: continue
		_levels[n] = 0.0
		p.volume_db = -80.0
		if p.stream: p.play()

func _process(delta: float) -> void:
	var state := get_node_or_null("/root/GameState")
	var seq: String = state.current_sequence if state else ""
	var menu := seq in menu_sequences
	var threat := 0.0
	var chasing := state != null and int(state.chasers) > 0
	for t in get_tree().get_nodes_in_group("sombra_threat"):
		var node := t as Node3D
		if node and not node.is_visible_in_tree(): continue
		if t.has_method("get_threat"): threat = maxf(threat, float(t.get_threat()))
		if t.has_method("is_chasing") and t.is_chasing(): chasing = true
	var near := 0.0
	for s in get_tree().get_nodes_in_group("sombra_shroud"):
		if (s as Node3D).is_visible_in_tree(): near = maxf(near, float(s.get("proximity")))
	darkness = move_toward(darkness, 0.0, delta * 0.05)
	var targets := {
		"Explore": 0.0 if menu else 1.0,
		"Menu": 1.0 if menu else 0.0,
		"Tension": 0.0 if menu else clampf(maxf(maxf(threat, near * 0.8), darkness * 0.7), 0.0, 1.0),
		"Souls": 0.0 if menu else clampf(maxf(near, darkness * 0.5), 0.0, 1.0),
		"Chase": 1.0 if chasing and not menu else 0.0,
		"Dread": 0.0 if menu else clampf(darkness, 0.0, 1.0),
	}
	_duck = move_toward(_duck, 1.0 if chasing else 0.0, delta / (chase_fade_in if chasing else fade_out))
	for n in targets:
		if not _levels.has(n): continue
		var target: float = targets[n]
		var up := chase_fade_in if n == "Chase" else fade_in
		var rate := 1.0 / maxf(0.05, up if target > _levels[n] else fade_out)
		_levels[n] = move_toward(_levels[n], target, delta * rate)
		var p := get_node(n) as AudioStreamPlayer
		var top := _top_db(n, chasing)
		p.volume_db = -80.0 if _levels[n] < 0.002 else top + linear_to_db(_levels[n])
	# Stingers.
	_sting_left = maxf(0.0, _sting_left - delta)
	var spotted := threat > 0.55
	if chasing and not _was_chasing: _sting(sting_chase, -3.0, true)
	elif spotted and not _was_spotted: _sting(sting_spotted, -6.0, false)
	_was_chasing = chasing
	_was_spotted = spotted

func _top_db(n: String, chasing: bool) -> float:
	match n:
		"Explore": return lerpf(explore_db, explore_ducked_db, _duck)
		"Menu": return menu_db
		"Tension": return tension_db
		"Souls": return souls_db
		"Chase": return chase_db
		"Dread": return dread_db
	return -80.0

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
