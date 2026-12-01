@tool
class_name SombraRunnerChaser2D
extends Node2D
## The monster's silhouette chasing the shadow along the 2D wall (from the left). The node marks
## its feet; its front is at x + `reach` (meters). If it overtakes the shadow, the shadow is torn
## off the wall. Fair pace: `speed` normally, `catch_up_speed` while further than `max_gap` behind.
## It is drawn here as an ink machine on spider legs with one red eye; to use your own drawing,
## add child nodes (Sprite2D, Polygon2D...) and turn `draw_builtin_shape` off.

@export var speed := 3.5
@export var catch_up_speed := 5.5
@export var max_gap := 15.0
@export var reach := 2.6
## Distance behind the shadow where it (re)appears (meters).
@export var start_gap := 13.0
@export var draw_builtin_shape := true:
	set(value):
		draw_builtin_shape = value
		queue_redraw()
@export var eye_color := Color(1.0, 0.18, 0.08)

var running := false
var _bob := 0.0
var _rest_y := 0.0

func _ready() -> void:
	_rest_y = position.y
	if not Engine.is_editor_hint(): visible = false

func start(shadow_x: float) -> void:
	running = true
	visible = true
	global_position.x = (shadow_x - start_gap - reach) * SombraWall2D.PPM

func stop() -> void:
	running = false
	devouring = false
	visible = false

## After the shadow falls through the hole the stain does not vanish: it speeds up and eats the
## rest of the paper (the whole view). `devour_speed` m/s is reached after `devour_ramp` seconds.
@export var devour_speed := 22.0
@export var devour_ramp := 1.2
var devouring := false
var _devour_time := 0.0

func devour_all() -> void:
	devouring = true
	running = false
	visible = true
	_devour_time = 0.0

func _process(delta: float) -> void:
	if Engine.is_editor_hint(): return
	if devouring:
		_devour_time += delta
		var k := clampf(_devour_time / maxf(devour_ramp, 0.01), 0.0, 1.0)
		global_position.x += lerpf(speed, devour_speed, k * k) * delta * SombraWall2D.PPM
	_feed_shader()

## The stain is drawn in paper (world) coordinates so it spreads instead of sliding.
func _feed_shader() -> void:
	var rect := get_node_or_null("Devourer") as CanvasItem
	if rect and rect.material is ShaderMaterial:
		(rect.material as ShaderMaterial).set_shader_parameter("origin_px", (rect as Control).global_position)

func front_x() -> float:
	return global_position.x / SombraWall2D.PPM + reach

func advance(delta: float, shadow_x: float) -> void:
	if not running: return
	var gap := shadow_x - front_x()
	global_position.x += (catch_up_speed if gap > max_gap else speed) * delta * SombraWall2D.PPM
	if not draw_builtin_shape:
		# The devouring darkness does not bob: it just advances.
		return
	_bob += delta
	position.y = _rest_y - sin(_bob * 3.2) * 0.25 * SombraWall2D.PPM
	rotation = -sin(_bob * 1.6) * 0.04
	queue_redraw()

# ---------------------------------------------------------------------------------------------
## A box of `size` meters centered at `center` (meters, y up), turned `deg` counter-clockwise.
func _box(center: Vector2, box_size: Vector2, deg: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	var a := deg_to_rad(deg)
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var local: Vector2 = corner * box_size * 0.5
		points.append(SombraWall2D.to_px(center + local.rotated(a)))
	return points

func _draw() -> void:
	if not draw_builtin_shape: return
	var ink := SombraWall2D.INK
	var step := sin(_bob * 7.0)
	# Body, hood and smokestack.
	draw_colored_polygon(_box(Vector2(-1.4, 5.0), Vector2(2.6, 2.4), 6.0), ink)
	draw_colored_polygon(_box(Vector2(-0.6, 6.6), Vector2(1.8, 1.0), 14.0), ink)
	draw_colored_polygon(_box(Vector2(-2.3, 6.9), Vector2(0.3, 1.8), 0.0), ink)
	draw_colored_polygon(_box(Vector2(-2.3, 7.85), Vector2(0.55, 0.16), 0.0), ink)
	# Four spider legs, stepping.
	var legs := [[-2.6, 18.0], [-1.75, 6.0], [-0.9, -6.0], [-0.05, -18.0]]
	for i in range(legs.size()):
		var leg: Array = legs[i]
		var swing := step * (6.0 if i % 2 == 0 else -6.0)
		draw_colored_polygon(_box(Vector2(leg[0], 2.0), Vector2(0.22, 4.2), leg[1] + swing), ink)
		var foot := SombraWall2D.to_px(Vector2(leg[0] + 2.1 * sin(deg_to_rad(leg[1] + swing)), 0.05))
		draw_circle(foot, 0.16 * SombraWall2D.PPM, ink)
	# Arm reaching forward, with a three-fingered claw.
	draw_colored_polygon(_box(Vector2(0.6, 4.2), Vector2(3.2, 0.24), 24.0), ink)
	var open := 0.5 + 0.5 * sin(_bob * 4.0)
	for claw in [[3.4, 40.0], [3.52, 15.0], [3.64, -10.0]]:
		draw_colored_polygon(_box(Vector2(2.3, claw[0]), Vector2(0.9, 0.08), claw[1] * (0.7 + 0.5 * open)), ink)
	# Hoses hanging from the body.
	for k in range(3):
		var from := SombraWall2D.to_px(Vector2(-2.4 + k * 0.7, 3.9))
		var to := SombraWall2D.to_px(Vector2(-2.2 + k * 0.7 + 0.15 * sin(_bob * 2.0 + k), 3.0))
		draw_line(from, to, ink, 5.0)
	# The eye glows over everything.
	var eye := SombraWall2D.to_px(Vector2(-0.1, 6.5))
	var pulse := 0.75 + 0.25 * sin(_bob * 5.0)
	draw_circle(eye, 0.55 * SombraWall2D.PPM, Color(eye_color, 0.12 * pulse))
	draw_circle(eye, 0.36 * SombraWall2D.PPM, Color(eye_color, 0.25 * pulse))
	draw_circle(eye, 0.22 * SombraWall2D.PPM, eye_color)
	draw_circle(eye, 0.08 * SombraWall2D.PPM, Color(1.0, 0.85, 0.6))
