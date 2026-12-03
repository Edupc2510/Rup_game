class_name SombraEscapePortal
extends Node3D
## The way out of the Extraction Core (scenes/library/World/escape_portal.tscn). Hidden or dormant
## until `open()` (the boss director calls it when the star overloads the core). Once open, the
## body reaching `radius` of its heart (the "Heart" node) fades to white and loads `next_sequence`.

signal entered

@export var next_sequence := "ending"
@export var radius := 2.8
@export var start_open := false
@export var open_time := 2.2
@export_multiline var enter_message := "You pass through the light."

var is_open := false
var _done := false

func _ready() -> void:
	if start_open: _set_open(1.0)
	else: _set_open(0.0)
	is_open = start_open

func open() -> void:
	if is_open: return
	is_open = true
	visible = true
	create_tween().tween_method(_set_open, 0.0, 1.0, open_time).set_trans(Tween.TRANS_SINE)

func _set_open(v: float) -> void:
	var heart := get_node_or_null("Heart") as MeshInstance3D
	if heart and heart.material_override is ShaderMaterial:
		(heart.material_override as ShaderMaterial).set_shader_parameter("opening", maxf(v, 0.001))
	for n in find_children("*", "Light3D", true, false):
		var l := n as Light3D
		if not l.has_meta("energy"): l.set_meta("energy", l.light_energy)
		l.light_energy = float(l.get_meta("energy")) * v
	for n in find_children("*", "GPUParticles3D", true, false):
		(n as GPUParticles3D).emitting = v > 0.3

func _process(_delta: float) -> void:
	if not is_open or _done: return
	var body := get_tree().get_first_node_in_group("sombra_player") as Node3D
	var heart := get_node_or_null("Heart") as Node3D
	if body == null or heart == null: return
	var flat := Vector2(body.global_position.x - heart.global_position.x, body.global_position.z - heart.global_position.z)
	if flat.length() < radius:
		_done = true
		entered.emit()
		var game := get_tree().get_first_node_in_group("sombra_game")
		if game and game.has_method("_show_message"): game.call("_show_message", enter_message, 4.0)
		var state := get_node_or_null("/root/GameState")
		if state:
			state.flash(Color(1, 0.97, 0.9), 1.6)
			state.go_to(next_sequence, 1.6)
