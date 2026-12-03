class_name SombraGate
extends StaticBody3D
## Reusable gate or door: a solid barrier that opens when a lever activates it. Every
## CollisionShape3D child is disabled while open, so the body can walk through.
## How it opens depends on what it is (final iteration, `motion`):
##   LIFT       — slides by `open_offset` (sliding panels, the old behaviour).
##   SWING      — a hinged door (barred doors, solid doors, railing gates): turns on its hinge (the
##                left edge of its collision box, or `hinge_x`) by `swing_degrees`, away from the
##                player, so it never sweeps through the body; it stays attached to its frame.
##   PORTCULLIS — a grate hauled up by chains: rises by `open_offset` in short ratcheting pulls,
##                all its bars as one piece.

signal opened
signal closed

## Movement from the closed position to the open position (local to the parent).
@export var open_offset := Vector3(0, 4.8, 0)
@export_range(0.05, 5.0, 0.05) var open_duration := 0.95
@export_enum("LIFT", "SWING", "PORTCULLIS") var motion := "LIFT"
## SWING: how far it turns (degrees) and where the hinge is (local x; 0 = left edge of the box).
@export_range(10.0, 180.0, 1.0) var swing_degrees := 100.0
@export var hinge_x := 0.0
## SWING: open away from the player (true) or always toward +swing (false: `swing_degrees` sign).
@export var swing_away_from_player := true
@export var start_open := false
## Number of mechanisms that must be active at once to open it (two levers, a lever and a plate...).
@export_range(1, 8) var required_inputs := 1

var is_open := false
var _inputs := 0
var _closed_position := Vector3.ZERO
var _closed_transform := Transform3D.IDENTITY
var _angle := 0.0
var _tween: Tween

func _ready() -> void:
	_closed_position = position
	_closed_transform = transform
	if motion == "SWING" and is_zero_approx(hinge_x):
		for c in get_children():
			if c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D:
				hinge_x = (c as CollisionShape3D).position.x - ((c as CollisionShape3D).shape as BoxShape3D).size.x * 0.5
				break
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
	if motion == "SWING":
		_angle = 0.0
		transform = _closed_transform
	_set_collision_enabled(true, true)
	if start_open: _set_open(true, true)

func _set_open(value: bool, instant: bool = false) -> void:
	if value == is_open and not instant: return
	is_open = value
	_set_collision_enabled(not value, instant)
	if _tween and _tween.is_valid(): _tween.kill()
	match motion:
		"SWING":
			var target_angle := 0.0
			if value:
				var side := 1.0
				var player := get_tree().get_first_node_in_group("sombra_player") as Node3D if is_inside_tree() else null
				if swing_away_from_player and player:
					# Rotating +angle about Y moves the leaf toward local -Z: go there if the player is on +Z.
					var local := (get_parent() as Node3D).global_transform.affine_inverse() * player.global_position if get_parent() is Node3D else player.global_position
					local = _closed_transform.affine_inverse() * local
					side = 1.0 if local.z > 0.0 else -1.0
				target_angle = deg_to_rad(absf(swing_degrees)) * side * (signf(swing_degrees) if not swing_away_from_player else 1.0)
			if instant or not is_inside_tree():
				_set_angle(target_angle)
			else:
				_tween = create_tween()
				# A heavy door: a short unlatch, then the swing that slows down at the end.
				_tween.tween_method(_set_angle, _angle, _angle + (target_angle - _angle) * 0.06, open_duration * 0.2).set_trans(Tween.TRANS_SINE)
				_tween.tween_method(_set_angle, _angle + (target_angle - _angle) * 0.06, target_angle, open_duration * 1.1).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		"PORTCULLIS":
			var from := position
			var to := _closed_position + (open_offset if value else Vector3.ZERO)
			if instant or not is_inside_tree():
				position = to
			else:
				_tween = create_tween()
				_tween.tween_method(func(t: float) -> void:
					# Ratcheting pulls: six short hauls with a tiny pause between them.
					var steps := 6.0
					var s := floorf(t * steps)
					var f := smoothstep(0.0, 0.7, t * steps - s)
					position = from.lerp(to, minf(1.0, (s + f) / steps)), 0.0, 1.0, open_duration * 1.8)
		_:
			var target := _closed_position + (open_offset if value else Vector3.ZERO)
			if instant or not is_inside_tree():
				position = target
			else:
				_tween = create_tween()
				_tween.tween_property(self, "position", target, open_duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if value: opened.emit()
	else: closed.emit()

## SWING: turns the door `angle` radians about its hinge (a vertical axis at local x = hinge_x).
func _set_angle(angle: float) -> void:
	_angle = angle
	var hinge := Vector3(hinge_x, 0.0, 0.0)
	transform = _closed_transform * Transform3D(Basis.IDENTITY, hinge) * Transform3D(Basis(Vector3.UP, angle), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -hinge)

func _set_collision_enabled(enabled: bool, immediate: bool) -> void:
	for child in get_children():
		if child is CollisionShape3D:
			if immediate: (child as CollisionShape3D).disabled = not enabled
			else: (child as CollisionShape3D).set_deferred("disabled", not enabled)
