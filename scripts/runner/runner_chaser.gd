@tool
class_name SombraRunnerChaser
extends Node3D
## The monster's silhouette chasing the shadow along the factory wall (from the left). Its
## children are its shape (dark meshes flattened against the wall; replace them freely); a child
## "Eye" glows. The front of the silhouette is at this node's x + `reach`. If it overtakes the
## shadow, the shadow is torn off the wall. It keeps a fair pace: `speed` normally, `catch_up_speed`
## while further than `max_gap` behind (so it never gives up), and slower right after a respawn.

@export var speed := 3.5
@export var catch_up_speed := 5.5
@export var max_gap := 15.0
@export var reach := 2.6
## Distance behind the shadow where it (re)appears.
@export var start_gap := 13.0

var running := false
var _bob := 0.0
var _rest_y := 0.0

func _ready() -> void:
	_rest_y = position.y
	if not Engine.is_editor_hint(): visible = false

func start(shadow_x: float) -> void:
	running = true
	visible = true
	global_position.x = shadow_x - start_gap - reach

func stop() -> void:
	running = false
	visible = false

func front_x() -> float:
	return global_position.x + reach

func advance(delta: float, shadow_x: float) -> void:
	if not running: return
	var gap := shadow_x - front_x()
	global_position.x += (catch_up_speed if gap > max_gap else speed) * delta
	_bob += delta
	position.y = _rest_y + sin(_bob * 3.2) * 0.25
	rotation.z = sin(_bob * 1.6) * 0.04
