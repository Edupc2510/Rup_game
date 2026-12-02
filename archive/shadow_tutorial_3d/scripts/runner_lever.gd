@tool
class_name SombraRunnerLever
extends Node3D
## Lever bolted to the factory wall. The shadow pulls it (E) when its center is within `reach`
## of this node's origin. Calls set_mechanism_active(true) on every target (a shutter
## SombraRunnerCaster rises, a SombraRunnerLight turns on). A child named "Handle" swings.

signal activated

@export var targets: Array[NodePath] = []
@export var reach := Vector2(1.1, 1.2)
@export_multiline var activation_message := "Algo pesado se mueve más adelante."

var is_active := false
var _handle: Node3D
var _handle_rest := Vector3.ZERO

func _ready() -> void:
	_handle = get_node_or_null("Handle") as Node3D
	if _handle: _handle_rest = _handle.rotation
	if not Engine.is_editor_hint(): add_to_group("runner_lever")

func in_reach(point: Vector2) -> bool:
	return not is_active and absf(point.x - global_position.x) < reach.x and absf(point.y - global_position.y) < reach.y

func activate() -> void:
	if is_active: return
	is_active = true
	for path in targets:
		var node := get_node_or_null(path)
		if node and node.has_method("set_mechanism_active"): node.set_mechanism_active(true)
	if _handle: create_tween().tween_property(_handle, "rotation:z", -_handle_rest.z, 0.3).set_trans(Tween.TRANS_BACK)
	activated.emit()

func reset_state() -> void:
	is_active = false
	if _handle: _handle.rotation = _handle_rest
