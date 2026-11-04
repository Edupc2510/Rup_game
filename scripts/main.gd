extends Node3D

const ShadowMath = preload("res://scripts/shadow_projection.gd")
const LIMIT := 10.0
const SHADOW_WIDTH := 0.8
const SHADOW_HEIGHT := 1.5

var stone: StandardMaterial3D
var dark_stone: StandardMaterial3D
var rust: StandardMaterial3D
var cloth: StandardMaterial3D
var warm_glow: StandardMaterial3D
var body: CharacterBody3D
var shadow_visual: Node3D
var shadow_model: Node3D
var camera: Camera3D
var camera_pivot: Node3D
var prompt: Label
var message: Label
var physical_mode := true
var shadow_deployed := false
var q_started := -1.0
var q_hold_done := false
var cam_angle := 0.0
var cam_target := 0.0
var room_index := 1
var room_back_z := -10.0
var body_spawn := Vector3(0.0, 0.08, 7.0)
var shadow_u := 5.0
var shadow_y := 0.0
var shadow_vu := 0.0
var shadow_vy := 0.0
var shadow_grounded := true
var shadow_zones: Array[Dictionary] = []
var shadow_platforms: Array[Dictionary] = []
var projection_dirty := true
var lamps: Array[Dictionary] = []
var boxes: Array[Dictionary] = []
var lever_open := false
var grate_open := false
var exit_door: StaticBody3D
var room_two_door: StaticBody3D
var exit_mesh: MeshInstance3D
var grate: StaticBody3D
var room2_exit_open := false
var chapter_complete := false
var decor_root: Node3D
var projection_root: Node3D
var lamp_rotation := 0
var started := false
var character_model: Node3D
var idle_phase := 0.0
const AUDIO_RATE := 22050.0

func _ready() -> void:
	_setup_input()
	_make_materials()
	_make_environment()
	_build_world()
	_build_player()
	_build_camera()
	_build_ui()
	_rebuild_projection()
	get_viewport().size_changed.connect(_on_resize)

func _setup_input() -> void:
	var actions := {"move_forward": [KEY_W], "move_back": [KEY_S], "move_left": [KEY_A], "move_right": [KEY_D],
		"jump": [KEY_SPACE], "shadow_switch": [KEY_Q], "interact": [KEY_E], "restart_room": [KEY_R],
		"camera_left": [KEY_LEFT], "camera_right": [KEY_RIGHT]}
	for action in actions:
		if not InputMap.has_action(action): InputMap.add_action(action)
		for keycode in actions[action]:
			var event := InputEventKey.new()
			event.physical_keycode = keycode
			if not InputMap.action_has_event(action, event): InputMap.action_add_event(action, event)

func _make_materials() -> void:
	stone = _mat(Color(0.22, 0.245, 0.26), 0.98)
	dark_stone = _mat(Color(0.105, 0.13, 0.15), 0.96)
	rust = _mat(Color(0.22, 0.105, 0.055), 0.82, 0.45)
	cloth = _mat(Color(0.39, 0.30, 0.23), 1.0)
	warm_glow = _mat(Color(0.95, 0.56, 0.22), 0.45, 0.0, Color(1.0, 0.39, 0.12) * 1.3)

func _mat(color: Color, rough: float, metal: float = 0.0, emission: Color = Color.BLACK) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.albedo_color = color
	result.roughness = rough
	result.metallic = metal
	if emission != Color.BLACK:
		result.emission_enabled = true
		result.emission = emission
	return result

func _make_environment() -> void:
	var env := WorldEnvironment.new()
	var data := Environment.new()
	data.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.018, 0.026, 0.04)
	sky_mat.sky_horizon_color = Color(0.09, 0.105, 0.12)
	sky_mat.ground_bottom_color = Color(0.012, 0.016, 0.021)
	sky_mat.ground_horizon_color = Color(0.07, 0.08, 0.09)
	sky.sky_material = sky_mat
	data.sky = sky
	data.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	data.ambient_light_color = Color(0.23, 0.27, 0.31)
	data.ambient_light_energy = 0.88
	data.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	data.fog_enabled = true
	data.fog_light_color = Color(0.11, 0.14, 0.17)
	data.fog_density = 0.012
	data.fog_sky_affect = 0.55
	env.environment = data
	add_child(env)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-52, 35, 0)
	key.light_color = Color(0.56, 0.64, 0.72)
	key.light_energy = 0.48
	key.shadow_enabled = true
	add_child(key)

func _build_world() -> void:
	decor_root = Node3D.new()
	decor_root.name = "Rooms"
	add_child(decor_root)
	projection_root = Node3D.new()
	projection_root.name = "ProjectedShadowPlatforms"
	add_child(projection_root)
	_add_box(decor_root, "ContinuousWalkableFoundation", Vector3(0, -0.35, -14.0), Vector3(20, 0.7, 48.0), stone, true)
	_build_room_one()
	_build_room_two()

func _build_room_one() -> void:
	var room := Node3D.new()
	room.name = "01_The_Awakening"
	decor_root.add_child(room)
	_add_box(room, "ConnectorLeftRail", Vector3(10.0, 5.0, -12.0), Vector3(0.5, 10.0, 4.0), dark_stone, true)
	_add_box(room, "ConnectorRightRail", Vector3(-10.0, 5.0, -12.0), Vector3(0.5, 10.0, 4.0), dark_stone, true)
	_add_box(room, "LeftReceiver", Vector3(-10.25, 5, 0), Vector3(0.5, 10, 20), dark_stone, true)
	_add_box(room, "BackReceiverLeft", Vector3(-3.2, 5, -10.25), Vector3(13.6, 10, 0.5), dark_stone, true)
	_add_box(room, "BackReceiverRight", Vector3(8.8, 5, -10.25), Vector3(2.4, 10, 0.5), dark_stone, true)
	_add_box(room, "BackLintel", Vector3(5.5, 8.5, -10.25), Vector3(4.0, 3.0, 0.5), dark_stone, true)
	_add_box(room, "RightReceiver", Vector3(10.25, 5, 0), Vector3(0.5, 10, 20), dark_stone, true)
	_add_invisible_boundary(room, "FrontCameraBoundary", Vector3(0, 5, 10.25), Vector3(20, 10, 0.5))
	_add_architecture(room, 0.0, -10.0, true)
	_add_grate(room)
	_add_lamp(room, "FirstLantern", Vector3(1.5, 0.05, 7.0), "BACK", false, true)
	_add_lever_visual(room, Vector3(0, 1.2, -9.35), 1)
	_add_environment_details(room, 1)
	_add_dust(room, Vector3(0, 3.8, 0), Vector3(8.4, 3.6, 8.4))
	# Visual-only damp streaks and floor cracks create authored scale cues without gameplay collision.
	for i in range(9):
		var seam := _add_box(room, "FloorSeam_%02d" % i, Vector3(-8.0 + i * 1.9, 0.006, -4.4 + sin(float(i) * 1.7) * 0.22), Vector3(1.6, 0.012, 0.025), dark_stone, false)
		seam.rotation.y = 0.12 * sin(float(i))

func _build_room_two() -> void:
	var room := Node3D.new()
	room.name = "02_The_Manipulation_of_Light"
	decor_root.add_child(room)
	_add_box(room, "IndustrialFloorPlate", Vector3(0, 0.008, -24), Vector3(20, 0.016, 20), _mat(Color(0.18, 0.19, 0.19), 0.95), false)
	_add_box(room, "Room2LeftReceiver", Vector3(-10.25, 5, -24), Vector3(0.5, 10, 20), dark_stone, true)
	_add_box(room, "Room2BackReceiverLeft", Vector3(-3.2, 5, -34.25), Vector3(13.6, 10, 0.5), dark_stone, true)
	_add_box(room, "Room2BackReceiverRight", Vector3(8.8, 5, -34.25), Vector3(2.4, 10, 0.5), dark_stone, true)
	_add_box(room, "Room2BackLintel", Vector3(5.5, 8.5, -34.25), Vector3(4.0, 3.0, 0.5), dark_stone, true)
	_add_box(room, "Room2RightReceiver", Vector3(10.25, 5, -24), Vector3(0.5, 10, 20), dark_stone, true)
	_add_architecture(room, -24.0, -34.0, false)
	_add_lamp(room, "MoveableLantern", Vector3(-7.5, 0.05, -19.5), "LEFT", true, true)
	_add_movable_box(room, Vector3(-2.0, 0.9, -24.5), Vector3(1.8, 1.8, 1.8))
	_add_movable_box(room, Vector3(1.0, 2.0, -31.0), Vector3(1.6, 4.0, 1.6))
	_add_lever_visual(room, Vector3(-7.5, 1.2, -33.35), 2)
	_add_door(room, Vector3(5.5, 2.0, -33.8), 2)
	_add_environment_details(room, 2)
	_add_dust(room, Vector3(0, 4.0, -24), Vector3(8.2, 3.8, 8.2))
	for i in range(7):
		var pipe := _add_box(room, "Pipe_%02d" % i, Vector3(-7.9 + i * 2.6, 7.2 + 0.15 * sin(float(i)), -24), Vector3(0.18, 0.18, 20), rust, false)
		pipe.rotation.z = 0.05 * sin(float(i) * 2.0)

func _add_architecture(parent: Node3D, center_z: float, back_z: float, stone_room: bool) -> void:
	var trim := rust if not stone_room else _mat(Color(0.16, 0.18, 0.19), 0.9, 0.12)
	for side in [-1.0, 1.0]:
		for j in range(5):
			_add_box(parent, "Pilaster_%s_%d" % [str(side), j], Vector3(side * 9.55, 4.8, center_z - 8.4 + j * 4.2), Vector3(0.55, 9.6, 0.65), trim, false)
		_add_box(parent, "Cornice_%s" % str(side), Vector3(side * 9.35, 8.9, center_z), Vector3(1.2, 0.38, 20), rust, false)
	for j in range(6):
		_add_box(parent, "BackPilaster_%d" % j, Vector3(-8.2 + j * 3.3, 4.8, back_z + 0.15), Vector3(0.48, 9.6, 0.7), trim, false)
	_add_box(parent, "BackCornice", Vector3(0, 8.9, back_z + 0.45), Vector3(20, 0.38, 1.2), rust, false)

func _add_environment_details(parent: Node3D, index: int) -> void:
	# Recessed wall niches, drain channels, and small corroded brackets establish material scale.
	for side in [-1.0, 1.0]:
		for j in range(3):
			var z := -6.0 - float(j) * 5.8 if index == 1 else -18.0 - float(j) * 7.0
			var inset := _add_box(parent, "Niche_%d_%d" % [index, j], Vector3(side * 9.94, 4.2, z), Vector3(0.08, 2.1, 1.5), _mat(Color(0.07, 0.085, 0.095), 1.0), false)
			inset.position.x = side * 9.94
			_add_box(parent, "Bracket_%d_%d" % [index, j], Vector3(side * 9.65, 2.1, z), Vector3(0.55, 0.13, 0.45), rust, false)

func _add_dust(parent: Node3D, pos: Vector3, volume: Vector3) -> void:
	var particles := GPUParticles3D.new()
	particles.name = "SlowDustInLanternLight"
	particles.position = pos
	particles.amount = 40
	particles.lifetime = 10.0
	particles.preprocess = 4.0
	particles.visibility_aabb = AABB(Vector3(-12, -1, -12), Vector3(24, 12, 24))
	var particle_material := ParticleProcessMaterial.new()
	particle_material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	particle_material.emission_box_extents = volume
	particle_material.direction = Vector3(0.0, 0.3, 0.0)
	particle_material.spread = 55.0
	particle_material.initial_velocity_min = 0.025
	particle_material.initial_velocity_max = 0.11
	particle_material.gravity = Vector3(0, 0.035, 0)
	particle_material.scale_min = 0.4
	particle_material.scale_max = 0.9
	particle_material.color = Color(0.58, 0.53, 0.43, 0.3)
	particles.process_material = particle_material
	var mote := SphereMesh.new()
	mote.radius = 0.026
	mote.height = 0.052
	var mote_material := _mat(Color(0.74, 0.62, 0.41, 0.35), 1.0, 0.0, Color(0.25, 0.17, 0.075))
	mote_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mote_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mote.material = mote_material
	particles.draw_pass_1 = mote
	parent.add_child(particles)

func _add_grate(parent: Node3D) -> void:
	grate = StaticBody3D.new()
	grate.name = "ImpassableIronGrate"
	grate.position = Vector3(0, 1.65, 0)
	parent.add_child(grate)
	var shape := CollisionShape3D.new()
	shape.name = "GrateCollision"
	var box := BoxShape3D.new()
	box.size = Vector3(20.0, 3.3, 0.38)
	shape.shape = box
	grate.add_child(shape)
	_add_box(grate, "IronFrameTop", Vector3(0, 1.55, 0), Vector3(20, 0.22, 0.48), rust, false)
	_add_box(grate, "IronFrameBottom", Vector3(0, -1.53, 0), Vector3(20, 0.24, 0.48), rust, false)
	for x in range(-10, 11):
		_add_box(grate, "VerticalBar_%d" % x, Vector3(float(x), 0, 0), Vector3(0.085, 3.1, 0.22), rust, false)
	for y in [-0.8, 0.1, 1.0]:
		_add_box(grate, "HorizontalBar_%s" % str(y), Vector3(0, y, 0), Vector3(19.8, 0.075, 0.22), rust, false)
	var sign := _add_box(parent, "GrateThreshold", Vector3(0, 0.035, 0), Vector3(20, 0.07, 0.65), rust, false)

func _add_lamp(parent: Node3D, lamp_name: String, pos: Vector3, facing: String, on: bool, movable: bool) -> void:
	var root := StaticBody3D.new()
	root.name = lamp_name
	root.position = pos
	root.set_meta("lamp", true)
	root.set_meta("movable", movable)
	root.set_meta("facing", facing)
	root.set_meta("lit", on)
	parent.add_child(root)
	_add_cylinder(root, "FootRing", Vector3(0, 0.09, 0), 0.43, 0.36, 0.18, rust)
	_add_cylinder(root, "ForgedBase", Vector3(0, 0.32, 0), 0.31, 0.39, 0.48, rust)
	_add_cylinder(root, "LanternCap", Vector3(0, 1.4, 0), 0.3, 0.38, 0.16, rust)
	var pane := _add_box(root, "Ember", Vector3(0, 1.02, -0.03), Vector3(0.3, 0.62, 0.3), warm_glow if on else dark_stone, false)
	for angle in range(4):
		var bar := _add_box(root, "CageBar_%d" % angle, Vector3(0, 1.02, 0), Vector3(0.055, 0.72, 0.055), rust, false)
		bar.position.x = cos(float(angle) * PI * 0.5) * 0.19
		bar.position.z = sin(float(angle) * PI * 0.5) * 0.19
	root.set_meta("glow", pane)
	var light := OmniLight3D.new()
	light.name = "LanternLight"
	light.position = Vector3(0, 1.05, 0)
	light.light_color = Color(1.0, 0.59, 0.31)
	light.light_energy = 1.65 if on else 0.0
	light.omni_range = 9.0
	light.shadow_enabled = true
	root.add_child(light)
	root.set_meta("light", light)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.75, 1.25, 0.75)
	collision.shape = shape
	collision.position.y = 0.62
	root.add_child(collision)
	lamps.append({"node": root, "wall": facing, "lit": on, "movable": movable, "light": light, "glow": pane, "movable_state": false})
	projection_dirty = true

func _add_movable_box(parent: Node3D, pos: Vector3, size: Vector3) -> void:
	var prop := StaticBody3D.new()
	prop.name = "PushableCrate"
	prop.position = pos
	prop.add_to_group("pushable")
	prop.set_meta("box_size", size)
	parent.add_child(prop)
	var mesh := _add_box(prop, "CrateVisual", Vector3.ZERO, size, _mat(Color(0.28, 0.22, 0.16), 0.92), false)
	mesh.rotation.y = 0.04
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	prop.add_child(shape)
	boxes.append({"node": prop, "size": size, "initial": pos})
	projection_dirty = true

func _add_lever_visual(parent: Node3D, pos: Vector3, room_num: int) -> void:
	var assembly := Node3D.new()
	assembly.name = "ShadowLever_%d" % room_num
	assembly.position = pos
	parent.add_child(assembly)
	_add_box(assembly, "LeverWallPlate", Vector3(0, 0, 0), Vector3(0.75, 0.85, 0.16), rust, false)
	_add_box(assembly, "LeverPivot", Vector3(0, 0.06, 0.13), Vector3(0.22, 0.22, 0.22), dark_stone, false)
	var handle := _add_box(assembly, "LeverHandle", Vector3(0, 0.42, 0.17), Vector3(0.12, 0.72, 0.13), warm_glow, false)
	handle.rotation.z = -0.32
	assembly.set_meta("lever", true)
	assembly.set_meta("room_num", room_num)

func _add_door(parent: Node3D, pos: Vector3, room_num: int) -> void:
	var root := StaticBody3D.new()
	root.name = "SealedDoor_%d" % room_num
	root.position = pos
	if room_num == 2: root.add_to_group("room2_door")
	parent.add_child(root)
	var mesh := _add_box(root, "DoorLeaf", Vector3(0, 0, 0), Vector3(3.6, 4.0, 0.5), rust, false)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3.6, 4.0, 0.5)
	shape.shape = box
	root.add_child(shape)
	root.set_meta("door", true)
	root.set_meta("room_num", room_num)
	root.set_meta("mesh", mesh)
	if room_num == 1:
		exit_door = root
		exit_mesh = mesh
	else:
		room_two_door = root

func _add_box(parent: Node3D, object_name: String, pos: Vector3, size: Vector3, material: Material, solid: bool) -> MeshInstance3D:
	var root: Node3D = parent
	var mesh := MeshInstance3D.new()
	mesh.name = object_name
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.material_override = material
	mesh.position = pos
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(mesh)
	if solid:
		var body_node := StaticBody3D.new()
		body_node.name = object_name + "Collision"
		body_node.position = pos
		root.add_child(body_node)
		var collider := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		collider.shape = shape
		body_node.add_child(collider)
	return mesh

func _add_cylinder(parent: Node3D, object_name: String, pos: Vector3, top_radius: float, bottom_radius: float, height: float, material: Material) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.name = object_name
	var shape := CylinderMesh.new()
	shape.top_radius = top_radius
	shape.bottom_radius = bottom_radius
	shape.height = height
	shape.radial_segments = 12
	mesh.mesh = shape
	mesh.material_override = material
	mesh.position = pos
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mesh)
	return mesh

func _add_invisible_boundary(parent: Node3D, object_name: String, pos: Vector3, size: Vector3) -> void:
	var boundary := StaticBody3D.new()
	boundary.name = object_name
	boundary.position = pos
	boundary.collision_layer = 2
	parent.add_child(boundary)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	boundary.add_child(collision)

func _build_player() -> void:
	body = CharacterBody3D.new()
	body.name = "PhysicalPlush"
	body.position = body_spawn
	body.floor_snap_length = 0.25
	body.safe_margin = 0.03
	body.collision_mask = 3
	add_child(body)
	var collider := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.38
	capsule.height = 1.45
	collider.shape = capsule
	collider.position.y = 0.73
	body.add_child(collider)
	var model_scene: PackedScene = load("res://assets/main_character.glb")
	if model_scene:
		var model := model_scene.instantiate()
		model.name = "ImportedPlush"
		model.scale = Vector3.ONE
		model.position.y = 0.05
		body.add_child(model)
		character_model = model
		model.set_meta("model_bounds_checked", true)
	else:
		var fallback := _add_box(body, "TemporaryAssetDiagnostic", Vector3(0, 0.7, 0), Vector3(0.55, 1.35, 0.42), cloth, false)
		fallback.name = "AssetLoadDiagnostic"
	shadow_visual = Node3D.new()
	shadow_visual.name = "ControllableShadow"
	add_child(shadow_visual)
	shadow_model = model_scene.instantiate() if model_scene else _add_box(shadow_visual, "ShadowDiagnostic", Vector3(0, 0.75, 0), Vector3(0.55, 1.4, 0.42), _mat(Color(0.018, 0.021, 0.027), 1.0), false)
	if shadow_model.get_parent() == null: shadow_visual.add_child(shadow_model)
	shadow_model.scale = Vector3(0.85, 0.85, 0.85)
	shadow_model.position.y = 0.02
	var shadow_material := _mat(Color(0.008, 0.011, 0.016), 1.0)
	shadow_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow_material.albedo_color = Color(0.008, 0.011, 0.016, 0.93)
	shadow_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shadow_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_apply_material_override(shadow_model, shadow_material)
	shadow_visual.visible = false

func _apply_material_override(root: Node, override_material: Material) -> void:
	if root is MeshInstance3D:
		(root as MeshInstance3D).material_override = override_material
	for child in root.get_children():
		_apply_material_override(child, override_material)

func _build_camera() -> void:
	camera_pivot = Node3D.new()
	camera_pivot.name = "CinematicRig"
	add_child(camera_pivot)
	camera = Camera3D.new()
	camera.fov = 48
	camera.near = 0.08
	camera.far = 100
	camera_pivot.add_child(camera)
	camera_pivot.global_position = body_spawn + Vector3(0, 0.85, 0)
	camera.global_position = body_spawn + Vector3(0, 8.35, 13.8)
	camera.look_at(body_spawn + Vector3(0, 0.85, 0), Vector3.UP)
	camera.make_current()

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(root)
	prompt = Label.new()
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	prompt.anchor_left = 0.2
	prompt.anchor_right = 0.8
	prompt.anchor_top = 0.83
	prompt.anchor_bottom = 0.94
	prompt.add_theme_font_size_override("font_size", 18)
	prompt.add_theme_color_override("font_color", Color(0.83, 0.77, 0.64))
	prompt.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 1))
	prompt.add_theme_constant_override("shadow_offset_x", 2)
	prompt.add_theme_constant_override("shadow_offset_y", 2)
	root.add_child(prompt)
	message = Label.new()
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.anchor_left = 0.2
	message.anchor_right = 0.8
	message.anchor_top = 0.72
	message.anchor_bottom = 0.8
	message.add_theme_font_size_override("font_size", 20)
	message.add_theme_color_override("font_color", Color(0.95, 0.7, 0.43))
	root.add_child(message)
	var fade := ColorRect.new()
	fade.color = Color(0.02, 0.027, 0.036, 1.0)
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade.modulate.a = 0.0
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.name = "SubtleVignette"
	root.add_child(fade)

func _process(delta: float) -> void:
	_idle_character(delta)
	if Input.is_action_just_pressed("camera_left"):
		cam_target += PI * 0.5
	if Input.is_action_just_pressed("camera_right"):
		cam_target -= PI * 0.5
	if Input.is_action_just_pressed("restart_room"):
		_restart_room()
	if Input.is_action_just_pressed("shadow_switch"):
		q_started = Time.get_ticks_msec() / 1000.0
		q_hold_done = false
	if Input.is_action_pressed("shadow_switch") and q_started >= 0.0 and not q_hold_done and shadow_deployed:
		if Time.get_ticks_msec() / 1000.0 - q_started >= 0.4:
			_recall_shadow("The shadow folds back into the cloth.")
			q_hold_done = true
	if Input.is_action_just_released("shadow_switch"):
		if not q_hold_done: _toggle_shadow()
		q_started = -1.0
	if Input.is_action_just_pressed("interact"):
		_interact()
	if projection_dirty:
		_rebuild_projection()
	_update_camera(delta)
	_update_prompt()
	if message.text != "":
		message_timer -= delta
		if message_timer <= 0.0: message.text = ""
	if shadow_deployed and not _shadow_fits_in_illumination(shadow_u, shadow_y):
		_recall_shadow("The light thins. The shadow returns to the body.")

var message_timer := 0.0

func _physics_process(delta: float) -> void:
	if physical_mode:
		_update_body(delta)
	else:
		_update_shadow(delta)

func _update_body(delta: float) -> void:
	var input_2d := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var forward := Vector3(-sin(cam_angle), 0, -cos(cam_angle))
	var right := Vector3(cos(cam_angle), 0, -sin(cam_angle))
	var direction := (right * input_2d.x + forward * -input_2d.y)
	if direction.length_squared() > 1.0: direction = direction.normalized()
	if direction.length_squared() > 0.002:
		body.rotation.y = atan2(direction.x, direction.z)
		_try_push(direction, delta)
	body.velocity.x = direction.x * 3.8
	body.velocity.z = direction.z * 3.8
	if not body.is_on_floor(): body.velocity.y -= 25.0 * delta
	else: body.velocity.y = 0.0
	body.move_and_slide()
	if room_index == 1 and body.position.z < -14.2 and grate_open:
		_enter_room_two()
	elif room_index == 2 and body.position.z < -34.5 and room2_exit_open and not chapter_complete:
		chapter_complete = true
		_show_message("Beyond the machinery, a thin line of dawn.", 6.0)

func _try_push(direction: Vector3, delta: float) -> void:
	if direction.length_squared() < 0.01: return
	var query := PhysicsRayQueryParameters3D.create(body.global_position + Vector3.UP * 0.7,
	body.global_position + Vector3.UP * 0.7 + direction * 0.85)
	query.exclude = [body.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty(): return
	var collider: Object = hit.collider
	if collider is Node3D and collider.is_in_group("pushable"):
		var object := collider as Node3D
		var movement := direction * 1.4 * delta
		var test := PhysicsRayQueryParameters3D.create(object.global_position + Vector3.UP * 0.2,
			object.global_position + Vector3.UP * 0.2 + movement.normalized() * (movement.length() + 0.1))
		test.exclude = [object.get_rid(), body.get_rid()]
		if get_world_3d().direct_space_state.intersect_ray(test).is_empty():
			object.position += movement
			projection_dirty = true

func _update_shadow(delta: float) -> void:
	var horizontal := Input.get_axis("move_left", "move_right")
	shadow_vu = horizontal * 4.0
	if Input.is_action_just_pressed("jump") and shadow_grounded:
		shadow_vy = 10.0
		shadow_grounded = false
	shadow_vy -= 25.0 * delta
	var old_u := shadow_u
	shadow_u += shadow_vu * delta
	shadow_u = clampf(shadow_u, 0.4, 59.6)
	for platform in shadow_platforms:
		if _overlaps_shadow(platform) and shadow_vu != 0.0:
			if shadow_vu > 0: shadow_u = platform.u_min - SHADOW_WIDTH * 0.5
			else: shadow_u = platform.u_max + SHADOW_WIDTH * 0.5
			shadow_vu = 0.0
	var current_zone := _zone_at(old_u, shadow_y + SHADOW_HEIGHT * 0.5)
	if current_zone.is_empty():
		shadow_u = old_u
		shadow_vu = 0.0
		return
	var safe_u_min: float = current_zone.u_min + SHADOW_WIDTH * 0.5
	var safe_u_max: float = current_zone.u_max - SHADOW_WIDTH * 0.5
	if shadow_u < safe_u_min or shadow_u > safe_u_max:
		shadow_u = clampf(shadow_u, safe_u_min, safe_u_max)
		shadow_vu = 0.0
	var previous_y := shadow_y
	shadow_y += shadow_vy * delta
	shadow_grounded = false
	for platform in shadow_platforms:
		if _overlaps_shadow(platform):
			if shadow_vy < 0.0 and previous_y >= platform.y_max - 0.06:
				shadow_y = platform.y_max
				shadow_vy = 0.0
				shadow_grounded = true
			elif shadow_vy > 0.0 and previous_y + SHADOW_HEIGHT <= platform.y_min + 0.06:
				shadow_y = platform.y_min - SHADOW_HEIGHT
				shadow_vy = 0.0
	var safe_y_min: float = current_zone.y_min
	var safe_y_max: float = current_zone.y_max - SHADOW_HEIGHT
	if shadow_y < safe_y_min or shadow_y > safe_y_max:
		shadow_y = clampf(shadow_y, safe_y_min, safe_y_max)
		shadow_vy = 0.0
		shadow_grounded = is_equal_approx(shadow_y, safe_y_min)
	shadow_visual.position = _u_to_world(shadow_u)
	shadow_visual.position.y += shadow_y
	shadow_visual.rotation.y = _wall_rotation(shadow_u)
	var active_wall := _wall_at(shadow_u)
	if active_wall == "BACK": shadow_visual.position.z += 0.06
	elif active_wall == "LEFT": shadow_visual.position.x += 0.06
	else: shadow_visual.position.x -= 0.06
	cam_target = {"LEFT": PI * 0.5, "BACK": 0.0, "RIGHT": -PI * 0.5}[active_wall]

func _overlaps_shadow(platform: Dictionary) -> bool:
	return shadow_u - SHADOW_WIDTH * 0.5 < platform.u_max and shadow_u + SHADOW_WIDTH * 0.5 > platform.u_min and shadow_y < platform.y_max and shadow_y + SHADOW_HEIGHT > platform.y_min

func _current_back() -> float:
	return -10.0 if room_index == 1 else -34.0

func _u_to_world(u: float) -> Vector3:
	return ShadowMath.u_to_world(u, _current_back()).position

func _wall_at(u: float) -> String:
	return "LEFT" if u <= 20 else ("BACK" if u <= 40 else "RIGHT")

func _wall_rotation(u: float) -> float:
	return ShadowMath.u_to_world(u, _current_back()).rotation

func _is_lit(u: float, y: float) -> bool:
	return ShadowMath.is_illuminated(u, y, shadow_zones)

func _zone_at(u: float, y: float) -> Dictionary:
	for zone in shadow_zones:
		if u >= zone.u_min and u <= zone.u_max and y >= zone.y_min and y <= zone.y_max:
			return zone
	return {}

func _shadow_fits_in_illumination(u: float, feet_y: float) -> bool:
	for zone in shadow_zones:
		if u - SHADOW_WIDTH * 0.5 >= zone.u_min and u + SHADOW_WIDTH * 0.5 <= zone.u_max and feet_y >= zone.y_min and feet_y + SHADOW_HEIGHT <= zone.y_max:
			return true
	return false

func _rebuild_projection() -> void:
	projection_dirty = false
	shadow_zones.clear()
	shadow_platforms.clear()
	for visual in projection_root.get_children(): visual.queue_free()
	var back := _current_back()
	for lamp_data in lamps:
		var node: Node3D = lamp_data.node
		var is_room_one := node.global_position.z > -12.0
		if (room_index == 1) != is_room_one: continue
		if not lamp_data.movable or not lamp_data.lit: continue
		var wall: String = lamp_data.wall
		var center: float = ShadowMath.wall_u(wall, node.position.x, node.position.z, back)
		var zone_size := 6.0 if room_index == 1 else 10.0
		var zone: Dictionary = ShadowMath.zone(center, zone_size * 0.5, zone_size, zone_size)
		shadow_zones.append(zone)
		_add_zone_visual(zone)
		if wall == "BACK" or wall == "LEFT" or wall == "RIGHT":
			for box_data in boxes:
				var box_node: Node3D = box_data.node
				var box_room_two := box_node.global_position.z < -12.0
				if (room_index == 2) != box_room_two: continue
				var size: Vector3 = box_data.size
				var box_u: float = ShadowMath.wall_u(wall, box_node.position.x, box_node.position.z, back)
				var extent := size.x if wall == "BACK" else size.z
				var low := box_node.position.y - size.y * 0.5
				var high := box_node.position.y + size.y * 0.5
				if box_u + extent * 0.5 > zone.u_min and box_u - extent * 0.5 < zone.u_max and high > zone.y_min:
					var platform := ShadowMath.box_platform(box_u, extent, maxf(0, low), high, zone)
					if platform.u_max > platform.u_min and platform.y_max > platform.y_min:
						shadow_platforms.append(platform)
						_add_platform_visual(platform)
	# Each room now exposes only the single square produced by its active lantern.

func _add_zone_visual(zone: Dictionary) -> void:
	var light_material := _mat(Color(0.82, 0.56, 0.30, 0.28), 1.0, 0.0, Color(0.38, 0.23, 0.11))
	light_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	light_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for bounds in [[0.0, 20.0], [20.0, 40.0], [40.0, 60.0]]:
		var low: float = maxf(zone.u_min, bounds[0])
		var high: float = minf(zone.u_max, bounds[1])
		if high <= low: continue
		var middle := (low + high) * 0.5
		var wall := _wall_at(middle)
		var dims := Vector3(high - low, zone.y_max - zone.y_min, 0.025)
		if wall != "BACK": dims = Vector3(0.025, zone.y_max - zone.y_min, high - low)
		var mesh := MeshInstance3D.new()
		var shape := BoxMesh.new()
		shape.size = dims
		mesh.mesh = shape
		mesh.material_override = light_material
		mesh.name = "LogicalIlluminationWash"
		mesh.position = ShadowMath.u_to_world(middle, _current_back()).position
		mesh.position.y = (zone.y_min + zone.y_max) * 0.5
		mesh.rotation.y = ShadowMath.u_to_world(middle, _current_back()).rotation
		if wall == "BACK": mesh.position.z += 0.035
		elif wall == "LEFT": mesh.position.x += 0.035
		else: mesh.position.x -= 0.035
		projection_root.add_child(mesh)
		_add_projection_frame(middle, zone, wall)

func _add_projection_frame(center_u: float, zone: Dictionary, wall: String) -> void:
	var width: float = zone.u_max - zone.u_min
	var height: float = zone.y_max - zone.y_min
	var mapped: Dictionary = ShadowMath.u_to_world(center_u, _current_back())
	var frame := Node3D.new()
	frame.name = "IlluminationBoundary"
	frame.position = mapped.position
	frame.position.y = (zone.y_min + zone.y_max) * 0.5
	frame.rotation.y = mapped.rotation
	if wall == "BACK": frame.position.z += 0.045
	elif wall == "LEFT": frame.position.x += 0.045
	else: frame.position.x -= 0.045
	projection_root.add_child(frame)
	var edge_material := _mat(Color(0.76, 0.48, 0.22), 0.85, 0.0, Color(0.48, 0.27, 0.10))
	edge_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for side in [-1.0, 1.0]:
		_add_frame_bar(frame, Vector3(side * width * 0.5, 0, 0), Vector3(0.075, height + 0.075, 0.045), edge_material)
		_add_frame_bar(frame, Vector3(0, side * height * 0.5, 0), Vector3(width + 0.075, 0.075, 0.045), edge_material)

func _add_frame_bar(parent: Node3D, bar_position: Vector3, bar_size: Vector3, material: Material) -> void:
	var bar := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = bar_size
	bar.mesh = shape
	bar.position = bar_position
	bar.material_override = material
	parent.add_child(bar)

func _add_platform_visual(platform: Dictionary) -> void:
	var span: float = platform.u_max - platform.u_min
	var center_u: float = (platform.u_min + platform.u_max) * 0.5
	var wall := _wall_at(center_u)
	var dimensions := Vector3(span, platform.y_max - platform.y_min, 0.035)
	if wall != "BACK": dimensions = Vector3(0.035, platform.y_max - platform.y_min, span)
	var mesh := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = dimensions
	mesh.mesh = shape
	var shade := _mat(Color(0.018, 0.023, 0.029, 0.86), 1.0)
	shade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shade.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material_override = shade
	var mapped: Dictionary = ShadowMath.u_to_world(center_u, _current_back())
	mesh.position = mapped.position
	mesh.position.y = (platform.y_min + platform.y_max) * 0.5
	mesh.rotation.y = mapped.rotation
	if wall == "BACK": mesh.position.z += 0.035
	elif wall == "LEFT": mesh.position.x += 0.035
	else: mesh.position.x -= 0.035
	mesh.name = "BoxShadowPlatform"
	projection_root.add_child(mesh)

func _toggle_shadow() -> void:
	if physical_mode:
		if shadow_deployed:
			if _shadow_fits_in_illumination(shadow_u, shadow_y):
				physical_mode = false
				_play_tone(360.0, 0.16, 0.025)
				_show_message("The cloth goes still. The wall begins to breathe.", 2.5)
			else:
				_recall_shadow("No light holds the shadow here.")
			return
		var candidate := _nearest_lit_wall_u(body.global_position)
		if candidate < 0.0:
			_show_message("A lit wall is needed to let go.", 2.0)
			return
		shadow_u = candidate
		shadow_y = 0.25
		shadow_vu = 0.0
		shadow_vy = 0.0
		shadow_deployed = true
		physical_mode = false
		shadow_visual.visible = true
		_play_tone(360.0, 0.16, 0.025)
		_show_message("A second silhouette stirs in the light.", 2.5)
	else:
		physical_mode = true
		_show_message("The shadow remains on the wall.", 1.8)

func _nearest_lit_wall_u(pos: Vector3) -> float:
	var candidates: Array[Dictionary] = [
		{"u": ShadowMath.wall_u("LEFT", pos.x, pos.z, _current_back()), "distance": absf(pos.x + LIMIT)},
		{"u": ShadowMath.wall_u("BACK", pos.x, pos.z, _current_back()), "distance": absf(pos.z - _current_back())},
		{"u": ShadowMath.wall_u("RIGHT", pos.x, pos.z, _current_back()), "distance": absf(pos.x - LIMIT)}
	]
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.distance < b.distance)
	for candidate in candidates:
		if _shadow_fits_in_illumination(candidate.u, pos.y): return candidate.u
	return -1.0

func _recall_shadow(text: String) -> void:
	shadow_deployed = false
	physical_mode = true
	shadow_visual.visible = false
	shadow_vu = 0.0
	shadow_vy = 0.0
	_play_tone(210.0, 0.2, 0.022)
	_show_message(text, 2.6)

func _interact() -> void:
	if not physical_mode:
		if _shadow_near_lever(room_index): _activate_lever(room_index)
		return
	var nearest: Dictionary = {}
	var best := 2.2
	for item in lamps:
		var node: Node3D = item.node
		var room_two := node.global_position.z < -12.0
		if room_two != (room_index == 2): continue
		if not item.movable: continue
		var distance := body.global_position.distance_to(node.global_position)
		if distance < best: best = distance; nearest = item
	if nearest.is_empty(): return
	if room_index == 1:
		nearest.lit = not nearest.lit
		nearest.node.set_meta("lit", nearest.lit)
		(nearest.light as OmniLight3D).light_energy = 1.65 if nearest.lit else 0.0
		(nearest.glow as MeshInstance3D).material_override = warm_glow if nearest.lit else dark_stone
		_show_message("The lantern is lit." if nearest.lit else "The lantern goes dark.", 2.0)
		_play_tone(520.0 if nearest.lit else 210.0, 0.19, 0.035)
	elif not nearest.lit:
		nearest.lit = true
		nearest.node.set_meta("lit", true)
		(nearest.light as OmniLight3D).light_energy = 1.65
		(nearest.glow as MeshInstance3D).material_override = warm_glow
		_show_message("The wick catches. Dust turns gold.", 2.5)
		_play_tone(520.0, 0.19, 0.035)
	else:
		var faces: Array[String] = ["BACK", "RIGHT", "LEFT"]
		var idx := faces.find(nearest.wall)
		nearest.wall = faces[(idx + 1) % faces.size()]
		nearest.node.set_meta("facing", nearest.wall)
		_show_message("The lantern turns toward %s." % nearest.wall, 1.8)
		_play_tone(290.0, 0.11, 0.02)
	projection_dirty = true

func _shadow_near_lever(room_num: int) -> bool:
	var lever_u := 30.0 if room_num == 1 else 22.5
	return shadow_deployed and _is_lit(shadow_u, shadow_y + 0.7) and absf(shadow_u - lever_u) < 1.8 and shadow_y < 1.2 and room_num == room_index

func _activate_lever(room_num: int) -> void:
	if room_num == 1 and lever_open: return
	if room_num == 2 and room2_exit_open: return
	if room_num == 1:
		lever_open = true
		grate_open = true
		_raise_grate()
	else:
		room2_exit_open = true
		for obj in get_tree().get_nodes_in_group("room2_door"):
			_raise_door(obj as StaticBody3D)
	projection_dirty = true
	_show_message("Iron answers the hand on the far wall.", 3.0)
	_play_tone(125.0, 0.42, 0.04)

func _raise_grate() -> void:
	if not is_instance_valid(grate): return
	var blocker := grate.get_node_or_null("GrateCollision") as CollisionShape3D
	if blocker: blocker.set_deferred("disabled", true)
	var tween := create_tween()
	tween.tween_property(grate, "position:y", 6.45, 0.95).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _raise_door(door: StaticBody3D) -> void:
	if not is_instance_valid(door): return
	var blocker := door.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if blocker: blocker.set_deferred("disabled", true)
	var tween := create_tween()
	tween.tween_property(door, "position:y", door.position.y + 4.8, 0.95).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.finished.connect(door.queue_free)

func _update_camera(delta: float) -> void:
	cam_angle = lerp_angle(cam_angle, cam_target, minf(1.0, delta * 4.5))
	var focus := shadow_visual.global_position + Vector3(0, 1.0, 0) if not physical_mode else body.global_position + Vector3(0, 0.85, 0)
	if room_index == 1 and physical_mode and not started:
		focus = Vector3(0, 1.2, 4.3)
		if body.position.z < 6.8: started = true
	var distance := 12.3 if physical_mode else 10.0
	var height := 9.0 if physical_mode else 5.8
	var desired := focus + Vector3(sin(cam_angle) * distance, height, cos(cam_angle) * distance)
	camera_pivot.global_position = camera_pivot.global_position.lerp(focus, minf(1.0, delta * 5.0))
	var candidate := camera.global_position.lerp(desired, minf(1.0, delta * 3.8))
	var camera_ray := PhysicsRayQueryParameters3D.create(focus, candidate)
	camera_ray.exclude = [body.get_rid()]
	camera_ray.collision_mask = 1
	var obstruction := get_world_3d().direct_space_state.intersect_ray(camera_ray)
	if not obstruction.is_empty():
		candidate = obstruction.position + obstruction.normal * 0.28
	camera.global_position = candidate
	camera.look_at(focus, Vector3.UP)

func _update_prompt() -> void:
	if not physical_mode:
		if _shadow_near_lever(room_index): prompt.text = "E   Pull the lever"
		else: prompt.text = ""
		return
	for item in lamps:
		var node: Node3D = item.node
		if item.movable and (node.global_position.z < -12.0) == (room_index == 2) and body.global_position.distance_to(node.global_position) < 2.2:
			prompt.text = "E   Light / extinguish lantern     Q   Release shadow" if room_index == 1 else "E   Turn lantern     Q   Release shadow"
			return
	for item in boxes:
		if (item.node.global_position.z < -12.0) == (room_index == 2) and body.global_position.distance_to(item.node.global_position) < 1.8:
			prompt.text = "W A S D   Push"
			return
	prompt.text = ""

func _show_message(text: String, duration: float = 2.4) -> void:
	message.text = text
	message_timer = duration

func _enter_room_two() -> void:
	room_index = 2
	physical_mode = true
	if shadow_deployed: shadow_visual.visible = false; shadow_deployed = false
	cam_angle = 0.0
	cam_target = 0.0
	projection_dirty = true
	_show_message("The chamber narrows into the old works.", 3.2)

func _restart_room() -> void:
	if room_index == 1:
		body.position = body_spawn
		body.velocity = Vector3.ZERO
		lever_open = false
		grate_open = false
		grate.position = Vector3(0, 1.65, 0)
		var blocker := grate.get_node_or_null("GrateCollision") as CollisionShape3D
		if blocker: blocker.disabled = false
		for item in lamps:
			if item.node.global_position.z > -12.0 and item.movable:
				item.lit = false
				(item.light as OmniLight3D).light_energy = 0.0
				(item.glow as MeshInstance3D).material_override = dark_stone
	else:
		body.position = Vector3(0, 0.08, -16.3)
		body.velocity = Vector3.ZERO
		room2_exit_open = false
		chapter_complete = false
		if not is_instance_valid(room_two_door): _add_door(decor_root.get_node("02_The_Manipulation_of_Light"), Vector3(5.5, 2.0, -33.8), 2)
		for item in boxes:
			if item.node.global_position.z < -12.0: item.node.position = item.initial
		for item in lamps:
			if item.node.global_position.z < -12.0 and item.movable:
				item.node.position = Vector3(-7.5, 0.05, -19.5)
				item.wall = "LEFT"
	shadow_deployed = false
	physical_mode = true
	shadow_visual.visible = false
	projection_dirty = true
	_show_message("The room settles back into place.", 2.2)

func _on_resize() -> void:
	if camera: camera.force_update_transform()

func _idle_character(delta: float) -> void:
	if character_model == null or not is_instance_valid(character_model): return
	idle_phase += delta
	var moving := Vector2(body.velocity.x, body.velocity.z).length() > 0.2
	if moving:
		character_model.rotation.z = lerpf(character_model.rotation.z, 0.035 * sin(idle_phase * 11.0), minf(1.0, delta * 8.0))
		character_model.position.y = 0.05 + absf(sin(idle_phase * 11.0)) * 0.035
	else:
		character_model.rotation.z = lerpf(character_model.rotation.z, 0.012 * sin(idle_phase * 1.3), minf(1.0, delta * 2.0))
		character_model.position.y = 0.05 + sin(idle_phase * 1.3) * 0.008

func _play_tone(frequency: float, duration: float, amplitude: float) -> void:
	var player := AudioStreamPlayer.new()
	player.stream = _make_wave_stream(frequency, duration, amplitude, false)
	player.volume_db = -8.0
	add_child(player)
	player.play()
	get_tree().create_timer(duration + 0.25).timeout.connect(player.queue_free)
	player.finished.connect(player.queue_free)

func _make_wave_stream(frequency: float, duration: float, amplitude: float, looped: bool) -> AudioStreamWAV:
	var frames := maxi(1, int(AUDIO_RATE * duration))
	var bytes := PackedByteArray()
	bytes.resize(frames * 4)
	for i in range(frames):
		var fade := 1.0 if looped else minf(1.0, minf(float(i) / 220.0, float(frames - i) / 900.0))
		var hum := sin(TAU * frequency * float(i) / AUDIO_RATE) * amplitude
		var wind := randf_range(-0.00025, 0.00025) if looped else 0.0
		var sample := int(clampf((hum + wind) * fade, -1.0, 1.0) * 32767.0)
		bytes.encode_s16(i * 4, sample)
		bytes.encode_s16(i * 4 + 2, sample)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.stereo = true
	stream.mix_rate = int(AUDIO_RATE)
	stream.data = bytes
	if looped:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = frames
	return stream

func _add_ornament_decal(pos: Vector3, decal_name: String) -> void:
	var mesh := _add_box(decor_root, decal_name, pos, Vector3(0.12, 4.4, 0.12), rust, false)
	mesh.rotation.z = 0.2
