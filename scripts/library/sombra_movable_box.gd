class_name SombraMovableBox
extends StaticBody3D
## Functional crate. The body pushes it by walking into one of its faces; while it sits in a
## lantern's light area its silhouette becomes a solid shadow platform on the lit wall.
## Its size comes from its CollisionShape3D (BoxShape3D), including the node's scale, so a
## crate can be scaled in the editor and both collision and projected platform follow.
## With `pushable` off the same script turns any fixed object (a column, a stack of crates, a
## post) into a shadow caster: it never moves, but its silhouette still lands on the lit wall.

## Whether this crate projects a climbable shadow platform when lit.
@export var casts_wall_shadow := true
## Whether the body can push it. Off for fixed scenery that only casts a shadow.
@export var pushable := true
## Whether the shadow can stand on and bump into its silhouette. Off for thin objects (a pipe
## stand): their shadow is drawn on the wall but the shadow figure passes in front of it.
@export var solid_shadow := true
## The only receiver wall its silhouette may land on (ANY = every lit wall in front of it). Use it
## for an object two lights reach when its shadow belongs on one wall only.
@export_enum("ANY", "LEFT", "BACK", "RIGHT") var cast_on_wall := "ANY"

var _initial_transform: Transform3D

func _ready() -> void:
	_initial_transform = transform
	if pushable: add_to_group("pushable")

func get_collision_aabb() -> AABB:
	return collision_aabb(self)

func reset_state() -> void:
	transform = _initial_transform

## Called by the push system after the body moves the crate.
func notify_moved() -> void:
	pass

## World-space bounds of the first box collision shape under `body`.
static func collision_aabb(body: Node3D) -> AABB:
	for child in body.get_children():
		var shape_node := child as CollisionShape3D
		if shape_node == null or shape_node.disabled: continue
		var box := shape_node.shape as BoxShape3D
		if box == null: continue
		return shape_node.global_transform * AABB(-box.size * 0.5, box.size)
	return AABB(body.global_position, Vector3.ZERO)
