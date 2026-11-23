extends SceneTree
## Shared helpers for the one-time AUTHORING tools (build_library.gd, build_levels.gd). They write
## ordinary .tscn files that are then edited by hand in the Godot editor; nothing here runs in the
## game. Existing scenes are never overwritten unless you pass  -- --force  (that would discard
## your manual edits). Build a single file with  -- --only=part_of_the_path

const PBR := "res://materials/pbr/"
const LIB := "res://scenes/library/"
var scene_owner: Node
var force := false
var only := ""
var _mat_cache: Dictionary = {}

func _parse_args() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--force": force = true
		elif arg.begins_with("--only="): only = arg.trim_prefix("--only=")

## Builds `path` with `builder` (a Callable returning the scene scene_owner) unless it already exists.
func build(path: String, builder: Callable) -> void:
	if only != "" and not path.contains(only): return
	if FileAccess.file_exists(path) and not force:
		print("  keep  ", path)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var scene_root: Node = builder.call()
	var packed := PackedScene.new()
	var err := packed.pack(scene_root)
	if err != OK:
		push_error("Could not pack %s (%d)" % [path, err])
	else:
		ResourceSaver.save(packed, path)
		print("  built ", path)
	scene_root.free()
	scene_owner = null

func begin(node: Node, node_name: String, script_path: String = "") -> Node:
	if script_path != "": node.set_script(load(script_path))
	node.name = node_name
	scene_owner = node
	return node

func add(parent: Node, node: Node, node_name: String) -> Node:
	node.name = node_name
	parent.add_child(node)
	node.owner = scene_owner
	return node

func with_script(node: Node, script_path: String) -> Node:
	node.set_script(load(script_path))
	return node

# ---------- materials ----------
func pbr(material_name: String) -> Material:
	return load(PBR + material_name + ".tres")

func col(color: Color, rough: float = 0.9, metal: float = 0.0) -> StandardMaterial3D:
	var key := "c%s%s%s" % [color, rough, metal]
	if _mat_cache.has(key): return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	_mat_cache[key] = m
	return m

func glow(color: Color, energy: float = 2.0) -> StandardMaterial3D:
	var key := "g%s%s" % [color, energy]
	if _mat_cache.has(key): return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	_mat_cache[key] = m
	return m

func ink(color: Color = Color(0.015, 0.016, 0.022, 0.94)) -> StandardMaterial3D:
	var key := "i%s" % color
	if _mat_cache.has(key): return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.disable_fog = true
	_mat_cache[key] = m
	return m

# ---------- geometry ----------
func box(parent: Node, node_name: String, size: Vector3, pos: Vector3, material: Material, collide: bool = false, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = size
	mesh.mesh = shape
	mesh.material_override = material
	mesh.position = pos
	mesh.rotation_degrees = rot
	add(parent, mesh, node_name)
	if collide: solid(parent, node_name + "Collision", size, pos, rot)
	return mesh

func solid(parent: Node, node_name: String, size: Vector3, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	body.rotation_degrees = rot
	add(parent, body, node_name)
	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	shape_node.shape = shape
	add(body, shape_node, "Shape")
	return body

func cyl(parent: Node, node_name: String, r_top: float, r_bottom: float, height: float, pos: Vector3, material: Material, rot: Vector3 = Vector3.ZERO, collide: bool = false, sides: int = 20) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var shape := CylinderMesh.new()
	shape.top_radius = r_top
	shape.bottom_radius = r_bottom
	shape.height = height
	shape.radial_segments = sides
	mesh.mesh = shape
	mesh.material_override = material
	mesh.position = pos
	mesh.rotation_degrees = rot
	add(parent, mesh, node_name)
	if collide:
		var body := StaticBody3D.new()
		body.position = pos
		body.rotation_degrees = rot
		add(parent, body, node_name + "Collision")
		var shape_node := CollisionShape3D.new()
		var cshape := CylinderShape3D.new()
		cshape.radius = maxf(r_top, r_bottom)
		cshape.height = height
		shape_node.shape = cshape
		add(body, shape_node, "Shape")
	return mesh

func ball(parent: Node, node_name: String, radius: float, pos: Vector3, material: Material, scale: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var shape := SphereMesh.new()
	shape.radius = radius
	shape.height = radius * 2.0
	mesh.mesh = shape
	mesh.material_override = material
	mesh.position = pos
	mesh.scale = scale
	add(parent, mesh, node_name)
	return mesh

func inst(parent: Node, path: String, node_name: String, pos: Vector3 = Vector3.ZERO, rot_y: float = 0.0, props: Dictionary = {}) -> Node:
	var node := (load(path) as PackedScene).instantiate()
	if node is Node3D:
		(node as Node3D).position = pos
		(node as Node3D).rotation_degrees.y = rot_y
	for key in props: node.set(key, props[key])
	add(parent, node, node_name)
	return node

func omni(parent: Node, node_name: String, pos: Vector3, color: Color, energy: float, light_range: float, shadows: bool = false) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = color
	light.light_energy = energy
	light.omni_range = light_range
	light.shadow_enabled = shadows
	add(parent, light, node_name)
	return light

func spot(parent: Node, node_name: String, pos: Vector3, target: Vector3, color: Color, energy: float, light_range: float, angle: float, shadows: bool = false) -> SpotLight3D:
	var light := SpotLight3D.new()
	var up := Vector3.UP if absf((target - pos).normalized().dot(Vector3.UP)) < 0.98 else Vector3.FORWARD
	light.transform = Transform3D(Basis.looking_at(target - pos, up), pos)
	light.light_color = color
	light.light_energy = energy
	light.spot_range = light_range
	light.spot_angle = angle
	light.shadow_enabled = shadows
	add(parent, light, node_name)
	return light

func marker(parent: Node, node_name: String, pos: Vector3) -> Marker3D:
	var m := Marker3D.new()
	m.position = pos
	add(parent, m, node_name)
	return m

func node3d(parent: Node, node_name: String, pos: Vector3 = Vector3.ZERO, rot: Vector3 = Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	n.rotation_degrees = rot
	add(parent, n, node_name)
	return n

func paths(from: Node, targets: Array) -> Array[NodePath]:
	var result: Array[NodePath] = []
	for target in targets: result.append(from.get_path_to(target))
	return result

## Steam / dust particles rising from the origin.
func particles(parent: Node, node_name: String, pos: Vector3, color: Color, amount: int, speed: float, spread: float, lifetime: float, size: float) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.position = pos
	p.amount = amount
	p.lifetime = lifetime
	var process := ParticleProcessMaterial.new()
	process.direction = Vector3.UP
	process.spread = spread
	process.initial_velocity_min = speed * 0.7
	process.initial_velocity_max = speed
	process.gravity = Vector3(0, 0.3, 0)
	process.scale_min = 0.6
	process.scale_max = 1.4
	process.color = color
	p.process_material = process
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = soft_dot()
	m.albedo_color = Color(1, 1, 1, color.a)
	quad.material = m
	p.draw_pass_1 = quad
	add(parent, p, node_name)
	return p

var _soft_dot: GradientTexture2D
## Round, soft-edged particle sprite (smoke, dust, motes).
func soft_dot() -> GradientTexture2D:
	if _soft_dot: return _soft_dot
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1, 1, 1, 1))
	gradient.set_color(1, Color(1, 1, 1, 0))
	_soft_dot = GradientTexture2D.new()
	_soft_dot.gradient = gradient
	_soft_dot.fill = GradientTexture2D.FILL_RADIAL
	_soft_dot.fill_from = Vector2(0.5, 0.5)
	_soft_dot.fill_to = Vector2(1.0, 0.5)
	_soft_dot.width = 64
	_soft_dot.height = 64
	return _soft_dot

## Soft moving smoke for vent columns and pipe jets (shaders/smoke_volume.gdshader).
func smoke_material(color: Color = Color(0.42, 0.4, 0.37, 0.55)) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/smoke_volume.gdshader")
	m.set_shader_parameter("smoke_color", color)
	return m
