@tool
class_name SombraHideSpot
extends StaticBody3D
## Hiding place (locker, cabinet, wardrobe, barrel). The body presses E within
## `interaction_radius` to get in; inside it is invisible to the monster. E again leaves it at
## `exit_offset`. The visual model is any child: replace it freely. An optional child named
## "Door" swings open by `door_open_angle` (degrees, around Y) while the body goes in or out.

signal occupied_changed(occupied: bool)

@export var interaction_radius := 1.6
## Where the body stands when it leaves (local to this node). Keep it in front of the opening.
@export var exit_offset := Vector3(0, 0, 1.1)
@export var door_open_angle := -100.0
@export var prompt_text := "E   Esconderse"

var occupied := false
var _door: Node3D
var _door_rest := Vector3.ZERO

func _ready() -> void:
	_door = get_node_or_null("Door") as Node3D
	if _door: _door_rest = _door.rotation_degrees
	if not Engine.is_editor_hint(): add_to_group("sombra_hide_spot")

func get_exit_position() -> Vector3:
	return global_transform * exit_offset

func is_in_reach(point: Vector3) -> bool:
	var flat := Vector2(point.x - global_position.x, point.z - global_position.z)
	return flat.length() < interaction_radius

func set_occupied(value: bool) -> void:
	if occupied == value: return
	occupied = value
	if _door:
		var tween := create_tween()
		tween.tween_property(_door, "rotation_degrees", _door_rest + Vector3(0, door_open_angle, 0), 0.15)
		tween.tween_property(_door, "rotation_degrees", _door_rest, 0.25)
	occupied_changed.emit(value)

func reset_state() -> void:
	occupied = false
	if _door: _door.rotation_degrees = _door_rest
