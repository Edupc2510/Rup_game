class_name SombraGate
extends StaticBody3D
## Reusable gate or door: a solid barrier that slides by `open_offset` when a lever activates
## it. Every CollisionShape3D child is disabled while open, so the body can walk through.

signal opened
signal closed

## Movement from the closed position to the open position (local to the parent).
@export var open_offset := Vector3(0, 4.8, 0)
@export_range(0.05, 5.0, 0.05) var open_duration := 0.95
@export var start_open := false
## Number of mechanisms that must be active at once to open it (two levers, a lever and a plate...).
@export_range(1, 8) var required_inputs := 1

var is_open := false
var _inputs := 0
var _closed_position := Vector3.ZERO
var _tween: Tween

func _ready() -> void:
	_closed_position = position
	if start_open: _set_open(true, true)

## Mechanism protocol used by SombraLever.
func set_mechanism_active(active: bool) -> void:
	if required_inputs <= 1:
		_set_open(active)
		return
	_inputs = maxi(0, _inputs + (1 if active else -1))
	_set_open(_inputs >= required_inputs)

func open() -> void:
	_set_open(true)

func close() -> void:
	_set_open(false)

func toggle() -> void:
	_set_open(not is_open)

func reset_state() -> void:
	if _tween and _tween.is_valid(): _tween.kill()
	is_open = false
	_inputs = 0
	position = _closed_position
	_set_collision_enabled(true, true)
	if start_open: _set_open(true, true)

func _set_open(value: bool, instant: bool = false) -> void:
	if value == is_open and not instant: return
	is_open = value
	_set_collision_enabled(not value, instant)
	var target := _closed_position + (open_offset if value else Vector3.ZERO)
	if _tween and _tween.is_valid(): _tween.kill()
	if instant or not is_inside_tree():
		position = target
	else:
		_tween = create_tween()
		_tween.tween_property(self, "position", target, open_duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if value: opened.emit()
	else: closed.emit()

func _set_collision_enabled(enabled: bool, immediate: bool) -> void:
	for child in get_children():
		if child is CollisionShape3D:
			if immediate: (child as CollisionShape3D).disabled = not enabled
			else: (child as CollisionShape3D).set_deferred("disabled", not enabled)
