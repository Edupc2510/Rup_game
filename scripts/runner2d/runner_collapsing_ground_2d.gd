@tool
class_name SombraRunnerCollapsingGround2D
extends SombraRunnerGround2D
## A stretch of drawn ground that gives way under the shadow (the last bridge of the shadow
## tutorial). Walkable like any ground until the shadow, standing on it, gets past `break_at` of its
## width; then it trembles for `tremble_time` seconds and falls, turning slowly, and stops being
## ground. Put an EXIT marker over the pit below so the fall ends the level.

## Where it breaks: 0 = left end, 1 = right end, measured on the polygon's width.
@export_range(0.0, 1.0, 0.01) var break_at := 0.45
@export_range(0.0, 2.0, 0.05) var tremble_time := 0.35
## Fall speed growth (px/s²) and how much it turns while falling (degrees per second).
@export var fall_gravity := 2600.0
@export var fall_spin := 14.0

var _state := 0          # 0 holding, 1 trembling, 2 falling
var _timer := 0.0
var _speed := 0.0
var _rest := Vector2.ZERO
var _left := 0.0
var _right := 0.0

func _ready() -> void:
	super._ready()
	if Engine.is_editor_hint(): return
	_rest = position
	_left = INF
	_right = -INF
	for p in _points_m:
		_left = minf(_left, p.x)
		_right = maxf(_right, p.x)

func _process(delta: float) -> void:
	if Engine.is_editor_hint(): return
	match _state:
		0:
			var game := get_tree().get_first_node_in_group("sombra_game")
			if game == null or not game.grounded: return
			var x: float = game.shadow_x
			if x < lerpf(_left, _right, break_at) or x > _right: return
			# Only when the shadow is standing on this bridge, not on something above or below it.
			if absf(surface_y(x) - game.shadow_y) > 0.3: return
			_state = 1
			_timer = tremble_time
		1:
			_timer -= delta
			position = _rest + Vector2(randf_range(-3.0, 3.0), randf_range(-2.0, 2.0))
			if _timer <= 0.0:
				_state = 2
				position = _rest
				walkable = false
		2:
			_speed += fall_gravity * delta
			position.y += _speed * delta
			rotation_degrees += fall_spin * delta
			if position.y - _rest.y > 2400.0:
				visible = false
				set_process(false)
