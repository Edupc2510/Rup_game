@tool
class_name SombraRunnerMarker
extends Node3D
## Event along the shadow tutorial, fired once when the shadow's x passes this node's x:
## CHECKPOINT (respawn here after a fall), CHASE_START (the monster appears from the left),
## MESSAGE (shows `text`), EXIT (a hole: falling inside [x - width/2, x + width/2] ends the
## sequence instead of killing the shadow, and loads `next_sequence`).

enum Kind { CHECKPOINT, CHASE_START, MESSAGE, EXIT }

@export var kind: Kind = Kind.CHECKPOINT
@export_multiline var text := ""
@export var width := 6.0
@export var next_sequence := "body_tutorial"

var fired := false

func _ready() -> void:
	if not Engine.is_editor_hint(): add_to_group("runner_marker")

func reset_state() -> void:
	fired = false
