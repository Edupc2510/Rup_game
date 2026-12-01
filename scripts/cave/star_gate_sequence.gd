class_name SombraStarGateSequence
extends Node3D
## The return to the Star Gate with the complete star (cavern of s2c_discovery_cave.tscn).
## Runs only when the body came in from the open world (main.arrived_from == `entry_id`) and the
## player has both fragments. Visual and sound beats, all tunable here:
##  1. The body walks by itself to `stand_point` and stops before the Gate.
##  2. The ground starts to tremble; black fog devours the screen from its edges inward
##     (shaders/devouring_darkness.gdshader) while the cave's lights die.
##  3. Red light floods in from behind: the Extractor is there. Its shadow ("ShadowCaster", a
##     shadows-only shape) climbs over the Gate.
##  4. The two empty rays of the star ignite, the leaves part, light pours out.
##  5. Control returns: run. Crossing the threshold loads the boss; if the darkness closes first,
##     a red flash puts the body back at the stand point (the Gate stays open).

@export var entry_id := "from_hub"
@export var gate: NodePath
@export var stand_point: NodePath
## Red light(s) behind the body (hidden until the Extractor arrives).
@export var red_lights: Array[NodePath] = []
## The Extractor's presence: a shadows-only silhouette between the red light and the Gate.
@export var shadow_caster: NodePath
## Light that pours out of the open Gate.
@export var beyond: Array[NodePath] = []
@export var next_sequence := "boss"
@export_multiline var returning_message := "Los dos fragmentos arden en tu tela. La estrella de la puerta te reconoce."
@export_group("Timing (s)")
@export var tremble_time := 4.0
@export var devour_time := 2.6
@export var open_time := 2.4
@export var run_time := 11.0
@export_group("Darkness")
## Darkness (0..1) while the gate opens and while running (the centre stays visible).
@export_range(0.0, 1.0) var darkness_peak := 0.93
@export_range(0.0, 1.0) var darkness_run := 0.68
@export var shake_peak := 0.16
@export_group("Sound")
@export var rumble := "res://assets/audio/musicalización y sonidos/SONIDOS GENERAL/AMBIENTE 3.mp3"
@export var footfall := "res://assets/audio/musicalización y sonidos/SONIDOS GENERAL/sonido4.mp3"
@export var arrival_sting := "res://assets/audio/musicalización y sonidos/SONIDOS GENERAL/sonidotension1.mp3"
@export var gate_sound := "res://assets/audio/musicalización y sonidos/SONIDOS GENERAL/ABRIR O DESBLOQUEAR.mp3"
@export var souls := "res://assets/audio/external/ghost_moan.mp3"

var game: Node
var overlay: ColorRect
var _mat: ShaderMaterial
var _running := false
var _run_left := 0.0
var _crossed := false
var _dimmed: Dictionary = {}

func _ready() -> void:
	for p in red_lights: _set_visible(p, false)
	for p in beyond: _set_visible(p, false)
	_set_visible(shadow_caster, false)
	call_deferred("_check_start")

func _check_start() -> void:
	game = get_tree().get_first_node_in_group("sombra_game")
	var state := get_node_or_null("/root/GameState")
	if game == null or state == null: return
	if game.get("arrived_from") != entry_id or not state.has_star(): return
	_build_overlay()
	# The room's usual line ("le faltan dos rayos") is no longer true.
	game.call("_show_message", returning_message, 4.0)
	_run_sequence()

## Also callable from tests or the editor's F1 menu flow.
func _run_sequence() -> void:
	game.input_locked = true
	var stand := get_node(stand_point) as Node3D
	game.autopilot_target = stand.global_position
	var t := 0.0
	while is_inside_tree() and game.autopilot_target != null and t < 7.0:
		await get_tree().process_frame
		t += get_process_delta_time()
	game.autopilot_target = null
	await _wait(0.6)
	if not is_inside_tree(): return
	# 2) The world trembles and darkens from the edges.
	var rumble_player := _play(rumble, -30.0, true)
	var steps := _footsteps()
	_dim_room_lights(0.35, tremble_time + devour_time)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(game, "cinematic_shake", shake_peak * 0.45, tremble_time)
	tw.tween_method(_set_darkness, 0.0, 0.55, tremble_time).set_ease(Tween.EASE_IN)
	if rumble_player: tw.tween_property(rumble_player, "volume_db", -6.0, tremble_time)
	await tw.finished
	if not is_inside_tree(): return
	var tw2 := create_tween().set_parallel(true)
	tw2.tween_property(game, "cinematic_shake", shake_peak, devour_time)
	tw2.tween_method(_set_darkness, 0.55, darkness_peak, devour_time).set_ease(Tween.EASE_IN)
	await tw2.finished
	if not is_inside_tree(): return
	# 3) Red light behind: it is here.
	_play(arrival_sting, -2.0)
	_play(souls, -8.0)
	for p in red_lights: _set_visible(p, true)
	_set_visible(shadow_caster, true)
	var caster := get_node_or_null(shadow_caster) as Node3D
	if caster:
		var full := caster.scale
		caster.scale = full * 0.7
		create_tween().tween_property(caster, "scale", full, 3.0).set_ease(Tween.EASE_OUT)
	_mat.set_shader_parameter("red", 1.0)
	_flicker_red()
	await _wait(1.1)
	if not is_inside_tree(): return
	# 4) The star completes and the Gate opens.
	_open_gate()
	create_tween().tween_method(_set_darkness, darkness_peak, darkness_run, open_time)
	await _wait(open_time)
	if not is_inside_tree(): return
	# 5) Run.
	steps.set_meta("stop", true)
	game.input_locked = false
	game.call("_show_message", "¡Corre! ¡Cruza la puerta!", 3.0)
	_running = true
	_run_left = run_time

func _process(delta: float) -> void:
	if not _running or _crossed: return
	_run_left -= delta
	var g := get_node(gate) as Node3D
	var body: Node3D = game.body
	_set_darkness(lerpf(darkness_run, 0.985, 1.0 - _run_left / run_time))
	if body.global_position.z < g.global_position.z - 0.2:
		_crossed = true
		_running = false
		var tw := create_tween()
		tw.tween_method(_set_darkness, darkness_run, 1.0, 0.8)
		get_node("/root/GameState").go_to(next_sequence, 1.2)
		return
	if _run_left <= 0.0:
		# The darkness took it: back before the Gate, still open, with the same chance.
		get_node("/root/GameState").flash(Color(0.6, 0.03, 0.02), 1.0)
		body.global_position = (get_node(stand_point) as Node3D).global_position
		_run_left = run_time

func _open_gate() -> void:
	var g := get_node(gate)
	_play(gate_sound, -3.0)
	var model := g.get_node_or_null("Model")
	if model:
		for n in model.get_children():
			var node := n as Node3D
			if node == null: continue
			var nm := String(node.name)
			if nm.begins_with("StarSocket"):
				# The missing rays burn again: the star is whole.
				var mi := node as MeshInstance3D
				var lit := StandardMaterial3D.new()
				lit.albedo_color = Color(1.0, 0.8, 0.5)
				lit.emission_enabled = true
				lit.emission = Color(1.0, 0.72, 0.35)
				lit.emission_energy_multiplier = 5.0
				if mi: mi.material_override = lit
			if nm.begins_with("Star"):
				# The whole star flares, then dissolves into the light behind the leaves.
				var tws := create_tween()
				tws.tween_interval(0.7)
				tws.tween_property(node, "scale", node.scale * 1.25, 0.35).set_ease(Tween.EASE_OUT)
				tws.tween_property(node, "scale", Vector3.ZERO, open_time * 0.6).set_ease(Tween.EASE_IN)
				continue
			var leaf := nm.begins_with("Leaf_") or nm.begins_with("Band_") or nm.begins_with("Rivet_") or nm == "Seam"
			if leaf:
				var side := signf(node.position.x) if absf(node.position.x) > 0.05 else 1.0
				var tw := create_tween()
				tw.tween_interval(0.8)
				tw.tween_property(node, "position:x", node.position.x + side * 4.3, open_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	var col := g.get_node_or_null("LeavesCollision") as CollisionObject3D
	if col: col.process_mode = Node.PROCESS_MODE_DISABLED
	for p in beyond:
		_set_visible(p, true)
		var light := get_node_or_null(p) as Light3D
		if light:
			var e := light.light_energy
			light.light_energy = 0.0
			create_tween().tween_property(light, "light_energy", e, open_time)

# ---------------------------------------------------------------------------------------------
func _build_overlay() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 2
	add_child(layer)
	overlay = ColorRect.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/devouring_darkness.gdshader")
	overlay.material = _mat
	layer.add_child(overlay)

func _set_darkness(v: float) -> void:
	if _mat: _mat.set_shader_parameter("progress", v)
	var music := get_node_or_null("/root/Music")
	if music: music.set_darkness(v)

func _flicker_red() -> void:
	for p in red_lights:
		var light := get_node_or_null(p) as Light3D
		if light == null: continue
		var e := light.light_energy
		var tw := create_tween()
		for k in range(5):
			tw.tween_property(light, "light_energy", e * (0.15 if k % 2 == 0 else 1.0), 0.07)
		tw.tween_property(light, "light_energy", e, 0.1)

func _dim_room_lights(factor: float, seconds: float) -> void:
	for n in get_parent().find_children("*", "Light3D", true, false):
		var light := n as Light3D
		if light.get_path() in _dimmed: continue
		var skip := false
		for p in red_lights + beyond:
			if get_node_or_null(p) == light: skip = true
		if skip: continue
		_dimmed[light.get_path()] = light.light_energy
		create_tween().tween_property(light, "light_energy", light.light_energy * factor, seconds)

## Heavy, irregular footfalls coming closer, until the gate opens.
func _footsteps() -> Node:
	var marker := Node.new()
	add_child(marker)
	_step_loop(marker, -22.0)
	return marker

func _step_loop(marker: Node, volume: float) -> void:
	if marker.has_meta("stop") or not is_inside_tree(): return
	_play(footfall, volume)
	if game: game.cinematic_shake = maxf(game.cinematic_shake, shake_peak * 0.9)
	await _wait(randf_range(1.2, 1.7))
	if not is_inside_tree(): return
	_step_loop(marker, minf(-2.0, volume + 4.0))

func _play(path: String, volume_db: float, loop: bool = false) -> AudioStreamPlayer:
	if path == "" or not ResourceLoader.exists(path): return null
	var p := AudioStreamPlayer.new()
	var stream: AudioStream = load(path)
	if loop and stream is AudioStreamMP3: (stream as AudioStreamMP3).loop = true
	p.stream = stream
	p.volume_db = volume_db
	p.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	add_child(p)
	p.play()
	if not loop: p.finished.connect(p.queue_free)
	return p

func _set_visible(path: NodePath, on: bool) -> void:
	var n := get_node_or_null(path) as Node3D
	if n: n.visible = on

func _wait(seconds: float) -> void:
	if not is_inside_tree(): return
	await get_tree().create_timer(seconds).timeout
