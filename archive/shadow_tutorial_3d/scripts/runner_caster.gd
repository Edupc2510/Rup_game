@tool
class_name SombraRunnerCaster
extends Node3D
## An object standing between the lamps and the factory wall (crate, pipe, girder, shutter,
## press). Where a lit area covers it, its silhouette on the wall becomes a shadow platform the
## shadow can stand on and bump into. The silhouette is the rectangle `size` (width, height) with
## its bottom-center at this node's x/y; put the 3D model as a child and move the node in Z to
## place it in front of the wall (z > 0). Its model never casts real shadows: the logical
## silhouette is drawn instead, exactly like crates in the rooms.

@export var size := Vector2(1.6, 1.2):
	set(value):
		size = value
		_draw_outline()
## Off for thin decoration whose shadow is drawn but never blocks the figure.
@export var solid := true
## Mechanism protocol (a lever): moves by this offset when activated (a shutter rising).
@export var mechanism_offset := Vector3(0, 5, 0)
@export_range(0.05, 5.0, 0.05) var mechanism_duration := 1.1
## Endless back-and-forth motion (a press, a swinging hook). Zero = static.
@export var swing := Vector3.ZERO
@export_range(0.0, 20.0, 0.1) var swing_period := 0.0
@export_range(0.0, 1.0, 0.01) var swing_phase := 0.0

var _rest := Vector3.ZERO
var _active := false
var _offset := Vector3.ZERO
var _clock := 0.0
var _tween: Tween
var _outline: MeshInstance3D

func _ready() -> void:
	_rest = position
	_draw_outline()
	if Engine.is_editor_hint(): return
	add_to_group("runner_caster")
	for mesh in find_children("*", "GeometryInstance3D", true, false):
		(mesh as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func get_rect() -> Rect2:
	return Rect2(global_position.x - size.x * 0.5, global_position.y, size.x, size.y)

func set_mechanism_active(active: bool) -> void:
	if active == _active: return
	_active = active
	if _tween and _tween.is_valid(): _tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "_offset", mechanism_offset if active else Vector3.ZERO, mechanism_duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func is_moving() -> bool:
	return swing_period > 0.0 or (_tween != null and _tween.is_running())

func reset_state() -> void:
	if _tween and _tween.is_valid(): _tween.kill()
	_active = false
	_offset = Vector3.ZERO
	_clock = 0.0
	position = _rest

func _process(delta: float) -> void:
	if Engine.is_editor_hint(): return
	_clock += delta
	var wave := Vector3.ZERO
	if swing_period > 0.0: wave = swing * (0.5 - 0.5 * cos(TAU * (_clock / swing_period + swing_phase)))
	position = _rest + _offset + wave

func _draw_outline() -> void:
	if not Engine.is_editor_hint() or not is_inside_tree(): return
	if _outline == null:
		_outline = MeshInstance3D.new()
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(0.4, 0.8, 1.0)
		_outline.material_override = m
		add_child(_outline, false, Node.INTERNAL_MODE_BACK)
	# Drawn on the wall plane (z = 0 in world), where the silhouette lands.
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	var h := size.x * 0.5
	var z := -global_position.z + 0.06
	for p in [Vector3(-h, 0, z), Vector3(h, 0, z), Vector3(h, size.y, z), Vector3(-h, size.y, z), Vector3(-h, 0, z)]:
		mesh.surface_add_vertex(p)
	mesh.surface_end()
	_outline.mesh = mesh
