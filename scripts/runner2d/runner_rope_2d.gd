@tool
class_name SombraRunnerRope2D
extends Line2D
## A rope or cable whose shadow hangs between two points of the 2D wall (the rope from the bridge
## lever to the hanging block). `from_node` / `to_node` (optional) carry its ends along when they
## move, plus `from_offset` / `to_offset` in pixels; without a node the end stays at that offset.
## `sag` is how far (pixels) the middle hangs. Drawn as an ink silhouette, only where lit.

@export var from_node: NodePath
@export var from_offset := Vector2.ZERO
@export var to_node: NodePath
@export var to_offset := Vector2.ZERO
@export var sag := 40.0
@export_range(4, 40) var segments := 14

func _ready() -> void:
	if width <= 0.0: width = 5.0
	default_color = SombraWall2D.INK
	if not Engine.is_editor_hint(): material = SombraWall2D.silhouette_material()
	_update_points()

func _process(_delta: float) -> void:
	_update_points()

func _end(path: NodePath, offset: Vector2) -> Vector2:
	var node := get_node_or_null(path) as Node2D if not path.is_empty() else null
	var world := node.global_position + offset if node else offset
	return to_local(world) if node else offset

func _update_points() -> void:
	var a := _end(from_node, from_offset)
	var b := _end(to_node, to_offset)
	var pts := PackedVector2Array()
	for i in range(segments + 1):
		var t := float(i) / segments
		pts.append(a.lerp(b, t) + Vector2(0, sag * 4.0 * t * (1.0 - t)))
	points = pts
