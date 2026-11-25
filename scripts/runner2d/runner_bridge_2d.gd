@tool
class_name SombraRunnerBridge2D
extends SombraRunnerCaster2D
## A bridge: a plank (solid, the shadow stands on it) on two legs (drawn only: the shadow passes in
## front of them and can walk under the plank if `leg_height` > 1.5 m). The node marks the
## BOTTOM-CENTER of the plank; `size` is the plank; the legs go down `leg_height` meters from it.

@export var leg_height := 1.75:
	set(value):
		leg_height = value
		queue_redraw()
## Distance (meters) from each end of the plank to its leg.
@export var leg_inset := 0.8:
	set(value):
		leg_inset = value
		queue_redraw()
@export var leg_width := 0.26:
	set(value):
		leg_width = value
		queue_redraw()

func _init() -> void:
	look = Look.PLANK

func _draw() -> void:
	var ppm := SombraWall2D.PPM
	var ink := SombraWall2D.INK
	var h := leg_height * ppm
	var w := leg_width * ppm
	for side in [-1.0, 1.0]:
		var x: float = side * (size.x * 0.5 - leg_inset) * ppm
		draw_rect(Rect2(x - w * 0.5, 0.0, w, h), ink)
		# A foot and a small brace under the plank.
		draw_rect(Rect2(x - w, h - 6.0, w * 2.0, 6.0), ink)
		draw_line(Vector2(x, 18.0), Vector2(x - side * 20.0, 2.0), ink, 5.0)
	super._draw()
