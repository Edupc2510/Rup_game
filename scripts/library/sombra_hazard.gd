@tool
class_name SombraHazard
extends Node3D
## Deadly volume: spikes, steam vents, crushers, live cables. While active, a body (and/or a
## shadow figure on a wall) inside the box `size` dies and restarts at the room/checkpoint.
## The box is centered on this node, bottom at y = 0. Visuals are ordinary children; a child named
## "ActiveVisual" is shown only while the hazard is active (steam, sparks, a lowered press).

## Box size in meters (local X, Y, Z). Drawn in the editor as a red outline.
@export var size := Vector3(2, 1, 2):
	set(value):
		size = value
		_refresh_outline()
@export var affects_body := true
@export var affects_shadow := false
## Seconds active and inactive per cycle (both > 0: intermittent, e.g. a steam vent). 0 = always.
@export_range(0.0, 20.0, 0.05) var active_time := 0.0
@export_range(0.0, 20.0, 0.05) var inactive_time := 0.0
@export_range(0.0, 20.0, 0.05) var cycle_offset := 0.0
## Seconds of visible warning before it activates (the "ActiveVisual" stutters).
@export_range(0.0, 2.0, 0.05) var warning_time := 0.5
@export_multiline var death_message := "El vapor quema la tela. Vuelves a intentarlo."
@export var enabled := true

var _clock := 0.0
var _was_active := false
var _active_visual: Node3D
var _outline: MeshInstance3D

func _ready() -> void:
	_active_visual = get_node_or_null("ActiveVisual") as Node3D
	_refresh_outline()
	if not Engine.is_editor_hint(): add_to_group("sombra_hazard")

func is_active() -> bool:
	if not enabled: return false
	if active_time <= 0.0 or inactive_time <= 0.0: return true
	return fmod(_clock + cycle_offset, active_time + inactive_time) < active_time

## Mechanism protocol: a lever or plate can switch the hazard off (true = disabled).
func set_mechanism_active(active: bool) -> void:
	enabled = not active

func contains_point(world_point: Vector3, margin: float = 0.0) -> bool:
	var p := global_transform.affine_inverse() * world_point
	return absf(p.x) < size.x * 0.5 + margin and absf(p.z) < size.z * 0.5 + margin and p.y > -margin and p.y < size.y + margin

func reset_state() -> void:
	_clock = 0.0

func _process(delta: float) -> void:
	if Engine.is_editor_hint(): return
	_clock += delta
	var now_active := is_active()
	if now_active and not _was_active:
		var sound := get_node_or_null("Sound") as AudioStreamPlayer3D
		if sound and sound.stream: sound.play()
	_was_active = now_active
	if _active_visual == null: return
	var show := now_active
	if enabled and not show and active_time > 0.0:
		var t := fmod(_clock + cycle_offset, active_time + inactive_time)
		var until_active := active_time + inactive_time - t
		if until_active < warning_time: show = fmod(_clock * 9.0, 1.0) < 0.35
	_active_visual.visible = show

func _refresh_outline() -> void:
	if not Engine.is_editor_hint() or not is_inside_tree(): return
	if _outline == null:
		_outline = MeshInstance3D.new()
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color = Color(1, 0.2, 0.15)
		_outline.material_override = material
		add_child(_outline, false, Node.INTERNAL_MODE_BACK)
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	var h := size * 0.5
	var corners: Array[Vector3] = []
	for y in [0.0, size.y]:
		corners.append(Vector3(-h.x, y, -h.z)); corners.append(Vector3(h.x, y, -h.z))
		corners.append(Vector3(h.x, y, h.z)); corners.append(Vector3(-h.x, y, h.z))
	for i in range(4):
		for pair in [[i, (i + 1) % 4], [i + 4, (i + 1) % 4 + 4], [i, i + 4]]:
			mesh.surface_add_vertex(corners[pair[0]])
			mesh.surface_add_vertex(corners[pair[1]])
	mesh.surface_end()
	_outline.mesh = mesh
