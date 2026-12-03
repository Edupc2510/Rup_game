@tool
class_name SombraRunnerHazard2D
extends Node2D
## Deadly shape for the shadow on the 2D wall (thorns, a press...). The node marks the
## BOTTOM-CENTER of the box `size` (meters). While active, a shadow whose center enters the box is
## torn apart and reforms at the last checkpoint. Drawn as an ink silhouette (only where lit).
## Intermittent with active_time / inactive_time (both > 0); 0 = always active.

@export var size := Vector2(2, 0.7):
	set(value):
		size = value
		queue_redraw()
@export var affects_shadow := true
@export_range(0.0, 20.0, 0.05) var active_time := 0.0
@export_range(0.0, 20.0, 0.05) var inactive_time := 0.0
@export_range(0.0, 20.0, 0.05) var cycle_offset := 0.0
@export_multiline var death_message := "Isn't it obvious that spikes kill you?||Let that be the last time you fall for this.||J – U – M – P"
@export var enabled := true
## Optional hand-drawn silhouette (alpha = shape), stretched over `size`.
@export var texture: Texture2D:
	set(value):
		texture = value
		queue_redraw()

var _clock := 0.0
var _initial_enabled := true

func _ready() -> void:
	_initial_enabled = enabled
	if Engine.is_editor_hint(): return
	add_to_group("sombra_hazard")
	material = SombraWall2D.silhouette_material()

func get_rect() -> Rect2:
	# Follows the node's scale: a scaled silhouette collides exactly as it is drawn.
	return SombraWall2D.node_rect(self, size)

func wall_position() -> Vector2:
	return SombraWall2D.to_m(global_position)

func is_active() -> bool:
	if not enabled: return false
	if active_time <= 0.0 or inactive_time <= 0.0: return true
	return fmod(_clock + cycle_offset, active_time + inactive_time) < active_time

## `point` in meters (y up).
func contains_point(point: Vector2, margin: float = 0.0) -> bool:
	return get_rect().grow(margin).has_point(point)

func set_mechanism_active(active: bool) -> void:
	enabled = not active

func reset_state() -> void:
	_clock = 0.0
	enabled = _initial_enabled

func _process(delta: float) -> void:
	if Engine.is_editor_hint(): return
	_clock += delta
	if active_time > 0.0 and inactive_time > 0.0: visible = is_active()

func _draw() -> void:
	var ppm := SombraWall2D.PPM
	var w := size.x * ppm
	var h := size.y * ppm
	var ink := SombraWall2D.INK
	if texture:
		draw_texture_rect(texture, Rect2(-w * 0.5, -h, w, h), false, ink)
	else:
		# A row of uneven thorns on a low base.
		draw_rect(Rect2(-w * 0.5, -h * 0.18, w, h * 0.18), ink)
		var count := maxi(3, int(round(w / 26.0)))
		var step := w / count
		for i in range(count):
			var x := -w * 0.5 + i * step
			var tall := h * (0.78 + 0.22 * absf(sin(i * 2.3 + 0.7)))
			var lean := step * 0.12 * sin(i * 1.7)
			draw_colored_polygon(PackedVector2Array([Vector2(x, 0), Vector2(x + step * 0.5 + lean, -tall), Vector2(x + step, 0)]), ink)
	if Engine.is_editor_hint():
		draw_rect(Rect2(-w * 0.5, -h, w, h), Color(1, 0.2, 0.15), false, 2.0)
