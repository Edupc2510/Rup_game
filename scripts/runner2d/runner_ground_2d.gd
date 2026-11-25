@tool
class_name SombraRunnerGround2D
extends Polygon2D
## Hand-drawn ground of the 2D shadow tutorial. Draw its shape with the Polygon2D tools (select the
## node, then edit/add points in the viewport). It is an ink silhouette: visible only where light
## falls, like every shadow.
##
## Walkable surface = the TOP edge of the polygon (for every x, the highest edge above it). Slopes,
## bumps and small steps (up to STEP_UP) are walked over; taller rises are walls; overhangs are
## ignored (only the top counts). The shadow can stand on it only where a lit area covers it, so
## keep the top edge inside the light (a dip below the light's bottom is darkness).
## Turn `walkable` off for purely decorative shapes (rocks, rubble, broken pipes in the light).

## Green line in the editor = where the shadow can stand.
@export var walkable := true:
	set(value):
		walkable = value
		queue_redraw()

var _points_m: PackedVector2Array

func _ready() -> void:
	if Engine.is_editor_hint(): return
	add_to_group("runner_ground")
	material = SombraWall2D.silhouette_material()
	_cache()

## Polygon points in wall meters (y up). The ground does not move at runtime; call again if it does.
func _cache() -> void:
	_points_m = PackedVector2Array()
	for p in polygon:
		_points_m.append(SombraWall2D.to_m(global_transform * p))

## Height (meters, y up) of the top edge at x, or -INF where the polygon does not cover x.
func surface_y(x: float) -> float:
	if not walkable: return -INF
	if _points_m.is_empty(): _cache()
	var best := -INF
	var n := _points_m.size()
	for i in range(n):
		var a := _points_m[i]
		var b := _points_m[(i + 1) % n]
		if is_equal_approx(a.x, b.x): continue
		if x < minf(a.x, b.x) or x > maxf(a.x, b.x): continue
		best = maxf(best, lerpf(a.y, b.y, (x - a.x) / (b.x - a.x)))
	return best

func _draw() -> void:
	if not Engine.is_editor_hint() or not walkable or polygon.size() < 3: return
	# Trace the walkable top edge: sample along the polygon's width.
	var xs := polygon.size()
	var left := INF
	var right := -INF
	for p in polygon:
		left = minf(left, p.x)
		right = maxf(right, p.x)
	var line := PackedVector2Array()
	var x := left
	while x <= right:
		var top := INF
		for i in range(xs):
			var a := polygon[i]
			var b := polygon[(i + 1) % xs]
			if is_equal_approx(a.x, b.x) or x < minf(a.x, b.x) or x > maxf(a.x, b.x): continue
			top = minf(top, lerpf(a.y, b.y, (x - a.x) / (b.x - a.x)))
		if top < INF: line.append(Vector2(x, top - 3.0))
		x += 8.0
	if line.size() > 1: draw_polyline(line, Color(0.3, 1.0, 0.4), 3.0)
