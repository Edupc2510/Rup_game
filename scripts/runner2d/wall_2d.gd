class_name SombraWall2D
extends RefCounted
## Units of the 2D shadow tutorial (scenes/sequences/s1_shadow_tutorial.tscn).
##
## Nodes are placed in the 2D editor in PIXELS, as usual. Gameplay sizes (`size`, `reach`, the
## shadow's speed and jump) are in METERS on the wall, with y pointing UP, exactly like the old
## 3D version: the physics and tuning did not change. 1 m = PPM pixels.
##   meters (x, y up)  ->  pixels (x * PPM, -y * PPM)
## So a node at pixel (800, -160) stands 10 m along the wall and 2 m above the floor line (y = 0).

const PPM := 80.0
const SILHOUETTE_SHADER := "res://shaders/shadow_silhouette_2d.gdshader"
## Ink color for shapes that are always visible (the monster, the rubble at the end).
const INK := Color(0.13, 0.18, 0.2, 1.0)

static var _shared: ShaderMaterial

static func to_m(p: Vector2) -> Vector2:
	return Vector2(p.x / PPM, -p.y / PPM)

static func to_px(m: Vector2) -> Vector2:
	return Vector2(m.x * PPM, -m.y * PPM)

## Rect in meters (y up, position = bottom-left) -> rect in pixels (y down, position = top-left).
static func rect_to_px(r: Rect2) -> Rect2:
	return Rect2(r.position.x * PPM, -r.end.y * PPM, r.size.x * PPM, r.size.y * PPM)

## The one material shared by every silhouette (the runner feeds it the lit areas every frame).
## In the editor it returns null: silhouettes are drawn plain so the level can be laid out.
static func silhouette_material() -> ShaderMaterial:
	if Engine.is_editor_hint(): return null
	if _shared == null: _shared = new_silhouette_material()
	return _shared

static func new_silhouette_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(SILHOUETTE_SHADER)
	return m

## Collision box (meters, y up) of a silhouette drawn over `size_m` meters with its bottom-center
## at the node, following the node's whole transform: its scale (and its parents'), flips and
## rotation (rotated shapes use their bounding box).
static func node_rect(node: Node2D, size_m: Vector2) -> Rect2:
	var w := size_m.x * PPM * 0.5
	var h := size_m.y * PPM
	var xf := node.global_transform
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for corner in [Vector2(-w, -h), Vector2(w, -h), Vector2(w, 0.0), Vector2(-w, 0.0)]:
		var p := to_m(xf * corner)
		lo = lo.min(p)
		hi = hi.max(p)
	return Rect2(lo, hi - lo)
