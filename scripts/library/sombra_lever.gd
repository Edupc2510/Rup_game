class_name SombraLever
extends Node3D
## Shadow-only lever. The body can never pull it: only the shadow can (E).
## Two mountings:
## - Wall lever (projected = false): mounted on a receiver wall; the shadow pulls it when its
##   center is within reach of this node's origin and inside a lit area.
## - Pillar lever (projected = true): a physical lever standing in the room, on top of a column,
##   a post or any structure. A lantern projects its silhouette onto the lit wall, and the shadow
##   pulls that projected silhouette; the physical lever moves with it.
## On activation it calls set_mechanism_active(state) on every target, so it can open a
## SombraGate, light a SombraLantern, or drive any node that implements that method.

signal activated(active: bool)

## Mechanisms driven by this lever (gates, lanterns, or any node with set_mechanism_active).
@export var targets: Array[NodePath] = []
## One-shot levers stay pulled and always send `true`. Otherwise each pull toggles the state.
@export var one_shot := true
## Reach of the shadow center along the wall and vertically, in meters.
@export var reach_along_wall := 1.2
@export var reach_vertical := 1.0
## Pillar lever: only its projected shadow can be pulled, wherever a lit lantern casts it.
@export var projected := false
## Pillar lever: the shadow must stand on something (not be mid-jump) to pull it.
@export var needs_footing := false
## Pillar lever: the only receiver wall its silhouette may land on (ANY = whichever lit wall it
## faces first). Use it when two lights reach the lever and it belongs on one wall.
@export_enum("ANY", "LEFT", "BACK", "RIGHT") var projected_wall := "ANY"
@export_multiline var activation_message := "El hierro responde a la mano de la pared."

var is_active := false
var _handle: Node3D
var _handle_rest: Vector3
var _tween: Tween

func _ready() -> void:
	_handle = get_node_or_null("LeverHandle") as Node3D
	if _handle: _handle_rest = _handle.rotation

func can_activate() -> bool:
	return not (one_shot and is_active)

func activate() -> bool:
	if not can_activate(): return false
	is_active = true if one_shot else not is_active
	for path in targets:
		var target := get_node_or_null(path)
		if target and target.has_method("set_mechanism_active"):
			target.set_mechanism_active(is_active)
		elif target == null:
			push_warning("%s: lever target %s was not found." % [name, path])
	_animate_handle()
	activated.emit(is_active)
	return true

func reset_state() -> void:
	is_active = false
	if _tween and _tween.is_valid(): _tween.kill()
	if _handle: _handle.rotation = _handle_rest

## Pillar lever: world point where the handle turns (its projection is what the shadow reaches).
func get_pivot_world() -> Vector3:
	var pivot := get_node_or_null("LeverPivot") as Node3D
	return pivot.global_position if pivot else global_position

## Pillar lever: world point at the end of the handle, following its current animation.
func get_handle_tip_world() -> Vector3:
	if _handle == null: return get_pivot_world() + Vector3.UP * 0.6
	return _handle.global_transform * Vector3(0, float(_handle.get_meta("tip_height", 0.6)), 0)

## Pillar lever: world bounds of the housing and handle, used to decide whether light reaches it.
func get_shadow_bounds() -> AABB:
	var result := AABB()
	var first := true
	for mesh in find_children("*", "VisualInstance3D", true, false):
		var bounds := (mesh as VisualInstance3D).global_transform * (mesh as VisualInstance3D).get_aabb()
		result = bounds if first else result.merge(bounds)
		first = false
	return result if not first else AABB(global_position, Vector3.ZERO)

func _animate_handle() -> void:
	if _handle == null: return
	if _tween and _tween.is_valid(): _tween.kill()
	var target := _handle_rest
	if is_active: target.z = -_handle_rest.z
	_tween = create_tween()
	_tween.tween_property(_handle, "rotation", target, 0.25 if not projected else 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
