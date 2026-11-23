@tool
class_name SombraStarFragment
extends Node3D
## The mysterious star fragment: roughly a third of a faceted five-pointed star, broken along two
## jagged cracks. It floats, turns slowly and glows with its own light. When the body touches it
## the game calls collect(): it flares, rises and vanishes, then `collected` is emitted.
## Expected children (see scenes/library/Props/star_fragment.tscn): Fragment (Node3D, the part that
## floats) with Crystal (MeshInstance3D), Halo (MeshInstance3D), Glow (OmniLight3D), Sparkles.

signal collected

## Horizontal distance from the body at which the fragment is picked up, in meters.
@export var pickup_radius := 1.15
@export var bob_height := 0.09
@export var spin_speed := 0.32
@export_range(0.0, 10.0, 0.1) var glow_energy := 2.4
## Fragment id stored in GameState ("installation_1", "installation_2"). Empty: the legacy demo
## ending is shown instead (scenes/main.tscn).
@export var fragment_id := ""
## Sequence loaded after the pickup (usually "hub").
@export var next_sequence := "hub"
## Hub spawn id the player returns to.
@export var return_spawn_id := ""

var is_collected := false
var _time := 0.0
var _fragment: Node3D
var _fragment_rest := Vector3.ZERO
var _halo: MeshInstance3D
var _glow: OmniLight3D

func _ready() -> void:
	_fragment = get_node_or_null("Fragment") as Node3D
	if _fragment: _fragment_rest = _fragment.position
	_halo = get_node_or_null("Fragment/Halo") as MeshInstance3D
	_glow = get_node_or_null("Fragment/Glow") as OmniLight3D

func _process(delta: float) -> void:
	if _fragment == null or is_collected: return
	_time += delta
	_fragment.position = _fragment_rest + Vector3.UP * sin(_time * 1.15) * bob_height
	_fragment.rotation.y += spin_speed * delta
	# A slow sway around the other axes so the facets catch the light differently.
	_fragment.rotation.z = sin(_time * 0.7) * 0.12
	var breath := 0.88 + 0.12 * sin(_time * 2.1)
	if _glow: _glow.light_energy = glow_energy * breath
	if _halo: _halo.set_instance_shader_parameter("intensity", breath)

## World point the body has to reach.
func get_pickup_point() -> Vector3:
	return global_position

func collect() -> void:
	if is_collected: return
	is_collected = true
	if _fragment == null:
		collected.emit()
		return
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(_fragment, "position", _fragment.position + Vector3.UP * 0.9, 1.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(_fragment, "rotation:y", _fragment.rotation.y + TAU * 2.0, 1.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if _glow: tween.tween_property(_glow, "light_energy", glow_energy * 5.0, 1.4)
	if _halo: tween.tween_method(func(v: float) -> void: _halo.set_instance_shader_parameter("intensity", v), 1.0, 4.0, 1.4)
	tween.chain().tween_property(_fragment, "scale", Vector3.ONE * 0.01, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	if _glow: tween.parallel().tween_property(_glow, "light_energy", 0.0, 0.6)
	tween.chain().tween_callback(func() -> void:
		_fragment.visible = false
		collected.emit())

func reset_state() -> void:
	is_collected = false
	if _fragment:
		_fragment.visible = true
		_fragment.scale = Vector3.ONE
		_fragment.position = _fragment_rest

## Builds the fragment mesh: a faceted star (raised ridge from the old centre to every tip) cut
## to a third by two jagged cracks. `radius` is the tip radius, `thickness` the half depth at the
## centre. Used by the library scene; kept here so the shape can be regenerated or tweaked.
static func build_mesh(radius: float = 0.74, inner_ratio: float = 0.42, thickness: float = 0.19) -> ArrayMesh:
	var outline: Array[Vector2] = []
	for k in range(10):
		var a := deg_to_rad(90.0 + 36.0 * k)
		outline.append(Vector2(cos(a), sin(a)) * (radius if k % 2 == 0 else radius * inner_ratio))
	# Piece boundary (counter-clockwise, as seen from the front), from the old centre out along
	# crack A, along the star rim, and back in along crack B. Each crack is a zig-zag whose angle
	# never goes backwards, so a fan from the centre stays valid.
	# 120 degrees: two whole points and the stump of a third.
	var start_deg := 9.0
	var end_deg := 129.0
	var crack_a := [[-11.0, 0.2], [-6.0, 0.47], [-7.5, 0.4], [-2.0, 0.7], [-3.0, 0.62], [0.0, 1.0]]
	var crack_b := [[0.0, 1.0], [2.5, 0.66], [1.5, 0.74], [6.0, 0.44], [5.0, 0.52], [12.0, 0.22]]
	# Rim vertices between the cracks, in angular order.
	var rim: Array[Vector2] = []
	for k in range(10):
		var a := fposmod(90.0 + 36.0 * k, 360.0)
		if a > start_deg and a < end_deg: rim.append(outline[k])
	rim.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.angle() < b.angle())
	var boundary: Array[Vector2] = []
	for p in crack_a: boundary.append(_star_point(outline, start_deg + float(p[0]), float(p[1])))
	boundary.append_array(rim)
	for p in crack_b: boundary.append(_star_point(outline, end_deg + float(p[0]), float(p[1])))
	var heights: Array[float] = []
	for p in boundary: heights.append(thickness * (1.0 - _rim_fraction(outline, p)))
	var center := Vector2.ZERO
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := boundary.size()
	for i in range(n - 1):
		var a := boundary[i]
		var b := boundary[i + 1]
		# Front facet and back facet of the faceted star.
		_tri(st, Vector3(center.x, center.y, thickness), Vector3(a.x, a.y, heights[i]), Vector3(b.x, b.y, heights[i + 1]))
		_tri(st, Vector3(center.x, center.y, -thickness), Vector3(b.x, b.y, -heights[i + 1]), Vector3(a.x, a.y, -heights[i]))
	# Broken faces: walls along both cracks, including the edges that meet at the old centre.
	var walls: Array = [[center, thickness, boundary[0], heights[0]]]
	for i in range(n - 1):
		if heights[i] > 0.0005 or heights[i + 1] > 0.0005:
			walls.append([boundary[i], heights[i], boundary[i + 1], heights[i + 1]])
	walls.append([boundary[n - 1], heights[n - 1], center, thickness])
	for w in walls:
		var p: Vector2 = w[0]
		var q: Vector2 = w[2]
		var hp: float = w[1]
		var hq: float = w[3]
		_tri(st, Vector3(p.x, p.y, hp), Vector3(p.x, p.y, -hp), Vector3(q.x, q.y, -hq))
		_tri(st, Vector3(p.x, p.y, hp), Vector3(q.x, q.y, -hq), Vector3(q.x, q.y, hq))
	return st.commit()

static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var normal := (b - a).cross(c - a)
	if normal.length_squared() < 1e-12: return
	normal = normal.normalized()
	for v in [a, b, c]:
		st.set_normal(normal)
		st.add_vertex(v)

## Point at `fraction` of the way from the centre to the star rim, along `deg`.
static func _star_point(outline: Array[Vector2], deg: float, fraction: float) -> Vector2:
	var dir := Vector2(cos(deg_to_rad(deg)), sin(deg_to_rad(deg)))
	return dir * _rim_distance(outline, dir) * fraction

static func _rim_fraction(outline: Array[Vector2], p: Vector2) -> float:
	if p.length() < 0.0001: return 0.0
	return clampf(p.length() / _rim_distance(outline, p.normalized()), 0.0, 1.0)

## Distance from the centre to the star outline along a direction.
static func _rim_distance(outline: Array[Vector2], dir: Vector2) -> float:
	var best := 0.0
	for k in range(outline.size()):
		var hit: Variant = Geometry2D.segment_intersects_segment(Vector2.ZERO, dir * 10.0, outline[k], outline[(k + 1) % outline.size()])
		if hit != null: best = maxf(best, (hit as Vector2).length())
	return best
