@tool
class_name SombraRunnerLight2D
extends Node2D
## Lit area on the wall of the 2D shadow tutorial. The node marks the BOTTOM-CENTER of the area
## (put it on the floor line, y = 0, for a normal stretch of floor). The shadow only exists inside
## lit areas. With `has_floor` the bottom edge is solid ground; without it the area hangs over a
## pit (falling through it tears the shadow, unless an EXIT marker is there).
## Orange outline in the editor = area with floor, red = over a pit. Size in meters (1 m = 80 px).

signal state_changed

@export var size := Vector2(10, 7):
	set(value):
		size = value
		queue_redraw()
@export var lit := true:
	set(value):
		if lit == value: return
		lit = value
		queue_redraw()
		if is_inside_tree() and not Engine.is_editor_hint(): state_changed.emit()
@export var has_floor := true:
	set(value):
		has_floor = value
		queue_redraw()
## The light (and the reveal of silhouettes) reaches this far below the floor line (meters), so
## the ground reads as a dark mass and pits read as bright gaps. Gameplay still uses `size`.
@export var visual_bottom := -3.0:
	set(value):
		visual_bottom = value
		queue_redraw()
@export_group("Intermittent light")
@export_range(0.0, 20.0, 0.05) var blink_on_time := 0.0
@export_range(0.0, 20.0, 0.05) var blink_off_time := 0.0
@export_range(0.0, 20.0, 0.05) var blink_offset := 0.0
@export_group("")

var _clock := 0.0
var _initial_lit := true
## 0..1: how much light the area gives right now (flickers before a blinking light goes out).
var strength := 1.0

func _ready() -> void:
	_initial_lit = lit
	if not Engine.is_editor_hint(): add_to_group("runner_light")

## Lit area in meters (y up), bottom-left at position.
func get_rect() -> Rect2:
	var at := SombraWall2D.to_m(global_position)
	return Rect2(at.x - size.x * 0.5, at.y, size.x, size.y)

func wall_position() -> Vector2:
	return SombraWall2D.to_m(global_position)

## Mechanism protocol: a lever lights (true) or darkens (false) the area.
func set_mechanism_active(active: bool) -> void:
	lit = active

func reset_state() -> void:
	_clock = 0.0
	strength = 1.0
	lit = _initial_lit

func _process(delta: float) -> void:
	if Engine.is_editor_hint(): return
	if blink_on_time <= 0.0 or blink_off_time <= 0.0: return
	_clock += delta
	var t := fmod(_clock + blink_offset, blink_on_time + blink_off_time)
	lit = t < blink_on_time
	var warn := lit and blink_on_time - t < 0.5
	strength = (0.45 + 0.55 * float(sin(_clock * 60.0) > 0.0)) if warn else 1.0

func _draw() -> void:
	if not Engine.is_editor_hint(): return
	var ppm := SombraWall2D.PPM
	var color := Color(1.0, 0.65, 0.3) if has_floor else Color(1.0, 0.3, 0.25)
	var area := Rect2(-size.x * 0.5 * ppm, -size.y * ppm, size.x * ppm, size.y * ppm)
	draw_rect(area, Color(1.0, 0.85, 0.5, 0.06), true)
	draw_rect(area, color, false, 2.0)
	var below := Rect2(area.position.x, 0, area.size.x, -visual_bottom * ppm)
	draw_rect(below, Color(color, 0.35), false, 1.0)
	if not has_floor: draw_line(Vector2(area.position.x, 0), Vector2(area.end.x, 0), color, 4.0)
