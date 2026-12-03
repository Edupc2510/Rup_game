@tool
class_name SombraRunnerLever2D
extends Node2D
## Lever whose shadow is on the wall. The shadow pulls it (E) when its center is within `reach`
## (meters) of this node, which is the pivot of the handle. Calls set_mechanism_active(true) on
## every target (a shutter SombraRunnerCaster2D rises, a SombraRunnerLight2D turns on).
## Drawn as a silhouette: housing, handle and knob; the handle swings when pulled.

signal activated

@export var targets: Array[NodePath] = []
@export var reach := Vector2(1.1, 1.2):
	set(value):
		reach = value
		queue_redraw()
@export_multiline var activation_message := "Looks like you did something. Keep it up."
## Handle angle at rest, degrees from vertical (positive leans left). Pulled = the mirror angle.
@export_range(-80.0, 80.0, 1.0) var rest_angle := 35.0:
	set(value):
		rest_angle = value
		handle_angle = value
		queue_redraw()

var is_active := false
var handle_angle := 35.0:
	set(value):
		handle_angle = value
		queue_redraw()

func _ready() -> void:
	handle_angle = rest_angle
	if Engine.is_editor_hint(): return
	add_to_group("runner_lever")
	material = SombraWall2D.silhouette_material()

func wall_position() -> Vector2:
	return SombraWall2D.to_m(global_position)

func in_reach(point: Vector2) -> bool:
	var at := wall_position()
	return not is_active and absf(point.x - at.x) < reach.x and absf(point.y - at.y) < reach.y

func activate() -> void:
	if is_active: return
	is_active = true
	for path in targets:
		var node := get_node_or_null(path)
		if node and node.has_method("set_mechanism_active"): node.set_mechanism_active(true)
	create_tween().tween_property(self, "handle_angle", -rest_angle, 0.3).set_trans(Tween.TRANS_BACK)
	activated.emit()

func reset_state() -> void:
	is_active = false
	handle_angle = rest_angle

func _draw() -> void:
	var ppm := SombraWall2D.PPM
	var ink := SombraWall2D.INK
	# Housing below the pivot, with a slot for the handle.
	draw_rect(Rect2(-0.32 * ppm, 0, 0.64 * ppm, 0.42 * ppm), ink)
	draw_rect(Rect2(-0.38 * ppm, 0.36 * ppm, 0.76 * ppm, 0.08 * ppm), ink)
	# Handle: a bar from the pivot, leaning `handle_angle` from vertical, and a round knob.
	var a := deg_to_rad(handle_angle)
	var dir := Vector2(-sin(a), -cos(a))
	var length := 0.85 * ppm
	draw_line(Vector2.ZERO, dir * length, ink, 0.11 * ppm)
	draw_circle(dir * length, 0.13 * ppm, ink)
	draw_circle(Vector2.ZERO, 0.1 * ppm, ink)
	if Engine.is_editor_hint():
		draw_rect(Rect2(-reach * ppm, reach * 2.0 * ppm), Color(0.4, 1.0, 0.5, 0.6), false, 1.5)
