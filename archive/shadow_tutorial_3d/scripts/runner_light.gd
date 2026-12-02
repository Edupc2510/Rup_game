@tool
class_name SombraRunnerLight
extends Node3D
## Lit area on the factory wall of the shadow tutorial (the wall is the plane z = 0, the play
## side faces +Z). Place the node ON the wall: its x is the center of the lit area, its y the
## bottom. The shadow can only exist inside lit areas. With `has_floor` the bottom edge is solid
## ground (the factory floor line); without it the area hangs over a pit.
## Children are presentation only: a SpotLight3D (the lamp's real light, aim it at the wall) and
## any lamp model. Blinking uses the same parameters as SombraLantern.

signal state_changed

@export var size := Vector2(10, 7):
	set(value):
		size = value
		_refresh()
@export var lit := true:
	set(value):
		if lit == value: return
		lit = value
		_refresh()
		if is_inside_tree() and not Engine.is_editor_hint(): state_changed.emit()
@export var has_floor := true
## The light (and the reveal of silhouettes) reaches this far below the floor line, so the ground
## reads as a dark silhouette mass and pits read as bright gaps. Gameplay still uses `size`.
@export var visual_bottom := -3.0
## Places the SpotLight3D child (and a child named "LampModel") above and in front of the lit
## area and aims it there, whenever `size` changes. Turn off to place them by hand.
@export var auto_aim := true
@export var lamp_height := 1.6
@export var lamp_distance := 4.5
@export_group("Intermittent light")
@export_range(0.0, 20.0, 0.05) var blink_on_time := 0.0
@export_range(0.0, 20.0, 0.05) var blink_off_time := 0.0
@export_range(0.0, 20.0, 0.05) var blink_offset := 0.0
@export_group("")

var _clock := 0.0
var _initial_lit := true
var _wash: MeshInstance3D
var _outline: MeshInstance3D
static var _wash_material: ShaderMaterial

func _ready() -> void:
	_initial_lit = lit
	_refresh()
	if not Engine.is_editor_hint(): add_to_group("runner_light")

func get_rect() -> Rect2:
	return Rect2(global_position.x - size.x * 0.5, global_position.y, size.x, size.y)

## Mechanism protocol: a lever lights (true) or darkens (false) the area.
func set_mechanism_active(active: bool) -> void:
	lit = active

func reset_state() -> void:
	_clock = 0.0
	lit = _initial_lit

func _process(delta: float) -> void:
	if Engine.is_editor_hint(): return
	if blink_on_time <= 0.0 or blink_off_time <= 0.0: return
	_clock += delta
	var t := fmod(_clock + blink_offset, blink_on_time + blink_off_time)
	lit = t < blink_on_time
	var spot := _spot()
	if spot and lit:
		var warn := blink_on_time - t < 0.5
		spot.light_energy = float(spot.get_meta("energy", spot.light_energy)) * (0.4 + 0.6 * float(sin(_clock * 60.0) > 0.0) if warn else 1.0)

func _spot() -> SpotLight3D:
	for child in get_children():
		if child is SpotLight3D:
			if not child.has_meta("energy"): child.set_meta("energy", (child as SpotLight3D).light_energy)
			return child
	return null

## The light is a RECTANGLE, exactly the lit area (like the lanterns' square projectors in the
## rooms): a projector placed square-on to the wall with a texture of the area's proportions.
## The lamp model hangs above as presentation.
const PROJECTOR_DISTANCE := 22.0
static var _projectors: Dictionary = {}

func _aim() -> void:
	var lamp := Vector3(0, size.y + lamp_height, lamp_distance)
	var model := get_node_or_null("LampModel") as Node3D
	if model: model.position = lamp + Vector3.UP * 0.3
	var w := size.x
	var h := size.y - visual_bottom
	var center := Vector3(0, (size.y + visual_bottom) * 0.5, 0)
	var radius := sqrt(w * w + h * h) * 0.5 * 1.03
	for child in get_children():
		if child is SpotLight3D:
			var spot := child as SpotLight3D
			var pos := center + Vector3(0, 0, PROJECTOR_DISTANCE)
			spot.transform = Transform3D(Basis.looking_at(Vector3.FORWARD, Vector3.UP), pos)
			spot.spot_angle = rad_to_deg(atan(radius / PROJECTOR_DISTANCE))
			spot.spot_range = PROJECTOR_DISTANCE + 2.0
			spot.spot_attenuation = 0.0
			spot.spot_angle_attenuation = 0.05
			spot.light_projector = _rect_projector(w / (2.0 * radius), h / (2.0 * radius))
			# Projectors need shadow mapping; nothing casts into it, so the rectangle stays exact.
			spot.shadow_enabled = true
			spot.shadow_caster_mask = 0

## Soft-edged rectangle filling (fx, fy) of the projector texture, centered.
static func _rect_projector(fx: float, fy: float) -> Texture2D:
	var key := "%.3f_%.3f" % [fx, fy]
	if _projectors.has(key): return _projectors[key]
	var n := 256
	var image := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 31
	noise.frequency = 0.04
	for y in range(n):
		for x in range(n):
			var p := Vector2((x + 0.5) / n - 0.5, (y + 0.5) / n - 0.5)
			var d := minf(fx * 0.5 - absf(p.x), fy * 0.5 - absf(p.y))
			var v := smoothstep(-0.008, 0.008, d) * (0.94 + 0.06 * noise.get_noise_2d(x, y))
			image.set_pixel(x, y, Color(v, v, v, 1.0))
	var tex := ImageTexture.create_from_image(image)
	_projectors[key] = tex
	return tex

func _refresh() -> void:
	if not is_inside_tree(): return
	if auto_aim: _aim()
	for child in get_children():
		if child is Light3D: (child as Light3D).visible = lit
	if Engine.is_editor_hint():
		_draw_outline()
		return
	if _wash == null:
		_wash = MeshInstance3D.new()
		_wash.name = "Wash"
		_wash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_wash.material_override = _material()
		add_child(_wash, false, Node.INTERNAL_MODE_BACK)
	var quad := QuadMesh.new()
	quad.size = Vector2(size.x, size.y - visual_bottom)
	_wash.mesh = quad
	_wash.position = Vector3(0, (size.y + visual_bottom) * 0.5, 0.03)
	_wash.visible = lit

func _draw_outline() -> void:
	if _outline == null:
		_outline = MeshInstance3D.new()
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(1.0, 0.65, 0.3) if has_floor else Color(1.0, 0.35, 0.3)
		_outline.material_override = m
		add_child(_outline, false, Node.INTERNAL_MODE_BACK)
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	var h := size.x * 0.5
	for p in [Vector3(-h, 0, 0.05), Vector3(h, 0, 0.05), Vector3(h, size.y, 0.05), Vector3(-h, size.y, 0.05), Vector3(-h, 0, 0.05)]:
		mesh.surface_add_vertex(p)
	mesh.surface_end()
	_outline.mesh = mesh

static func _material() -> ShaderMaterial:
	if _wash_material: return _wash_material
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
void fragment() {
	vec2 e = min(UV, vec2(1.0) - UV);
	float soft = smoothstep(0.0, 0.08, min(e.x, e.y));
	ALBEDO = vec3(1.0, 0.62, 0.32) * 0.09 * soft;
}
"""
	_wash_material = ShaderMaterial.new()
	_wash_material.shader = shader
	return _wash_material
