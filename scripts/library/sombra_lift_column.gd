class_name SombraLiftColumn
extends SombraMovableBox
## Fixed column that a mechanism (a pressure plate, a lever) raises or lowers. It casts a solid
## shadow platform like a crate, and everything placed under it (for example a pillar lever on
## top) moves with it, so its shadow on the wall moves too.
## Mechanism protocol: set_mechanism_active(true) moves it by `active_offset`, false returns it.

## Emitted every frame while the column moves, so the shadow projection follows it.
signal moving
signal move_started(active: bool)

## Movement from the rest position to the active position (local to the parent).
@export var active_offset := Vector3(0, -1.6, 0)
@export_range(0.1, 6.0, 0.05) var move_duration := 1.8
## Message shown when it starts moving while the body is controlled ("" = none).
@export_multiline var move_message := "I don't know how that works, but you lowered the stone."

var is_active := false
var _rest_position := Vector3.ZERO
var _tween: Tween

func _init() -> void:
	pushable = false

func _ready() -> void:
	super._ready()
	_rest_position = position

func set_mechanism_active(active: bool) -> void:
	if active == is_active: return
	is_active = active
	if _tween and _tween.is_valid(): _tween.kill()
	var target := _rest_position + (active_offset if active else Vector3.ZERO)
	# Constant speed: a column caught halfway back takes only the remaining time.
	var remaining := position.distance_to(target) / maxf(0.001, active_offset.length())
	_tween = create_tween()
	_tween.tween_property(self, "position", target, move_duration * remaining).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	move_started.emit(active)

func is_moving() -> bool:
	return _tween != null and _tween.is_valid() and _tween.is_running()

func _physics_process(_delta: float) -> void:
	if is_moving(): moving.emit()

func reset_state() -> void:
	if _tween and _tween.is_valid(): _tween.kill()
	is_active = false
	super.reset_state()
	_rest_position = position
