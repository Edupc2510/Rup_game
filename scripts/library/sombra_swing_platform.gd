class_name SombraSwingPlatform
extends SombraLiftColumn
## A hanging platform that, while its mechanism is active (a pressure plate held down), travels
## back and forth between its rest position and rest + `travel`. When the mechanism stops it goes
## back to its rest position. Like every caster, its silhouette is a solid platform on the lit
## wall, and a shadow standing on it rides along (the projection follows it every frame).

## Far end of the trip, from the rest position (local to the parent).
@export var travel := Vector3(8.0, 0.0, 0.0)
## Seconds for one trip from one end to the other.
@export_range(0.5, 20.0, 0.1) var trip_time := 3.5

## 0..1 along the trip, and the direction it is going.
var _t := 0.0
var _dir := 1.0

func _init() -> void:
	pushable = false
	move_message = ""

func set_mechanism_active(active: bool) -> void:
	if active == is_active: return
	is_active = active
	if _tween and _tween.is_valid(): _tween.kill()
	if active: _dir = 1.0
	move_started.emit(active)

func is_moving() -> bool:
	return is_active or _t > 0.0

func _physics_process(delta: float) -> void:
	if travel.length() < 0.001: return
	var step := delta / maxf(trip_time, 0.1)
	if is_active:
		_t += step * _dir
		if _t >= 1.0:
			_t = 1.0
			_dir = -1.0
		elif _t <= 0.0:
			_t = 0.0
			_dir = 1.0
	elif _t > 0.0:
		_t = maxf(0.0, _t - step)
	else:
		return
	# Eased at the ends, like a load hanging from a rail.
	position = _rest_position + travel * smoothstep(0.0, 1.0, _t)
	moving.emit()

func reset_state() -> void:
	_t = 0.0
	_dir = 1.0
	super.reset_state()
