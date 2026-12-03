@tool
class_name SombraLantern
extends StaticBody3D
## Gameplay lantern. While lit it projects a square light area onto one receiver wall of its
## SombraRoom; the shadow can only exist inside lit areas, and movable boxes inside the area
## project climbable shadow platforms. Expected children (provided by the library scenes):
## Ember (MeshInstance3D, the glowing glass), VisibleLightBeam/BeamOuter + BeamCore,
## LanternLight (SpotLight3D) and a CollisionShape3D with a BoxShape3D.
##
## Light contract (Forward+/Mobile): a lantern lights NOTHING around itself. Its only light is
## ReceiverLight, a projector placed square-on to the wall that paints exactly the logical light
## square, with soft edges. A purely visual square beam (SquareBeam) joins the glass to that
## square so the player reads where the light goes; it does not illuminate anything.
## Crates and the body never cast shadows on receiver walls: there, the only crate shadows are
## the 1:1 gameplay platforms drawn by the shadow system.
## In the Compatibility renderer (no projector textures) the original unlit-spot look is kept.

## Emitted whenever lit state, facing or position changes, so the shadow projection rebuilds.
signal state_changed

enum Interaction { NONE, TOGGLE, ROTATE }
const FACINGS: Array[String] = ["BACK", "RIGHT", "LEFT"]
const SombraMath = preload("res://scripts/shadow_projection.gd")
const BEAM_TARGET_HEIGHT := 4.6
## Render layer of crates and lantern glass (and bit for the player body): excluded from the
## shadow-caster mask of every gameplay light.
const PROP_LAYER := 1 << 19
const BODY_LAYER := 1 << 2
## Metal cage and cap of a lantern: they shadow scene lights normally, never gameplay lights.
const CAGE_LAYER := 1 << 18
const GAMEPLAY_SHADOW_MASK := 0xFFFFFFFF & ~PROP_LAYER & ~BODY_LAYER & ~CAGE_LAYER
const RECEIVER_LIGHT_DISTANCE := 7.0
const LIGHT_COLOR := Color(1.0, 0.68, 0.38)
## Height of the glass centre, where the visual beam starts.
const GLASS_HEIGHT := 0.67

static var _projector_texture: Texture2D
static var _beam_material: ShaderMaterial

## Receiver wall the lantern lights.
@export_enum("BACK", "RIGHT", "LEFT") var facing: String = "BACK":
	set(value):
		facing = value
		_emit_changed()
@export var lit := false:
	set(value):
		lit = value
		_apply_visual_state()
		_emit_changed()
## What E does next to the lantern: NONE (only levers can change it), TOGGLE (light/extinguish)
## or ROTATE (light it if dark, then cycle BACK -> RIGHT -> LEFT).
@export var interaction: Interaction = Interaction.TOGGLE
## Whether the body can release its shadow in this light. Off = a relay light: the shadow can only
## arrive here from another light (final iteration 2: Installation 2, room 2).
@export var allow_release := true
## Whether the body can push the lantern by walking into it (moves its light square).
@export var pushable := false
## Side length of the square light area on the wall, in meters.
@export_range(2.0, 20.0, 0.5) var light_size := 6.0:
	set(value):
		light_size = value
		_emit_changed()
@export var ember_lit_material: Material:
	set(value):
		ember_lit_material = value
		_apply_visual_state()
@export var ember_unlit_material: Material:
	set(value):
		ember_unlit_material = value
		_apply_visual_state()
@export_group("Intermittent light")
## Seconds lit and dark in each cycle. Both above 0 make the lantern blink by itself; when it
## goes dark a deployed shadow returns to the body. It flickers `warning_time` before going out.
@export_range(0.0, 20.0, 0.05) var blink_on_time := 0.0
@export_range(0.0, 20.0, 0.05) var blink_off_time := 0.0
## Shifts this lantern's cycle so several lanterns can blink at different moments.
@export_range(0.0, 20.0, 0.05) var blink_offset := 0.0
@export_range(0.0, 2.0, 0.05) var warning_time := 0.6
## What a lever or pressure plate does: LIGHT sets `lit`; STEADY keeps a blinking lantern lit
## while the mechanism is active (the body "fixes" the cycle); BLINK makes it blink only while active.
@export_enum("LIGHT", "STEADY", "BLINK") var mechanism_mode := "LIGHT"
@export_group("Lighting")
## Brightness of the square of light on the receiver wall.
@export_range(0.0, 16.0, 0.1) var wall_light_energy := 9.0
## Opacity of the visual square beam from the glass to the wall (0 hides it).
@export_range(0.0, 1.0, 0.01) var beam_opacity := 0.035
## Final iteration (the `ambience` reference): the warm pool of light around the lantern on the
## floor and on whoever stands next to it. Short range and no shadows (cheap); it follows the
## lantern's glow, its blinking and its warning stutter. 0 = none.
@export_range(0.0, 6.0, 0.05) var pool_energy := 1.5
@export_range(0.5, 8.0, 0.1) var pool_range := 3.4
@export var pool_color := Color(1.0, 0.62, 0.3)

var _initial_transform: Transform3D
var _initial_facing := "BACK"
var _initial_lit := false
var _receiver_light: SpotLight3D
var _square_beam: MeshInstance3D
var _pool_light: OmniLight3D
var _stutter := 1.0
var _blink_clock := 0.0
var _mechanism_active := false
var _forced_dark := 0.0
var _lit_before_force := false
var _glow := 0.0
## Seconds for the light to come up or die out.
const LIGHT_FADE_TIME := 0.35

static func uses_real_lighting() -> bool:
	return RenderingServer.get_current_rendering_method() != "gl_compatibility"

func _ready() -> void:
	_apply_visual_state()
	if Engine.is_editor_hint(): return
	_initial_transform = transform
	_initial_facing = facing
	_initial_lit = lit
	_glow = 1.0 if lit else 0.0
	if pushable: add_to_group("pushable")
	# Beam cone meshes are shared sub-resources of the library scene; give each instance its own
	# copy so two lanterns of the same type can aim at different walls.
	for shell in _beam_shells():
		shell.mesh = shell.mesh.duplicate()
	if uses_real_lighting(): _create_real_lights()
	if pool_energy > 0.0:
		_pool_light = get_node_or_null("WarmPool") as OmniLight3D
		if _pool_light == null:
			_pool_light = OmniLight3D.new()
			_pool_light.name = "WarmPool"
			_pool_light.position = Vector3(0, 0.75, 0)
			add_child(_pool_light)
		_pool_light.light_color = pool_color
		_pool_light.omni_range = pool_range
		_pool_light.omni_attenuation = 1.6
		_pool_light.shadow_enabled = false
		_pool_light.light_specular = 0.6
		_update_pool()

func _update_pool() -> void:
	if _pool_light == null: return
	_pool_light.light_energy = pool_energy * _glow * _stutter
	_pool_light.visible = _glow > 0.005

func get_light() -> SpotLight3D:
	return get_node_or_null("LanternLight") as SpotLight3D

func get_receiver_light() -> SpotLight3D:
	return _receiver_light

func get_square_beam() -> MeshInstance3D:
	return _square_beam

func get_beam() -> Node3D:
	return get_node_or_null("VisibleLightBeam") as Node3D

## Mechanism protocol used by SombraLever / SombraPressurePlate (see `mechanism_mode`).
func set_mechanism_active(active: bool) -> void:
	_mechanism_active = active
	if mechanism_mode == "LIGHT": lit = active
	elif mechanism_mode == "STEADY" and active: lit = true

func toggle() -> void:
	lit = not lit

func rotate_facing() -> void:
	facing = FACINGS[(FACINGS.find(facing) + 1) % FACINGS.size()]

func reset_state() -> void:
	transform = _initial_transform
	facing = _initial_facing
	lit = _initial_lit
	_blink_clock = 0.0
	_mechanism_active = false
	_forced_dark = 0.0

## True while the lantern runs its own on/off cycle.
func is_blinking() -> bool:
	if blink_on_time <= 0.0 or blink_off_time <= 0.0: return false
	if mechanism_mode == "STEADY" and _mechanism_active: return false
	if mechanism_mode == "BLINK" and not _mechanism_active: return false
	return true

## Something (the monster, a power surge) kills the light for `seconds`; it then resumes.
func force_dark(seconds: float) -> void:
	if _forced_dark <= 0.0: _lit_before_force = lit
	_forced_dark = maxf(_forced_dark, seconds)
	lit = false

## Seconds until the lantern next goes dark (INF when it is not blinking).
func time_until_dark() -> float:
	if not is_blinking() or not lit: return INF
	var t := fmod(_blink_clock + blink_offset, blink_on_time + blink_off_time)
	return blink_on_time - t

func _process(delta: float) -> void:
	if Engine.is_editor_hint(): return
	# The light ramps up and down (never pops); shadows on the wall follow this value.
	_glow = move_toward(_glow, 1.0 if lit else 0.0, delta / LIGHT_FADE_TIME)
	if _forced_dark > 0.0:
		_forced_dark -= delta
		if _forced_dark <= 0.0 and not is_blinking(): lit = _lit_before_force
		_flicker(0.0)
		return
	if not is_blinking():
		_flicker(0.0)
		return
	_blink_clock += delta
	var t := fmod(_blink_clock + blink_offset, blink_on_time + blink_off_time)
	var want := t < blink_on_time
	if want != lit: lit = want
	# Readable warning: the light stutters just before it goes out.
	_flicker(1.0 if lit and blink_on_time - t < warning_time else 0.0)

func _flicker(amount: float) -> void:
	if _receiver_light == null: return
	var stutter := 1.0
	if amount > 0.0: stutter = 0.35 + 0.65 * float(sin(_blink_clock * 61.0) > -0.2)
	_stutter = stutter
	_update_pool()
	_receiver_light.light_energy = wall_light_energy * stutter * _glow
	_receiver_light.visible = _glow > 0.005
	if _square_beam: _square_beam.set_instance_shader_parameter("opacity", beam_opacity * _glow)

## Called by the push system after the body moves the lantern.
func notify_moved() -> void:
	_emit_changed()

func get_collision_aabb() -> AABB:
	return SombraMovableBox.collision_aabb(self)

## Height on the wall where the lantern's own spot is aimed.
func beam_target_height() -> float:
	return light_size * 0.5 if uses_real_lighting() else BEAM_TARGET_HEIGHT

## Aims the lantern at its receiver wall: places the square projector over the logical light
## square and rebuilds the visual beam. (Compatibility: aims the dark spot and the mesh beam.)
func aim(room_back_z: float) -> void:
	var light := get_light()
	var beam := get_beam()
	if light == null or beam == null: return
	var receiver_u := SombraMath.wall_u(facing, global_position.x, global_position.z, room_back_z)
	var wall_point: Vector3 = SombraMath.u_to_world(receiver_u, room_back_z).position
	var target := wall_point
	target.y = beam_target_height()
	light.look_at(target, Vector3.UP)
	var beam_start := light.global_position
	var direction := target - beam_start
	var distance := direction.length()
	light.spot_range = distance + 1.0
	light.spot_angle = clampf(rad_to_deg(2.0 * atan(light_size * 0.5 / distance)), 18.0, 58.0)
	beam.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, direction.normalized())), beam_start + direction * 0.5)
	for shell in _beam_shells():
		var cone_mesh := shell.mesh as CylinderMesh
		if cone_mesh == null: continue
		cone_mesh.height = distance
		cone_mesh.top_radius = maxf(0.05, distance * tan(deg_to_rad(light.spot_angle * 0.5)) * float(shell.get_meta("radius_ratio", 1.0)))
	# The physical spot never lights anything: in Compatibility the mesh beam + receiver wash
	# show the square, in Forward+ the receiver projector does.
	light.light_energy = 0.0
	light.light_indirect_energy = 0.0
	if uses_real_lighting():
		_place_receiver_light(wall_point)
		_build_square_beam(wall_point)
	_apply_visual_state()

func _wall_inward() -> Vector3:
	if facing == "LEFT": return Vector3.RIGHT
	if facing == "RIGHT": return Vector3.LEFT
	return Vector3.BACK

## Horizontal axis along the receiver wall, pointing toward increasing u.
func _wall_tangent() -> Vector3:
	if facing == "LEFT": return Vector3.FORWARD
	if facing == "RIGHT": return Vector3.BACK
	return Vector3.RIGHT

func _place_receiver_light(wall_point: Vector3) -> void:
	if _receiver_light == null: return
	var center := Vector3(wall_point.x, light_size * 0.5, wall_point.z)
	_receiver_light.global_position = center + _wall_inward() * RECEIVER_LIGHT_DISTANCE
	_receiver_light.look_at(center, Vector3.UP)
	# The projector square fills 1/sqrt(2) of the cone, so the cone circumscribes the square.
	_receiver_light.spot_angle = rad_to_deg(atan(light_size * 0.5 * sqrt(2.0) / RECEIVER_LIGHT_DISTANCE))
	_receiver_light.spot_range = RECEIVER_LIGHT_DISTANCE + 1.5

## Truncated square pyramid from the glass to the lit square: four open side faces.
func _build_square_beam(wall_point: Vector3) -> void:
	if _square_beam == null: return
	var tangent := _wall_tangent()
	var inward := _wall_inward()
	var half := light_size * 0.5
	var wall_center := Vector3(wall_point.x, half, wall_point.z) + inward * 0.06
	var glass := global_position + Vector3.UP * GLASS_HEIGHT
	var glass_half := 0.13
	var far: Array[Vector3] = [
		wall_center - tangent * half - Vector3.UP * half, wall_center + tangent * half - Vector3.UP * half,
		wall_center + tangent * half + Vector3.UP * half, wall_center - tangent * half + Vector3.UP * half]
	var near: Array[Vector3] = [
		glass - tangent * glass_half - Vector3.UP * glass_half, glass + tangent * glass_half - Vector3.UP * glass_half,
		glass + tangent * glass_half + Vector3.UP * glass_half, glass - tangent * glass_half + Vector3.UP * glass_half]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Sides: 0 bottom, 1 right, 2 top, 3 left. The bottom face would lie almost on the floor and
	# read as light pooling around the lantern, so it is left out.
	for side in [1, 2, 3]:
		var a := near[side]
		var b := near[(side + 1) % 4]
		var c := far[(side + 1) % 4]
		var d := far[side]
		# UV.x runs across the face, UV.y from the glass (0) to the wall (1).
		_beam_vertex(st, a, Vector2(0, 0)); _beam_vertex(st, b, Vector2(1, 0)); _beam_vertex(st, c, Vector2(1, 1))
		_beam_vertex(st, a, Vector2(0, 0)); _beam_vertex(st, c, Vector2(1, 1)); _beam_vertex(st, d, Vector2(0, 1))
	st.generate_normals()
	_square_beam.mesh = st.commit()

func _beam_vertex(st: SurfaceTool, p: Vector3, uv: Vector2) -> void:
	st.set_uv(uv)
	st.add_vertex(p)

func _create_real_lights() -> void:
	var spot := get_light()
	if spot:
		# Kept only as an aiming helper: it emits nothing and casts nothing.
		spot.shadow_enabled = false
		spot.visible = false
	_receiver_light = SpotLight3D.new()
	_receiver_light.name = "ReceiverLight"
	_receiver_light.top_level = true
	_receiver_light.light_color = LIGHT_COLOR
	_receiver_light.light_projector = _square_projector()
	_receiver_light.spot_attenuation = 0.0
	_receiver_light.spot_angle_attenuation = 0.05
	_receiver_light.light_specular = 0.35
	_receiver_light.light_volumetric_fog_energy = 0.0
	# Projectors need shadow mapping; nothing casts into this light so the square stays exact.
	_receiver_light.shadow_enabled = true
	_receiver_light.shadow_caster_mask = 0
	add_child(_receiver_light, false, Node.INTERNAL_MODE_BACK)
	_square_beam = MeshInstance3D.new()
	_square_beam.name = "SquareBeam"
	_square_beam.top_level = true
	_square_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_square_beam.material_override = _beam_shader_material()
	_square_beam.set_instance_shader_parameter("opacity", beam_opacity)
	add_child(_square_beam, false, Node.INTERNAL_MODE_BACK)
	# The glass never casts; the metal body never shadows gameplay lights.
	for mesh in find_children("*", "GeometryInstance3D", true, false):
		var geometry := mesh as GeometryInstance3D
		if geometry.name == "Ember":
			geometry.layers = PROP_LAYER
			geometry.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			geometry.layers = CAGE_LAYER
	_apply_visual_state()

## Soft-edged square with a faint grain, centered in the texture and filling 1/sqrt(2) of it.
## The soft edge is centred on the logical boundary, so the square reads exactly its size.
static func _square_projector() -> Texture2D:
	if _projector_texture: return _projector_texture
	var size := 256
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 77
	noise.frequency = 0.035
	var half := 0.5 / sqrt(2.0)
	for y in range(size):
		for x in range(size):
			var p := Vector2((float(x) + 0.5) / size - 0.5, (float(y) + 0.5) / size - 0.5)
			var d := half - maxf(absf(p.x), absf(p.y))
			var edge := smoothstep(-0.018, 0.018, d)
			var falloff := 1.0 - 0.2 * clampf(p.length() / half, 0.0, 1.0)
			var grain := 0.92 + 0.08 * noise.get_noise_2d(x, y)
			var v := clampf(edge * falloff * grain, 0.0, 1.0)
			image.set_pixel(x, y, Color(v, v, v, 1.0))
	_projector_texture = ImageTexture.create_from_image(image)
	return _projector_texture

static func _beam_shader_material() -> ShaderMaterial:
	if _beam_material: return _beam_material
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
instance uniform float opacity = 0.035;
uniform vec3 beam_color : source_color = vec3(1.0, 0.7, 0.42);

void fragment() {
	// Soft across each face, faint at the glass, strongest just before the wall.
	float across = pow(max(sin(UV.x * PI), 0.0), 0.6);
	float along = smoothstep(0.0, 0.25, UV.y) * mix(0.55, 1.0, UV.y) * (1.0 - smoothstep(0.96, 1.0, UV.y));
	// Faces seen edge-on vanish, so looking down the beam (shadow view) never veils the wall.
	float facing_view = abs(dot(normalize(NORMAL), normalize(VIEW)));
	// Fade out close to the camera, so the beam never tints the screen when it passes the lens.
	float near_camera = smoothstep(1.5, 5.0, length(VERTEX));
	ALBEDO = beam_color * opacity * across * along * facing_view * near_camera;
}
"""
	_beam_material = ShaderMaterial.new()
	_beam_material.shader = shader
	return _beam_material

func _beam_shells() -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	var beam := get_beam()
	if beam == null: return result
	for child in beam.get_children():
		if child is MeshInstance3D: result.append(child as MeshInstance3D)
	return result

func _apply_visual_state() -> void:
	if not is_inside_tree(): return
	var ember := get_node_or_null("Ember") as MeshInstance3D
	if ember:
		var material := ember_lit_material if lit else ember_unlit_material
		if material: ember.material_override = material
	var real := uses_real_lighting() and not Engine.is_editor_hint()
	var beam := get_beam()
	# In the editor the beam is not aimed (that needs the room), so only the ember shows state.
	if beam: beam.visible = lit and not Engine.is_editor_hint() and not real
	var light := get_light()
	if light and real: light.visible = false
	if _receiver_light:
		_receiver_light.visible = lit or _glow > 0.005
		_receiver_light.light_energy = wall_light_energy * _glow
	if _square_beam:
		_square_beam.visible = lit and beam_opacity > 0.0
		_square_beam.set_instance_shader_parameter("opacity", beam_opacity)

func _emit_changed() -> void:
	if is_inside_tree() and not Engine.is_editor_hint():
		state_changed.emit()

## 0..1: how much light the lantern is giving right now (ramps with `lit`).
func get_glow() -> float:
	return _glow
