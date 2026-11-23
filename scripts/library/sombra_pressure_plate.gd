class_name SombraPressurePlate
extends Node3D
## Floor pressure plate. It stays pressed while the body or any pushable object (crate,
## lantern) stands on it, and calls set_mechanism_active(pressed) on every target: a
## SombraLiftColumn lowers, a SombraGate opens, a SombraLantern lights.
## Place it with its origin on the floor; `plate_size` is the pressable square (X/Z).

signal changed(pressed: bool)

## Mechanisms driven by this plate.
@export var targets: Array[NodePath] = []
@export var plate_size := Vector2(1.5, 1.5)
## How far the plate sinks when pressed, in meters (visual only).
@export var press_depth := 0.05

var is_pressed := false
var _plate: Node3D
var _plate_rest := Vector3.ZERO

func _ready() -> void:
	_plate = get_node_or_null("Plate") as Node3D
	if _plate: _plate_rest = _plate.position

func _physics_process(_delta: float) -> void:
	if Engine.is_editor_hint(): return
	var pressed := _something_on_plate()
	if pressed != is_pressed: _set_pressed(pressed)

func reset_state() -> void:
	if is_pressed: _set_pressed(false)

func _something_on_plate() -> bool:
	var half := plate_size * 0.5
	var center := global_position
	for node in get_tree().get_nodes_in_group("plate_presser"):
		var body := node as Node3D
		# The body: its feet (origin) must stand within the plate.
		if absf(body.global_position.x - center.x) < half.x and absf(body.global_position.z - center.z) < half.y and absf(body.global_position.y - center.y) < 0.5:
			return true
	for node in get_tree().get_nodes_in_group("pushable"):
		if not node.has_method("get_collision_aabb"): continue
		var bounds: AABB = node.get_collision_aabb()
		var c := bounds.get_center()
		# A crate or lantern presses it when its footprint covers the plate center region.
		if absf(c.x - center.x) < half.x + bounds.size.x * 0.5 - 0.3 and absf(c.z - center.z) < half.y + bounds.size.z * 0.5 - 0.3 and absf(bounds.position.y - center.y) < 0.4:
			return true
	return false

func _set_pressed(pressed: bool) -> void:
	is_pressed = pressed
	if _plate:
		var tween := create_tween()
		tween.tween_property(_plate, "position", _plate_rest + Vector3.DOWN * (press_depth if pressed else 0.0), 0.12)
	for path in targets:
		var target := get_node_or_null(path)
		if target and target.has_method("set_mechanism_active"): target.set_mechanism_active(pressed)
		elif target == null: push_warning("%s: plate target %s was not found." % [name, path])
	changed.emit(pressed)
