@tool
class_name SombraRunnerCaster2D
extends Node2D
## The shadow of an object on the wall (crate, girder, shutter, stand). Where a lit area covers
## it, it is drawn as an ink silhouette and, if `solid`, it is a platform the shadow stands on and
## bumps into. The node marks the BOTTOM-CENTER of the silhouette; `size` is in meters.
##
## Look: pick a built-in drawing with `look`, or set `texture` to your own drawing (its alpha is
## the silhouette, stretched over `size`). Collision is always the rectangle `size`.

enum Look { CRATE, GIRDER, SHUTTER, STAND, PLAIN, PLANK, BLOCK }

@export var size := Vector2(1.6, 1.2):
	set(value):
		size = value
		queue_redraw()
@export var look: Look = Look.CRATE:
	set(value):
		look = value
		queue_redraw()
## Optional hand-drawn silhouette (replaces `look`).
@export var texture: Texture2D:
	set(value):
		texture = value
		queue_redraw()
## Off for decoration whose shadow is drawn but never blocks the figure.
@export var solid := true:
	set(value):
		solid = value
		queue_redraw()
## Mechanism protocol (a lever): moves by this offset in meters (y up) when activated.
@export var mechanism_offset := Vector2(0, 5)
@export_range(0.05, 5.0, 0.05) var mechanism_duration := 1.1
## Endless back-and-forth motion in meters (a press, a swinging hook). Zero = static.
@export var swing := Vector2.ZERO
@export_range(0.0, 20.0, 0.1) var swing_period := 0.0
@export_range(0.0, 1.0, 0.01) var swing_phase := 0.0

var _rest := Vector2.ZERO
var _active := false
var _offset := Vector2.ZERO
var _clock := 0.0
var _tween: Tween

func _ready() -> void:
	_rest = position
	if Engine.is_editor_hint(): return
	add_to_group("runner_caster")
	material = SombraWall2D.silhouette_material()

## Silhouette in meters (y up), bottom-left at position.
func get_rect() -> Rect2:
	# Follows the node's scale: a scaled silhouette collides exactly as it is drawn.
	return SombraWall2D.node_rect(self, size)

func wall_position() -> Vector2:
	return SombraWall2D.to_m(global_position)

func set_mechanism_active(active: bool) -> void:
	if active == _active: return
	_active = active
	if _tween and _tween.is_valid(): _tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "_offset", mechanism_offset if active else Vector2.ZERO, mechanism_duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func is_moving() -> bool:
	return swing_period > 0.0 or (_tween != null and _tween.is_running())

func reset_state() -> void:
	if _tween and _tween.is_valid(): _tween.kill()
	_active = false
	_offset = Vector2.ZERO
	_clock = 0.0
	position = _rest

func _process(delta: float) -> void:
	if Engine.is_editor_hint(): return
	_clock += delta
	var wave := Vector2.ZERO
	if swing_period > 0.0: wave = swing * (0.5 - 0.5 * cos(TAU * (_clock / swing_period + swing_phase)))
	position = _rest + SombraWall2D.to_px(_offset + wave)

# ---------------------------------------------------------------------------------------------
func _draw() -> void:
	var ppm := SombraWall2D.PPM
	var w := size.x * ppm
	var h := size.y * ppm
	var ink := SombraWall2D.INK
	var full := Rect2(-w * 0.5, -h, w, h)
	if texture:
		draw_texture_rect(texture, full, false, ink)
	else:
		match look:
			Look.CRATE: _draw_crate(full, ink)
			Look.GIRDER: _draw_girder(full, ink)
			Look.SHUTTER: _draw_shutter(full, ink)
			Look.STAND: _draw_stand(full, ink)
			Look.PLANK: _draw_plank(full, ink)
			Look.BLOCK: _draw_block(full, ink)
			_: draw_rect(full, ink)
	if Engine.is_editor_hint():
		draw_rect(full, Color(0.4, 0.8, 1.0) if solid else Color(0.4, 0.8, 1.0, 0.4), false, 2.0)

## Slatted crate: frame posts and planks, light leaking through thin gaps.
func _draw_crate(r: Rect2, ink: Color) -> void:
	var post := maxf(6.0, r.size.x * 0.13)
	var gap := 3.0
	draw_rect(Rect2(r.position.x, r.position.y, post, r.size.y), ink)
	draw_rect(Rect2(r.end.x - post, r.position.y, post, r.size.y), ink)
	var planks := 3 if r.size.y < 160.0 else 6
	var plank_h := (r.size.y - gap * (planks - 1)) / planks
	for i in range(planks):
		var y := r.position.y + i * (plank_h + gap)
		draw_rect(Rect2(r.position.x + post - 1.0, y, r.size.x - post * 2.0 + 2.0, plank_h), ink)
	# Diagonal brace across the front, over the gaps.
	draw_line(r.position + Vector2(post, r.size.y - 4.0), r.position + Vector2(r.size.x - post, 4.0), ink, 5.0)

## I-beam: two flanges and a zigzag web, light shows through the truss.
func _draw_girder(r: Rect2, ink: Color) -> void:
	var flange := maxf(5.0, r.size.y * 0.3)
	draw_rect(Rect2(r.position.x, r.position.y, r.size.x, flange), ink)
	draw_rect(Rect2(r.position.x, r.end.y - flange, r.size.x, flange), ink)
	var step := 20.0
	var x := r.position.x + 4.0
	var top := r.position.y + flange * 0.5
	var bottom := r.end.y - flange * 0.5
	var up := true
	while x + step <= r.end.x - 2.0:
		draw_line(Vector2(x, bottom if up else top), Vector2(x + step, top if up else bottom), ink, 4.0)
		x += step
		up = not up
	draw_rect(Rect2(r.position.x, r.position.y, 5.0, r.size.y), ink)
	draw_rect(Rect2(r.end.x - 5.0, r.position.y, 5.0, r.size.y), ink)

## Corrugated iron shutter with side rails and a heavy bottom bar.
func _draw_shutter(r: Rect2, ink: Color) -> void:
	var slat := 26.0
	var y := r.position.y
	while y < r.end.y - 14.0:
		draw_rect(Rect2(r.position.x, y, r.size.x, minf(slat - 2.0, r.end.y - 14.0 - y)), ink)
		y += slat
	draw_rect(Rect2(r.position.x, r.end.y - 16.0, r.size.x, 16.0), ink)
	draw_rect(Rect2(r.position.x - 3.0, r.position.y, 6.0, r.size.y), ink)
	draw_rect(Rect2(r.end.x - 3.0, r.position.y, 6.0, r.size.y), ink)

## Thin stand holding a lever: foot, pole and a small top plate.
func _draw_stand(r: Rect2, ink: Color) -> void:
	var pole := maxf(6.0, r.size.x * 0.22)
	draw_rect(Rect2(-pole * 0.5, r.position.y, pole, r.size.y), ink)
	draw_rect(Rect2(r.position.x, r.end.y - 8.0, r.size.x, 8.0), ink)
	draw_rect(Rect2(r.position.x + r.size.x * 0.15, r.position.y, r.size.x * 0.7, 6.0), ink)
	if r.size.y > 80.0:
		draw_line(Vector2(-pole * 0.5, r.end.y - 8.0), Vector2(r.position.x + 4.0, r.end.y - 40.0), ink, 4.0)

## Rough wooden plank (the bridge): uneven edges, a split end and nail heads.
func _draw_plank(r: Rect2, ink: Color) -> void:
	var pts := PackedVector2Array()
	var n := maxi(4, int(r.size.x / 30.0))
	for i in range(n + 1):
		var x := r.position.x + r.size.x * i / n
		pts.append(Vector2(x, r.position.y + 2.5 * sin(i * 1.9)))
	# Split right end: a notch where the wood broke.
	pts.append(Vector2(r.end.x + 6.0, r.position.y + r.size.y * 0.35))
	pts.append(Vector2(r.end.x - 4.0, r.position.y + r.size.y * 0.55))
	pts.append(Vector2(r.end.x + 3.0, r.end.y))
	for i in range(n, -1, -1):
		var x := r.position.x + r.size.x * i / n
		pts.append(Vector2(x, r.end.y + 2.0 * sin(i * 2.7 + 1.0)))
	pts.append(Vector2(r.position.x - 5.0, r.position.y + r.size.y * 0.5))
	draw_colored_polygon(pts, ink)
	for k in range(3):
		draw_circle(Vector2(r.position.x + r.size.x * (0.12 + 0.38 * k), r.position.y - 2.0), 3.0, ink)

## Heavy hanging block with a gear bolted on its top-right corner and a lifting ring on top.
func _draw_block(r: Rect2, ink: Color) -> void:
	draw_rect(r, ink)
	var gear_r := minf(r.size.x, r.size.y) * 0.16
	var c := Vector2(r.end.x - gear_r * 1.2, r.position.y - gear_r * 0.15)
	draw_circle(c, gear_r, ink)
	for k in range(8):
		var a := TAU * k / 8.0
		var d := Vector2(cos(a), sin(a))
		var side := Vector2(-d.y, d.x) * gear_r * 0.22
		draw_colored_polygon(PackedVector2Array([c + d * gear_r * 0.8 - side, c + d * gear_r * 1.35 - side * 0.7, c + d * gear_r * 1.35 + side * 0.7, c + d * gear_r * 0.8 + side]), ink)
	var ring := Vector2(r.position.x + r.size.x * 0.3, r.position.y)
	draw_arc(ring + Vector2(0, -10.0), 9.0, PI * 0.9, TAU + PI * 0.1, 12, ink, 4.0)
