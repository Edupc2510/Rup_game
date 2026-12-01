class_name SombraPresence
extends Node3D
## The Extractor felt but not seen (rooms of the boss level, iteration 7). While the body is in
## `room` (main.gd room index), every `interval` seconds the giant "passes by" outside:
##  - heavy footfalls from this node's position (3D sound) with a small camera tremor each;
##  - its shadow (`shadow_caster`: shadows-only meshes) slides across a light, from its rest
##    position by `shadow_travel`, so a huge silhouette crosses the walls and floor;
##  - dark fog (`fog`: a FogVolume) thickens for a moment, as if it breathed into the room;
##  - a red glint (`glint`: any Light3D) flares, as if something looked in.
## Nothing here can catch the player: the danger stays in the red windows / sweeps.

@export var room := 1
@export var interval := Vector2(13.0, 21.0)
@export var first_delay := 5.0
@export var steps := 5
@export var step_gap := 1.15
@export var footstep := "res://assets/audio/musicalización y sonidos/SONIDOS GENERAL/sonido4.mp3"
@export var footstep_volume_db := -8.0
## Metres of camera jolt per footfall (main.cinematic_shake).
@export var tremor := 0.05
@export var shadow_caster: NodePath
@export var shadow_travel := Vector3(14, 0, 0)
@export var fog: NodePath
@export var fog_peak_density := 0.35
@export var glint: NodePath
@export var growl := "res://assets/audio/external/ghost_moan.mp3"
@export var growl_volume_db := -14.0

var _timer := 0.0
var _busy := false
var _game: Node
var _player: AudioStreamPlayer3D
var _shadow_rest := Vector3.ZERO
var _fog_mat: FogMaterial
var _glint_energy := 0.0

func _ready() -> void:
	_timer = first_delay
	_player = AudioStreamPlayer3D.new()
	_player.max_distance = 80.0
	_player.unit_size = 18.0
	_player.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	add_child(_player)
	var caster := get_node_or_null(shadow_caster) as Node3D
	if caster:
		_shadow_rest = caster.position
		caster.visible = false
	var f := get_node_or_null(fog) as FogVolume
	if f and f.material:
		_fog_mat = (f.material as FogMaterial).duplicate()
		_fog_mat.density = 0.0
		f.material = _fog_mat
	var g := get_node_or_null(glint) as Light3D
	if g:
		_glint_energy = g.light_energy
		g.light_energy = 0.0

func _process(delta: float) -> void:
	if _game == null: _game = get_tree().get_first_node_in_group("sombra_game")
	if _game == null or _busy or _game.get("room_index") != room: return
	_timer -= delta
	if _timer <= 0.0:
		_timer = randf_range(interval.x, interval.y)
		_pass_by()

func _pass_by() -> void:
	_busy = true
	var caster := get_node_or_null(shadow_caster) as Node3D
	var total := steps * step_gap
	if caster:
		caster.visible = true
		caster.position = _shadow_rest
		var tw := create_tween()
		tw.tween_property(caster, "position", _shadow_rest + shadow_travel, total).set_trans(Tween.TRANS_SINE)
		tw.tween_callback(func() -> void: caster.visible = false)
	if _fog_mat:
		var tf := create_tween()
		tf.tween_property(_fog_mat, "density", fog_peak_density, total * 0.4)
		tf.tween_property(_fog_mat, "density", 0.0, total * 0.8)
	var g := get_node_or_null(glint) as Light3D
	if g:
		var tg := create_tween()
		tg.tween_interval(total * 0.35)
		tg.tween_property(g, "light_energy", _glint_energy, 0.25)
		tg.tween_interval(0.6)
		tg.tween_property(g, "light_energy", 0.0, 0.8)
	_one_shot(growl, growl_volume_db)
	for k in range(steps):
		if not is_inside_tree() or _game.get("room_index") != room: break
		_one_shot(footstep, footstep_volume_db + (k * 1.5 if k < steps / 2 else (steps - k) * 1.5))
		if _game.get("cinematic_shake") != null:
			_game.cinematic_shake = tremor
			get_tree().create_timer(0.25).timeout.connect(func() -> void:
				if is_instance_valid(_game) and _game.cinematic_shake <= tremor: _game.cinematic_shake = 0.0)
		await get_tree().create_timer(step_gap).timeout
	_busy = false

func _one_shot(path: String, volume: float) -> void:
	if path == "" or not ResourceLoader.exists(path): return
	# One player per sound, so footfalls never cut the voices off.
	var p := _player.duplicate() as AudioStreamPlayer3D
	add_child(p)
	p.stream = load(path)
	p.volume_db = volume
	p.pitch_scale = randf_range(0.85, 1.0)
	p.finished.connect(p.queue_free)
	p.play()
