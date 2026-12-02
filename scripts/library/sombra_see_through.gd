class_name SombraSeeThrough
extends Node3D
## Scenery that turns semi-transparent while it stands between the camera and the body, so a
## rock or a crate close to the camera never hides the player. Put this script on the node that
## groups the object's meshes (a rock, a pillar); every GeometryInstance3D under it fades
## (GeometryInstance3D.transparency, so any material works). Collisions and the object's shadow
## on the wall are untouched.

## Opacity while it covers the body (1 = opaque, 0 = invisible).
@export_range(0.0, 1.0, 0.05) var covered_opacity := 0.35
## Opacity changes per second.
@export var fade_speed := 4.0
## Extra margin (m) around the object's bounds when testing whether it covers the body.
@export var margin := 0.3
## Height (m) above the body's feet that must stay visible (roughly its chest).
@export var body_height := 0.8
## Fade the meshes of the parent node too (put this as a child of a crate or any object).
@export var affect_parent := false

var _amount := 0.0
var _meshes: Array[GeometryInstance3D] = []

func _ready() -> void:
	var root: Node = get_parent() if affect_parent and get_parent() else self
	for node in root.find_children("*", "GeometryInstance3D", true, false):
		_meshes.append(node as GeometryInstance3D)

func _process(delta: float) -> void:
	var covering := _covers_body()
	_amount = move_toward(_amount, 1.0 if covering else 0.0, delta * fade_speed)
	var t := _amount * (1.0 - covered_opacity)
	for mesh in _meshes:
		if is_instance_valid(mesh): mesh.transparency = t

## True while the line from the camera to the body passes through this object.
func is_covering() -> bool:
	return _amount > 0.5

func _covers_body() -> bool:
	var cam := get_viewport().get_camera_3d()
	var game := get_tree().get_first_node_in_group("sombra_game")
	if cam == null or game == null: return false
	var body := game.get("body") as Node3D
	if body == null: return false
	var target := body.global_position + Vector3.UP * body_height
	for mesh in _meshes:
		if not is_instance_valid(mesh) or not mesh.is_visible_in_tree(): continue
		var box := (mesh.global_transform * mesh.get_aabb()).grow(margin)
		if box.intersects_segment(cam.global_position, target): return true
	return false
