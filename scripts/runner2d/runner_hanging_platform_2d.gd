@tool
class_name SombraRunnerHangingPlatform2D
extends SombraRunnerCaster2D
## A platform hanging from the ceiling: a plank (solid) held by a chain at each end. The chains are
## drawn only (the shadow passes in front of them). The node marks the BOTTOM-CENTER of the plank;
## the chains rise `chain_length` meters above its top. Use `swing` / `swing_period` to make it
## sway, or `mechanism_offset` to lower/raise it from a lever: the chains move with it.

@export var chain_length := 3.0:
	set(value):
		chain_length = value
		queue_redraw()
## Distance (meters) from each end of the plank to its chain.
@export var chain_inset := 0.25:
	set(value):
		chain_inset = value
		queue_redraw()
## Final iteration 2: the chains climb all the way to the ceiling (the hanging structures drawn at
## the top of the wall), whatever the platform's height: `ceiling_height` meters above the floor.
@export var chain_to_ceiling := true:
	set(value):
		chain_to_ceiling = value
		queue_redraw()
@export var ceiling_height := 20.0:
	set(value):
		ceiling_height = value
		queue_redraw()
## Size (meters) of one chain link.
@export var link_size := 0.16:
	set(value):
		link_size = value
		queue_redraw()

func _init() -> void:
	look = Look.PLANK
	size = Vector2(3.0, 0.4)

func _draw() -> void:
	var ppm := SombraWall2D.PPM
	var ink := SombraWall2D.INK
	var top := -size.y * ppm
	var link := maxf(4.0, link_size * ppm)
	var length_m := chain_length
	if chain_to_ceiling:
		# From the plank's top to the ceiling, in this node's (scaled) space.
		var here_m := -global_position.y / ppm + size.y * global_scale.y
		length_m = maxf(chain_length, (ceiling_height - here_m) / maxf(0.01, global_scale.y))
	var count := maxi(1, int(length_m * ppm / link))
	for side in [-1.0, 1.0]:
		var x: float = side * (size.x * 0.5 - chain_inset) * ppm
		# Alternating links: an open oval seen flat, then one seen edge-on.
		for i in range(count):
			var y := top - (i + 0.5) * link
			if i % 2 == 0:
				draw_arc(Vector2(x, y), link * 0.42, 0.0, TAU, 10, ink, 3.0)
			else:
				draw_line(Vector2(x, y - link * 0.55), Vector2(x, y + link * 0.55), ink, 4.0)
		# Bracket where the chain meets the plank.
		draw_rect(Rect2(x - 7.0, top - 6.0, 14.0, 8.0), ink)
	super._draw()
