@tool
class_name SombraRunnerMarker2D
extends Node2D
## Event along the 2D shadow tutorial, fired once when the shadow's x passes this node's x:
## CHECKPOINT (respawn here after a fall), CHASE_START (the monster appears from the left),
## MESSAGE (shows `text`), EXIT (a hole: falling inside x ± width/2 ends the sequence instead of
## killing the shadow, and loads `next_sequence`). `width` is in meters.

enum Kind { CHECKPOINT, CHASE_START, MESSAGE, EXIT }

@export var kind: Kind = Kind.CHECKPOINT:
	set(value):
		kind = value
		queue_redraw()
@export_multiline var text := ""
@export var width := 6.0:
	set(value):
		width = value
		queue_redraw()
@export var next_sequence := "body_tutorial"

var fired := false

func _ready() -> void:
	if not Engine.is_editor_hint(): add_to_group("runner_marker")

func wall_position() -> Vector2:
	return SombraWall2D.to_m(global_position)

func reset_state() -> void:
	fired = false

func _draw() -> void:
	if not Engine.is_editor_hint(): return
	var colors := [Color(0.3, 0.9, 0.4), Color(1.0, 0.2, 0.2), Color(0.95, 0.85, 0.3), Color(0.7, 0.4, 1.0)]
	var c: Color = colors[kind]
	draw_line(Vector2(0, 40), Vector2(0, -560), c, 3.0)
	draw_circle(Vector2(0, -560), 10.0, c)
	if kind == Kind.EXIT:
		var w := width * SombraWall2D.PPM
		draw_rect(Rect2(-w * 0.5, 0, w, 120), Color(c, 0.25), true)
