extends Node3D

const ShadowMath = preload("res://scripts/shadow_projection.gd")
const LIMIT := 10.0
const SHADOW_WIDTH := 0.8
const SHADOW_HEIGHT := 1.5
const CAMERA_RADIUS := 13.2
## Orbit camera: lowered and brought closer (was 15.0 / 4.2 / 2.15) for a more immersive
## framing with less empty floor in the foreground.
const CAMERA_HEIGHT := 3.6
const CAMERA_FOCUS_HEIGHT := 1.95
const SHADOW_CAMERA_DISTANCE := 10.8
## Margin above and below the light square in the shadow-mode frame, in meters.
const SHADOW_VIEW_MARGIN := 0.9
## Orbit camera clearance in front of a divider wall, and how far in front of a hidden wall
## attached objects are also hidden (view occlusion), in meters.
const CAMERA_WALL_CLEARANCE := 0.6
const OCCLUSION_DEPTH := 1.6
## Extra space kept below the light square for the on-screen prompts, in meters at the wall.
const SHADOW_VIEW_UI_SPACE := 1.6
## Render layer of every physical object that is not a crate, lantern or the body (furniture,
## gates, decoration). Crates/lantern glass use layer 20, lantern cages 19, the body 3.
const OBJECT_LAYER := 1 << 16
const SHADOW_VIEW_CULL_MASK := 0xFFFFF & ~OBJECT_LAYER & ~(1 << 19) & ~(1 << 18) & ~(1 << 2)

var stone: StandardMaterial3D
var dark_stone: StandardMaterial3D
var rust: StandardMaterial3D
var cloth: StandardMaterial3D
var wood: StandardMaterial3D
var iron: StandardMaterial3D
var warm_glow: StandardMaterial3D
var body: CharacterBody3D
var shadow_visual: Node3D
var shadow_model: Node3D
var camera: Camera3D
var camera_pivot: Node3D
var camera_hidden_wall := ""
var camera_hidden_room := -1
var shadow_camera_hidden: Array[Dictionary] = []
var prompt: Label
var message: Label
var physical_mode := true
var shadow_deployed := false
var q_started := -1.0
var q_hold_done := false
var cam_angle := 0.0
var cam_target := 0.0
# 1-based index into `rooms` of the room the body currently occupies.
var room_index := 1
var shadow_u := 5.0
var shadow_y := 0.0
var shadow_vu := 0.0
var shadow_vy := 0.0
var shadow_grounded := true
var shadow_zones: Array[Dictionary] = []
var shadow_platforms: Array[Dictionary] = []
var projection_dirty := true
# Library objects discovered in the authored scene (see scripts/library/).
var rooms: Array[SombraRoom] = []
var lamps: Array[SombraLantern] = []
var boxes: Array[SombraMovableBox] = []
var gates: Array[SombraGate] = []
var levers: Array[SombraLever] = []
var plates: Array[SombraPressurePlate] = []
var stars: Array[SombraStarFragment] = []
var hide_spots: Array[SombraHideSpot] = []
var hazards: Array[SombraHazard] = []
var monsters: Array[SombraMonster] = []
var red_lights: Array[SombraRedLight] = []
# Hiding place the body is inside (null = not hiding). While hidden the monster cannot see it.
var hiding_in: SombraHideSpot
# A catch or a hazard is resolving: input ignored until the room restarts.
var dying := false
## Cinematics (SombraStarGateSequence...): no player input while locked; `autopilot_target` walks
## the body to a point by itself; `cinematic_shake` jolts the camera (metres).
var input_locked := false
var autopilot_target: Variant = null
var cinematic_shake := 0.0
## Entry point the body arrived through (GameState.entry_point, e.g. "from_hub"); "" = the start.
var arrived_from := ""
## Noise added to the monsters' alert meter per second of crate pushing.
const PUSH_NOISE_PER_SECOND := 50.0
# Pillar levers whose silhouette a lit lantern currently casts on the active wall: one entry per
# projected lever ({lever, wall, u, y, handle, knob}); the shadow pulls these, not the lever.
var lever_shadows: Array[Dictionary] = []
# End of the demo (the star fragment was picked up): controls stop, the ending screen shows.
var ending := false
var ending_ready := false
var ending_layer: CanvasLayer
var ending_prompt: Label
var ending_time := 0.0
var star_hums: Dictionary = {}
var chapter_complete := false
var projection_root: Node3D
var character_model: Node3D
var idle_phase := 0.0
const AUDIO_RATE := 22050.0
const PUSH_SPEED := 1.5
const BODY_SPEED := 3.8
# Cached presentation resources: projection rebuilds happen every frame while a crate is pushed,
# so materials/shaders are created once instead of on each rebuild.
var wall_wash_material: ShaderMaterial
var platform_material: ShaderMaterial
var frame_material: StandardMaterial3D
var figure_material: ShaderMaterial
var _figure_tween: Tween
var faded_materials: Dictionary = {}
# Sound (see scripts/sombra_audio.gd).
var audio: SombraAudio
## Emitted after R or a death restored the active room (the boss director re-arms its phase).
signal room_restarted(index: int)
## Title screen shown when the game starts as the main scene (never in tests or sub-scenes).
@export var show_start_screen := true
## The body starts lying on the floor at the first room's spawn and gets up before the player
## takes control (the body tutorial: it has just fallen). Seconds lying, then getting up.
@export var start_lying := false
@export_range(0.0, 5.0, 0.1) var lying_time := 1.6
## Full game: id stored in GameState when this sequence's star fragment is picked up
## ("installation_1"). Used when the fragment itself has no fragment_id. Empty = demo ending.
@export var fragment_id := ""
## Hub spawn point the player returns to after the fragment.
@export var fragment_return_spawn := ""
## Falling into a pit: the body dies this far below its room's floor, with this message.
@export var fall_death_depth := 2.5
## Shown when the body tries to release its shadow in a relay light.
@export var relay_light_message := "This light won't take you... Your shadow has to come from the first one."
@export var fall_death_message := "I don't think you should fall any further."
var game_started := true
var title_layer: CanvasLayer
var title_prompt: Label
var title_time := 0.0
var step_distance := 0.0
var push_moved := false
# Shadow-mode camera: horizontal anchor along the wall (u) and the light square it frames.
var shadow_camera_u := 0.0
var shadow_camera_zone: Dictionary = {}
# View occlusion: meshes that may hide behind a hidden wall, and the ones currently hidden.
var occlusion_candidates: Array[GeometryInstance3D] = []
var occluded_meshes: Dictionary = {}

func _ready() -> void:
	add_to_group("sombra_game")
	_setup_input()
	_make_materials()
	_make_environment()
	_bind_authored_world()
	_build_player()
	_build_camera()
	_build_ui()
	audio = SombraAudio.new()
	audio.name = "Audio"
	add_child(audio)
	audio.ambience_to(-13.0, 4.0)
	for star in stars:
		star_hums[star.get_instance_id()] = audio.loop_at("star_hum_loop", star, -9.0)
	if show_start_screen and get_tree().current_scene == self:
		game_started = false
		_build_title_screen()
	_rebuild_projection()
	_activate_room_monsters()
	if not monsters.is_empty(): audio.loop_at("machine_loop", monsters[0], -12.0)
	elif not red_lights.is_empty(): audio.loop_at("machine_loop", red_lights[0], -15.0)
	get_viewport().size_changed.connect(_on_resize)
	_apply_entry_point()
	if start_lying and arrived_from == "": _get_up()

## The body lies on its side, then rights itself; no control until it stands.
func _get_up() -> void:
	if character_model == null: return
	input_locked = true
	character_model.set_lying(1.0)
	await get_tree().create_timer(lying_time).timeout
	if not is_inside_tree() or character_model == null: return
	var tween := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_method(character_model.set_lying, 1.0, 0.0, 0.8)
	await tween.finished
	character_model.set_lying(0.0)
	input_locked = false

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
	var stone_texture := _make_surface_texture(141, 0.16)
	var wall_texture := _make_surface_texture(142, 0.22)
	var stone_normal := _make_surface_normal(141)
	stone = _mat(Color(0.30, 0.33, 0.36), 0.96)
	stone.albedo_texture = stone_texture
	stone.normal_enabled = true
	stone.normal_texture = stone_normal
	stone.normal_scale = 0.22
	stone.uv1_triplanar = true
	stone.uv1_world_triplanar = true
	stone.uv1_scale = Vector3(0.48, 0.48, 0.48)
	dark_stone = _mat(Color(0.21, 0.25, 0.29), 0.98)
	dark_stone.albedo_texture = wall_texture
	dark_stone.normal_enabled = true
	dark_stone.normal_texture = stone_normal
	dark_stone.normal_scale = 0.12
	dark_stone.uv1_triplanar = true
	dark_stone.uv1_world_triplanar = true
	dark_stone.uv1_scale = Vector3(0.48, 0.48, 0.48)
	rust = _mat(Color(0.21, 0.105, 0.068), 0.88, 0.32)
	rust.albedo_texture = _make_surface_texture(278, 0.21)
	rust.normal_enabled = true
	rust.normal_texture = _make_surface_normal(278)
	rust.normal_scale = 0.35
	rust.uv1_triplanar = true
	rust.uv1_world_triplanar = true
	rust.uv1_scale = Vector3(0.72, 0.72, 0.72)
	cloth = _mat(Color(0.35, 0.29, 0.23), 1.0)
	wood = _mat(Color(0.46, 0.34, 0.23), 0.88)
	wood.albedo_texture = _make_wood_texture()
	wood.normal_enabled = true
	wood.normal_texture = _make_surface_normal(513)
	wood.normal_scale = 0.32
	wood.uv1_triplanar = true
	wood.uv1_world_triplanar = true
	wood.uv1_scale = Vector3(0.9, 0.9, 0.9)
	iron = _mat(Color(0.20, 0.22, 0.23), 0.72, 0.72)
	iron.albedo_texture = _make_surface_texture(614, 0.16)
	iron.normal_enabled = true
	iron.normal_texture = _make_surface_normal(614)
	iron.normal_scale = 0.24
	iron.uv1_triplanar = true
	iron.uv1_world_triplanar = true
	iron.uv1_scale = Vector3(1.6, 1.6, 1.6)
	warm_glow = _mat(Color(0.95, 0.56, 0.22), 0.45, 0.0, Color(1.0, 0.39, 0.12) * 1.3)

func _make_surface_texture(seed: int, strength: float) -> Texture2D:
	var noise := FastNoiseLite.new()
	noise.seed = seed
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.026
	noise.fractal_octaves = 4
	noise.fractal_gain = 0.52
	var image := Image.create(192, 192, false, Image.FORMAT_RGBA8)
	for y in range(192):
		for x in range(192):
			var broad := noise.get_noise_2d(float(x) * 2.8, float(y) * 2.8)
			var fine := noise.get_noise_2d(float(x) * 13.0 + 43.0, float(y) * 13.0 - 17.0)
			var damp := noise.get_noise_2d(float(x) * 0.19 + 17.0, float(y) * 0.34 - 29.0)
			var cracks := absf(noise.get_noise_2d(float(x) * 0.31 + 73.0, float(y) * 0.31 + 5.0))
			var value := 0.90 + broad * strength + fine * strength * 0.24 + damp * strength * 0.38
			# Thin irregular mineral fissures and damp blooms give the stone a worn, non-tiling read.
			if cracks < 0.008: value *= 0.88
			if seed == 142 and damp < -0.48: value *= 0.68
			# Rust forms darker, irregular blooms instead of uniform brown paint.
			if seed == 278 and broad < -0.34: value *= 0.56
			value = clampf(value, 0.42, 1.0)
			image.set_pixel(x, y, Color(value, value, value, 1.0))
	return ImageTexture.create_from_image(image)

func _make_wood_texture() -> Texture2D:
	var noise := FastNoiseLite.new()
	noise.seed = 513
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.035
	noise.fractal_octaves = 3
	var image := Image.create(192, 192, false, Image.FORMAT_RGBA8)
	for y in range(192):
		for x in range(192):
			var grain := noise.get_noise_2d(float(x) * 16.0, float(y) * 1.4)
			var knot := noise.get_noise_2d(float(x) * 2.0, float(y) * 2.0)
			var bands := sin(float(y) * 0.24 + grain * 2.8) * 0.035
			var value := clampf(0.88 + grain * 0.11 + knot * 0.055 + bands, 0.58, 1.0)
			image.set_pixel(x, y, Color(value, value * 0.98, value * 0.94, 1.0))
	return ImageTexture.create_from_image(image)

func _make_surface_normal(seed: int) -> Texture2D:
	var noise := FastNoiseLite.new()
	noise.seed = seed
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.055
	noise.fractal_octaves = 3
	var image := Image.create(192, 192, false, Image.FORMAT_RGBA8)
	for y in range(192):
		for x in range(192):
			var px := float(x) * 2.5
			var py := float(y) * 2.5
			var dx := noise.get_noise_2d(px + 1.0, py) - noise.get_noise_2d(px - 1.0, py)
			var dy := noise.get_noise_2d(px, py + 1.0) - noise.get_noise_2d(px, py - 1.0)
			var normal := Vector3(-dx * 2.2, -dy * 2.2, 1.0).normalized()
			image.set_pixel(x, y, Color(normal.x * 0.5 + 0.5, normal.y * 0.5 + 0.5, normal.z * 0.5 + 0.5, 1.0))
	return ImageTexture.create_from_image(image)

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
	# A scene that authors its own look (WorldEnvironment + lights, e.g. the visual test room)
	# keeps it; otherwise the chapter's original procedural environment is created.
	if not find_children("*", "WorldEnvironment", true, false).is_empty(): return
	var env := WorldEnvironment.new()
	var data := Environment.new()
	data.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.014, 0.024, 0.038)
	sky_mat.sky_horizon_color = Color(0.065, 0.085, 0.105)
	sky_mat.ground_bottom_color = Color(0.006, 0.01, 0.018)
	sky_mat.ground_horizon_color = Color(0.028, 0.04, 0.055)
	sky.sky_material = sky_mat
	data.sky = sky
	data.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	data.ambient_light_color = Color(0.23, 0.27, 0.31)
	data.ambient_light_energy = 0.84
	data.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	data.adjustment_enabled = true
	data.adjustment_brightness = 1.02
	data.adjustment_contrast = 1.08
	data.adjustment_saturation = 0.78
	data.fog_enabled = true
	data.fog_light_color = Color(0.065, 0.092, 0.125)
	data.fog_density = 0.012
	data.fog_sky_affect = 0.38
	data.glow_enabled = true
	data.glow_intensity = 0.32
	data.glow_bloom = 0.045
	data.glow_hdr_threshold = 1.6
	env.environment = data
	add_child(env)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-52, 35, 0)
	key.light_color = Color(0.56, 0.64, 0.72)
	key.light_energy = 0.36
	key.shadow_enabled = true
	# Crates stay lit and visible, but only their logical 1:1 wall projection may cast a shadow.
	key.shadow_caster_mask = 4294443007
	add_child(key)

func _bind_authored_world() -> void:
	# Everything is discovered from the authored scene by script class, so any level built
	# from scenes/library/ objects under a SombraRoom works without code changes.
	projection_root = Node3D.new()
	projection_root.name = "ProjectedShadowPlatforms"
	add_child(projection_root)
	silhouette_root = Node3D.new()
	silhouette_root.name = "ObjectSilhouettes"
	add_child(silhouette_root)
	for node in find_children("*", "Node3D", true, false):
		if node is SombraRoom: rooms.append(node)
	assert(not rooms.is_empty(), "SOMBRA needs at least one SombraRoom (scripts/library/sombra_room.gd) in the scene.")
	for node in find_children("*", "Node3D", true, false):
		if node is SombraLantern:
			lamps.append(node)
			(node as SombraLantern).state_changed.connect(_on_mechanism_changed)
		elif node is SombraMovableBox: boxes.append(node)
		elif node is SombraGate:
			gates.append(node)
			(node as SombraGate).opened.connect(_on_gate_opened.bind(node))
		elif node is SombraLever:
			levers.append(node)
			(node as SombraLever).activated.connect(_on_lever_activated.bind(node))
		elif node is SombraPressurePlate:
			plates.append(node)
			(node as SombraPressurePlate).changed.connect(_on_plate_changed.bind(node))
		elif node is SombraStarFragment:
			stars.append(node)
		elif node is SombraHideSpot: hide_spots.append(node)
		elif node is SombraHazard: hazards.append(node)
		elif node is SombraMonster: monsters.append(node)
		elif node is SombraRedLight: red_lights.append(node)
	for box in boxes:
		if box is SombraLiftColumn:
			(box as SombraLiftColumn).moving.connect(_on_mechanism_changed)
			(box as SombraLiftColumn).move_started.connect(_on_column_move_started.bind(box))
	# A prop placed against a wall (e.g. a wardrobe instance) can carry metadata/receiver_wall on
	# its root: all its meshes then hide together with that wall when the camera turns.
	# Objects seen edge-on from the side cameras (e.g. a room-wide grate) can carry
	# metadata/hide_on_side_view: they hide while the camera looks from LEFT or RIGHT.
	for node in find_children("*", "Node3D", true, false):
		if node.get_meta("hide_on_side_view", false):
			for mesh in node.find_children("*", "GeometryInstance3D", true, false):
				mesh.add_to_group("hide_on_side_view")
	for node in find_children("*", "Node3D", true, false):
		if node.has_meta("receiver_wall") and not node is GeometryInstance3D:
			var prop_wall := str(node.get_meta("receiver_wall"))
			if prop_wall == "AUTO": prop_wall = _classify_wall(node.global_position)
			for mesh in node.find_children("*", "GeometryInstance3D", true, false):
				mesh.add_to_group("room_wall_%s" % prop_wall)
				if node.has_meta("room1_divider"): _register_divider(mesh, _room_index_of(node.global_position.z))
	for mesh in find_children("*", "GeometryInstance3D", true, false):
		if mesh.has_meta("receiver_wall"):
			var wall := str(mesh.get_meta("receiver_wall"))
			if wall == "AUTO": wall = _classify_wall(mesh.global_position)
			mesh.add_to_group("room_wall_%s" % wall)
		if mesh.has_meta("room1_divider"):
			_register_divider(mesh, _room_index_of(mesh.global_position.z))
		if mesh.has_meta("shadow_fade_occluder"):
			mesh.add_to_group("shadow_fade_occluder")
	for lever in levers:
		# Wall lever visuals hide together with the receiver wall they are mounted on. Pillar
		# levers stand in the room like any other object.
		if lever.projected: continue
		var wall := _lever_wall(lever)
		for mesh in lever.find_children("*", "GeometryInstance3D", true, false):
			mesh.add_to_group("room_wall_%s" % wall)
			if wall == "BACK" and _room_has_divider(_room_index_of(lever.global_position.z)):
				_register_divider(mesh, _room_index_of(lever.global_position.z))
	_assign_object_layers()
	_collect_occlusion_candidates()
	for lamp in lamps: _aim_lamp(lamp)

## Moves every physical object of the rooms to OBJECT_LAYER so the shadow-mode camera can hide
## them all at once. Kept on their layers: wall surfaces (meshes tagged receiver_wall), floors,
## ceilings, levers (the shadow interacts with them), dust and the light beyond the exit. Crates,
## lanterns and the body already live on their own layers.
## Meshes the view occlusion may hide: everything in the rooms except the walls and pieces that
## already follow a wall (receiver walls, wall props, levers), dividers and side-view pieces.
func _collect_occlusion_candidates() -> void:
	for room in rooms:
		for node in room.find_children("*", "GeometryInstance3D", true, false):
			var skip := node.is_in_group("room_divider") or node.is_in_group("hide_on_side_view")
			for wall in ["LEFT", "BACK", "RIGHT"]: skip = skip or node.is_in_group("room_wall_%s" % wall)
			if not skip: occlusion_candidates.append(node)

func _assign_object_layers() -> void:
	for room in rooms:
		for node in room.find_children("*", "GeometryInstance3D", true, false):
			var mesh := node as GeometryInstance3D
			if mesh.layers != 1 or mesh is GPUParticles3D or mesh.has_meta("receiver_wall"): continue
			if _keeps_in_shadow_view(mesh): continue
			if _is_architecture(mesh): continue
			mesh.layers = OBJECT_LAYER

## Pieces that are part of a wall (e.g. a sealed door filling a doorway) carry
## metadata/keep_in_shadow_view so the wall does not look open while in shadow mode.
func _keeps_in_shadow_view(mesh: Node) -> bool:
	var node := mesh
	while node != null and not node is SombraRoom:
		if node.get_meta("keep_in_shadow_view", false): return true
		node = node.get_parent()
	return false

func _is_architecture(mesh: Node) -> bool:
	var node := mesh
	while node != null and not node is SombraRoom:
		# Wall levers stay visible in shadow mode (the shadow pulls them); a pillar lever is a
		# physical object, hidden like the rest: the shadow pulls its projected silhouette.
		if node is SombraLever: return not (node as SombraLever).projected
		if node.scene_file_path.contains("floor"): return true
		var n := String(node.name)
		for keep in ["Floor", "Ceiling", "Girder", "Cornice", "Lintel", "Dawn"]:
			if n.contains(keep): return true
		node = node.get_parent()
	return false

func _register_divider(mesh: Node, owner_room: int) -> void:
	# Divider pieces (a room's BACK wall that separates it from the next room) are only shown
	# while their own room is active, so they never block the view into the following room.
	mesh.add_to_group("room_divider")
	mesh.set_meta("divider_room", owner_room)

func _room_has_divider(index: int) -> bool:
	for mesh in get_tree().get_nodes_in_group("room_divider"):
		if int(mesh.get_meta("divider_room", -1)) == index: return true
	return false

func _room(index: int = room_index) -> SombraRoom:
	return rooms[clampi(index, 1, rooms.size()) - 1]

## 1-based index of the room whose center is nearest along z.
func _room_index_of(z: float) -> int:
	var best := 1
	for i in range(rooms.size()):
		if absf(z - rooms[i].get_center_z()) < absf(z - rooms[best - 1].get_center_z()): best = i + 1
	return best

func _in_active_room(node: Node3D) -> bool:
	return _room_index_of(node.global_position.z) == room_index

func _classify_wall(pos: Vector3) -> String:
	var dz := pos.z - _room(_room_index_of(pos.z)).get_center_z()
	if absf(pos.x) > absf(dz): return "RIGHT" if pos.x > 0.0 else "LEFT"
	return "BACK"

func _lever_wall(lever: Node3D) -> String:
	var pos := lever.global_position
	var back := _room(_room_index_of(pos.z)).get_back_z()
	var distances := {"LEFT": absf(pos.x + LIMIT), "BACK": absf(pos.z - back), "RIGHT": absf(pos.x - LIMIT)}
	var best := "BACK"
	for wall in distances:
		if distances[wall] < distances[best]: best = wall
	return best

func _aim_lamp(lamp: SombraLantern) -> void:
	lamp.aim(_room(_room_index_of(lamp.global_position.z)).get_back_z())

func _on_mechanism_changed() -> void:
	projection_dirty = true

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

func _build_player() -> void:
	body = CharacterBody3D.new()
	body.name = "PhysicalPlush"
	body.position = _room(1).get_spawn_position()
	body.floor_snap_length = 0.25
	body.safe_margin = 0.03
	body.collision_mask = 3
	add_child(body)
	body.add_to_group("plate_presser")
	body.add_to_group("sombra_player")
	var collider := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.38
	capsule.height = 1.45
	collider.shape = capsule
	collider.position.y = 0.73
	body.add_child(collider)
	# The look of the protagonist lives in scenes/characters/protagonist_visual.tscn
	# (SombraCharacterVisual): the GLB placeholder now, 2.5D spritesheets later.
	var visual_scene: PackedScene = load("res://scenes/characters/protagonist_visual.tscn")
	var visual := visual_scene.instantiate() as SombraCharacterVisual
	visual.name = "ImportedPlush"
	body.add_child(visual)
	character_model = visual
	# The body is lit by every light but never shadows the receiver walls (see SombraLantern).
	visual.set_layers(SombraLantern.BODY_LAYER)
	visual.set_meta("model_bounds_checked", true)
	shadow_visual = Node3D.new()
	shadow_visual.name = "ControllableShadow"
	add_child(shadow_visual)
	var silhouette := visual_scene.instantiate() as SombraCharacterVisual
	shadow_visual.add_child(silhouette)
	shadow_model = silhouette
	# Flattened against the wall so it reads as a projected silhouette, not a painted doll.
	shadow_model.scale = Vector3(0.85, 0.85, 0.04)
	shadow_model.position.y = 0.02
	# Same shader and color as every other shadow; it is only drawn where light falls
	# (shaders/shadow_silhouette.gdshader). Drawn above the crate silhouettes.
	figure_material = ShaderMaterial.new()
	figure_material.shader = load("res://shaders/shadow_silhouette.gdshader")
	figure_material.render_priority = 2
	silhouette.set_silhouette(figure_material)
	# The fold at a corner (iteration 8): a second copy of the figure on the neighbouring wall,
	# laid out as if that wall went on past the corner. Each copy's part beyond the corner is
	# behind the other wall and hidden by it, so near a corner the figure bends around it instead
	# of jumping from one wall to the other. Child of shadow_visual: same visibility and fade.
	shadow_twin = visual_scene.instantiate() as SombraCharacterVisual
	shadow_twin.name = "CornerFold"
	shadow_visual.add_child(shadow_twin)
	shadow_twin.drives_material = false
	shadow_twin.set_silhouette(figure_material)
	if shadow_twin.get_art() is AnimatedSprite3D: (shadow_twin.get_art() as AnimatedSprite3D).pause()
	shadow_twin.visible = false
	shadow_visual.visible = false

func _set_render_layers(root: Node, layers: int) -> void:
	for mesh in root.find_children("*", "GeometryInstance3D", true, false):
		(mesh as GeometryInstance3D).layers = layers
	if root is GeometryInstance3D: (root as GeometryInstance3D).layers = layers

func _apply_material_override(root: Node, override_material: Material) -> void:
	if root is MeshInstance3D:
		(root as MeshInstance3D).material_override = override_material
	for child in root.get_children():
		_apply_material_override(child, override_material)

func _build_camera() -> void:
	camera_pivot = Node3D.new()
	camera_pivot.name = "RoomOrbitPivot"
	add_child(camera_pivot)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = 50.0
	camera.near = 0.08
	camera.far = 100
	camera_pivot.add_child(camera)
	_set_room_camera(1)
	camera.make_current()

## FRONT camera (SombraRoom.camera_mode): elevated, facing the BACK wall, sliding sideways with
## the body. Returns [position, look target].
func _front_camera_pose(room: SombraRoom) -> Array:
	var cz := room.get_center_z()
	var target := Vector3(0, 0, cz)
	if is_instance_valid(body): target = body.global_position
	if room.front_camera_close:
		# Close, Shady-Part-of-Me-like framing that follows the body: a slice of the room, with
		# the BACK wall always in view behind the character.
		var x := clampf(target.x * room.front_camera_follow, -6.0, 6.0)
		var z := clampf(target.z + room.front_camera_distance, cz - 2.0, cz + 12.9)
		var look_y := room.front_camera_look_height if room.front_camera_look_height >= 0.0 else 1.3
		var look := Vector3(x * 0.92, look_y, minf(target.z - 3.2, cz + 4.0))
		return [_keep_camera_in_room(Vector3(x, room.front_camera_height, z)), look]
	var fx := clampf(target.x * room.front_camera_follow, -5.0, 5.0)
	var wide_look_y := room.front_camera_look_height if room.front_camera_look_height >= 0.0 else 1.4
	return [_keep_camera_in_room(Vector3(fx, room.front_camera_height, cz + room.front_camera_distance)), Vector3(fx * 0.85, wide_look_y, cz - 3.0)]

func _set_room_camera(room_num: int) -> void:
	var center_z := _room(room_num).get_center_z()
	if _room(room_num).camera_mode == "FRONT":
		var pose := _front_camera_pose(_room(room_num))
		camera_pivot.global_position = Vector3(0, 0, center_z)
		camera.global_position = pose[0]
		camera.look_at(pose[1], Vector3.UP)
		camera_hidden_wall = ""
		_set_room_wall_visibility("")
		return
	var focus := Vector3(0, CAMERA_FOCUS_HEIGHT, center_z)
	var offset := Vector3(sin(cam_angle) * CAMERA_RADIUS, CAMERA_HEIGHT, cos(cam_angle) * CAMERA_RADIUS)
	camera_pivot.global_position = Vector3(0, 0, center_z)
	camera.global_position = _keep_camera_in_room(Vector3(0, 0, center_z) + offset)
	camera.look_at(focus, Vector3.UP)
	camera_hidden_wall = ""
	_set_room_wall_visibility("")

func _update_camera(delta: float) -> void:
	if cinematic_shake > 0.0:
		var t := Time.get_ticks_msec() * 0.001
		camera.h_offset = sin(t * 37.0) * cinematic_shake * 0.6 + sin(t * 91.0) * cinematic_shake * 0.25
		camera.v_offset = sin(t * 43.0 + 1.7) * cinematic_shake * 0.6 + sin(t * 113.0) * cinematic_shake * 0.2
	elif camera.h_offset != 0.0 or camera.v_offset != 0.0:
		camera.h_offset = 0.0
		camera.v_offset = 0.0
	_restore_shadow_camera_hidden()
	if physical_mode and _room().camera_mode == "FRONT":
		var pose := _front_camera_pose(_room())
		camera.global_position = camera.global_position.lerp(pose[0], minf(1.0, delta * 3.0))
		var look := Transform3D(Basis.IDENTITY, camera.global_position).looking_at(pose[1], Vector3.UP).basis
		camera.global_basis = camera.global_basis.orthonormalized().slerp(look, minf(1.0, delta * 4.0))
		_set_room_wall_visibility("")
	elif physical_mode:
		cam_angle = lerp_angle(cam_angle, cam_target, minf(1.0, delta * 5.0))
		var center_z := _room().get_center_z()
		var focus := Vector3(0, CAMERA_FOCUS_HEIGHT, center_z)
		var offset := Vector3(sin(cam_angle) * CAMERA_RADIUS, CAMERA_HEIGHT, cos(cam_angle) * CAMERA_RADIUS)
		var desired := Vector3(0, 0, center_z) + offset
		desired = _keep_camera_in_room(desired)
		camera_pivot.global_position = Vector3(0, 0, center_z)
		camera.global_position = camera.global_position.lerp(desired, minf(1.0, delta * 5.0))
		camera.look_at(focus, Vector3.UP)
		_set_room_wall_visibility(_wall_facing_camera(center_z))
	else:
		_set_room_wall_visibility("")
		_update_shadow_camera(delta)
	# In shadow mode every physical object is hidden (render layers only: collisions, interactions
	# and the shadows those objects cast are untouched). Walls, floor, levers, the light square,
	# the projected crate platforms and the shadow figure stay visible.
	camera.cull_mask = SHADOW_VIEW_CULL_MASK if not physical_mode else 0xFFFFF
	# Final iteration 2: subtitles always sit at the bottom of the screen (SombraText.style_subtitle),
	# in both modes (the hint cards sit at mid-right height, out of their way).
	message.anchor_top = 0.74
	message.anchor_bottom = 0.93

## Shadow mode camera: square-on to the active wall, framing the whole height of the light square
## at a fixed height. It only slides horizontally with the shadow, so jumps never move it.
func _update_shadow_camera(delta: float) -> void:
	# Iteration 8: everything here is a continuous function of the shadow's position, so crossing
	# from one light into a touching one (or around a corner onto the next wall) never snaps the
	# view. Before, the camera's u jumped to the shadow when the wall changed and its height
	# followed the single square under the shadow: a 90-degree whip at corners.
	var heights := _lit_height_range(shadow_u, shadow_y)
	if heights.y > heights.x:
		if shadow_camera_zone.is_empty(): shadow_camera_y = heights
		shadow_camera_zone = {"y_min": heights.x, "y_max": heights.y}
	shadow_camera_y = shadow_camera_y.lerp(Vector2(shadow_camera_zone.get("y_min", 0.0), shadow_camera_zone.get("y_max", 6.0)), minf(1.0, delta * 3.0))
	var y_min: float = shadow_camera_y.x
	var y_max: float = shadow_camera_y.y
	shadow_camera_u = lerpf(shadow_camera_u, shadow_u, minf(1.0, delta * 4.0))
	var inward := _shadow_camera_inward(shadow_camera_u)
	var half_height := (y_max - y_min) * 0.5 + SHADOW_VIEW_MARGIN + SHADOW_VIEW_UI_SPACE * 0.5
	var distance := half_height / tan(deg_to_rad(camera.fov * 0.5))
	var anchor := _u_to_world(shadow_camera_u)
	anchor.y = (y_min + y_max) * 0.5 - SHADOW_VIEW_UI_SPACE * 0.5
	var desired := anchor + inward * distance
	var blend := minf(1.0, delta * 6.0)
	camera.global_position = camera.global_position.lerp(desired, blend)
	var frontal := Basis.looking_at(-inward, Vector3.UP)
	shadow_camera_goal = Transform3D(frontal, desired)
	camera.global_basis = camera.global_basis.orthonormalized().slerp(frontal, blend)

## Width (m of wall) over which the shadow camera turns from one wall to the next at a corner.
const CORNER_CAMERA_BLEND := 3.0
var shadow_camera_y := Vector2(0.0, 6.0)
## Where the shadow camera is heading (the camera eases toward it). Read by tests.
var shadow_camera_goal := Transform3D()

static func _wall_inward(wall: String) -> Vector3:
	if wall == "LEFT": return Vector3.RIGHT
	if wall == "RIGHT": return Vector3.LEFT
	return Vector3.BACK

## Direction from the wall toward the shadow camera at u. Square-on to one wall; when the lit path
## goes on around a corner, it turns gradually across CORNER_CAMERA_BLEND, looking into the corner
## halfway, so the view never jumps from one wall to the other.
func _shadow_camera_inward(u: float) -> Vector3:
	var span := _lit_span(shadow_u, shadow_y)
	for corner in [20.0, 40.0]:
		if absf(u - corner) >= CORNER_CAMERA_BLEND: continue
		if span.x > corner - 0.05 or span.y < corner + 0.05: continue
		var t := smoothstep(corner - CORNER_CAMERA_BLEND, corner + CORNER_CAMERA_BLEND, u)
		var before := _wall_inward(_wall_at(corner - 1.0))
		var after := _wall_inward(_wall_at(corner + 1.0))
		return before.slerp(after, t).normalized()
	return _wall_inward(_wall_at(u))

## Height range (y_min, y_max) of the whole lit path the shadow stands in: every square of the
## continuous span, so walking from one light into a touching one keeps the framing steady.
func _lit_height_range(u: float, feet_y: float) -> Vector2:
	var span := _lit_span(u, feet_y)
	if span.x > span.y:
		var zone := _zone_at(u, feet_y + SHADOW_HEIGHT * 0.5)
		if zone.is_empty(): return Vector2(INF, -INF)
		return Vector2(zone.y_min, zone.y_max)
	var range_y := Vector2(INF, -INF)
	for zone in shadow_zones:
		if float(zone.u_max) < span.x - 0.05 or float(zone.u_min) > span.y + 0.05: continue
		if not _zone_holds_height(zone, feet_y): continue
		range_y = Vector2(minf(range_y.x, zone.y_min), maxf(range_y.y, zone.y_max))
	return range_y

func _rotate_camera_quarter_turn(direction: int) -> void:
	cam_target += float(direction) * PI * 0.5

func _wall_facing_camera(center_z: float) -> String:
	var offset := camera.global_position - Vector3(0, 0, center_z)
	if absf(offset.x) > absf(offset.z):
		return "RIGHT" if offset.x > 0.0 else "LEFT"
	return "BACK" if offset.z < 0.0 else ""

func _set_room_wall_visibility(hidden_wall: String) -> void:
	# A wall shared with another room (divider) is never hidden: the orbit camera never crosses
	# it (see _keep_camera_in_room), so it never stands between the camera and the room.
	if hidden_wall == "BACK" and _room_has_divider(room_index): hidden_wall = ""
	_update_view_occlusion(hidden_wall)
	if hidden_wall == camera_hidden_wall and room_index == camera_hidden_room: return
	for wall in ["LEFT", "BACK", "RIGHT"]:
		for mesh in get_tree().get_nodes_in_group("room_wall_%s" % wall):
			if mesh is GeometryInstance3D:
				# Only the active room's wall hides; the same side of other rooms stays in place.
				(mesh as GeometryInstance3D).visible = not (wall == hidden_wall and _owner_room(mesh) == room_index)
	for mesh in get_tree().get_nodes_in_group("hide_on_side_view"):
		if mesh is GeometryInstance3D:
			(mesh as GeometryInstance3D).visible = hidden_wall != "LEFT" and hidden_wall != "RIGHT"
	camera_hidden_wall = hidden_wall
	camera_hidden_room = room_index

func _owner_room(node: Node3D) -> int:
	if not node.has_meta("owner_room"): node.set_meta("owner_room", _room_index_of(node.global_position.z))
	return int(node.get_meta("owner_room"))

## Keeps the orbit camera on the active room's side of every divider wall (a wall shared by two
## rooms), so that wall can always stay visible.
func _keep_camera_in_room(pos: Vector3) -> Vector3:
	for i in range(rooms.size()):
		if not _room_has_divider(i + 1): continue
		var plane := rooms[i].get_back_z() - 0.25
		if _room().get_center_z() > plane: pos.z = maxf(pos.z, plane + 0.25 + CAMERA_WALL_CLEARANCE)
		else: pos.z = minf(pos.z, plane - 0.25 - CAMERA_WALL_CLEARANCE)
	return pos

## View occlusion: while a wall of the active room is hidden (the camera is behind it), every
## object attached to it or behind it (frames, niches, brackets, pipes, furniture, the next room)
## is hidden too, and shown again as soon as the wall is visible. Visibility only: positions,
## collisions, physics and interactions are untouched.
func _update_view_occlusion(hidden_wall: String) -> void:
	if hidden_wall == "" and occluded_meshes.is_empty(): return
	var room := _room()
	var targets: Array = []
	targets.append_array(occlusion_candidates)
	targets.append_array(projection_root.get_children())
	targets.append_array(silhouette_root.get_children())
	for node in targets:
		var mesh := node as GeometryInstance3D
		if mesh == null or not is_instance_valid(mesh): continue
		var id := mesh.get_instance_id()
		var hide := hidden_wall != "" and _behind_hidden_wall(mesh, hidden_wall, room)
		if hide and not occluded_meshes.has(id) and mesh.visible:
			occluded_meshes[id] = mesh
			mesh.visible = false
		elif not hide and occluded_meshes.has(id):
			mesh.visible = true
			occluded_meshes.erase(id)
	for id in occluded_meshes.keys():
		if not is_instance_valid(occluded_meshes[id]): occluded_meshes.erase(id)

func _behind_hidden_wall(mesh: GeometryInstance3D, hidden_wall: String, room: SombraRoom) -> bool:
	var c := (mesh.global_transform * mesh.get_aabb()).get_center()
	var cz := room.get_center_z()
	if hidden_wall == "BACK": return c.z < room.get_back_z() + OCCLUSION_DEPTH and absf(c.x) < LIMIT + 0.5
	if hidden_wall == "LEFT": return c.x < -LIMIT + OCCLUSION_DEPTH and absf(c.z - cz) < LIMIT + 0.5
	if hidden_wall == "RIGHT": return c.x > LIMIT - OCCLUSION_DEPTH and absf(c.z - cz) < LIMIT + 0.5
	return false

func _restore_shadow_camera_hidden() -> void:
	for item in shadow_camera_hidden:
		var mesh := item.mesh as GeometryInstance3D
		if is_instance_valid(mesh):
			mesh.visible = item.visible
			mesh.material_override = item.material
	shadow_camera_hidden.clear()

func _hide_shadow_occluders(from: Vector3, target: Vector3) -> void:
	var wall := _wall_at(shadow_u)
	var tangent := Vector3.RIGHT if wall == "BACK" else Vector3.BACK
	var seen: Dictionary = {}
	# Sample the visible wall area, so a foreground crate fades even when it only covers part of the frame.
	for horizontal in [-3.0, 0.0, 3.0]:
		for vertical in [-1.0, 0.0, 1.0]:
			_hide_shadow_camera_ray(from, target + tangent * horizontal + Vector3.UP * vertical, seen)

func _hide_shadow_camera_ray(from: Vector3, target: Vector3, seen: Dictionary) -> void:
	var ray_direction := (target - from).normalized()
	var ray_start := from
	for step in range(8):
		var query := PhysicsRayQueryParameters3D.create(ray_start, target)
		query.collision_mask = 1
		if is_instance_valid(body): query.exclude = [body.get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty(): return
		# Stop at the receiver itself; only objects in front of the wall should be faded or hidden.
		if (hit.position as Vector3).distance_to(target) < 0.28: return
		var visuals: Array[GeometryInstance3D] = []
		_collect_blocker_visuals(hit.collider as Node, visuals)
		for mesh in visuals:
			var instance_id := mesh.get_instance_id()
			if mesh.visible and not seen.has(instance_id):
				seen[instance_id] = true
				_hide_shadow_camera_mesh(mesh)
		ray_start = hit.position + ray_direction * 0.08

func _hide_shadow_camera_mesh(mesh: GeometryInstance3D) -> void:
	shadow_camera_hidden.append({"mesh": mesh, "visible": mesh.visible, "material": mesh.material_override})
	if mesh.is_in_group("shadow_fade_occluder") and mesh.material_override is BaseMaterial3D:
		var original := mesh.material_override as BaseMaterial3D
		var key := original.get_instance_id()
		if not faded_materials.has(key):
			var faded := original.duplicate() as BaseMaterial3D
			faded.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			# Works for StandardMaterial3D and the PBR ORMMaterial3D library materials alike.
			faded.albedo_color.a = 0.36
			faded_materials[key] = faded
		mesh.material_override = faded_materials[key]
	else:
		mesh.visible = false

func _collect_blocker_visuals(node: Node, results: Array[GeometryInstance3D]) -> void:
	if node == null: return
	if node.name.ends_with("Collision") and node.get_parent() != null:
		var sibling_name := node.name.trim_suffix("Collision")
		var sibling := node.get_parent().get_node_or_null(sibling_name)
		if sibling is GeometryInstance3D:
			results.append(sibling as GeometryInstance3D)
			return
	if node is GeometryInstance3D:
		results.append(node as GeometryInstance3D)
		return
	for child in node.get_children():
		_collect_blocker_visuals(child, results)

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
	SombraText.style_subtitle(message)
	root.add_child(message)
	# Button prompts are taught by the hints (final script): never shown.
	prompt.visible = false
	var fade := ColorRect.new()
	fade.color = Color(0.02, 0.027, 0.036, 1.0)
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade.modulate.a = 0.0
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.name = "SubtleVignette"
	root.add_child(fade)
	if (not monsters.is_empty() or not red_lights.is_empty()) and ResourceLoader.exists("res://scenes/ui/stealth_meter.tscn"):
		root.add_child((load("res://scenes/ui/stealth_meter.tscn") as PackedScene).instantiate())

func _process(delta: float) -> void:
	if not game_started:
		_update_title_screen(delta)
		return
	if ending:
		_update_ending(delta)
		return
	_idle_character(delta)
	SombraHintTrigger.focus_position = body.global_position if physical_mode else shadow_visual.global_position
	if dying:
		_update_camera(delta)
		return
	if physical_mode and _room().camera_mode != "FRONT":
		if Input.is_action_just_pressed("camera_left"): _rotate_camera_quarter_turn(1)
		if Input.is_action_just_pressed("camera_right"): _rotate_camera_quarter_turn(-1)
	if input_locked:
		message.text = message_queue.update(delta)
		_update_camera(delta)
		return
	if Input.is_action_just_pressed("restart_room") and not ending:
		_restart_room()
	if Input.is_action_just_pressed("shadow_switch"):
		q_started = Time.get_ticks_msec() / 1000.0
		q_hold_done = false
	if Input.is_action_pressed("shadow_switch") and q_started >= 0.0 and not q_hold_done and shadow_deployed:
		if Time.get_ticks_msec() / 1000.0 - q_started >= 0.4:
			_recall_shadow("Your shadow is part of you too.||Great, you caught your own shadow.||Just like at the start...||The best of both worlds.")
			q_hold_done = true
	if Input.is_action_just_released("shadow_switch"):
		if not q_hold_done: _toggle_shadow()
		q_started = -1.0
	if Input.is_action_just_pressed("interact"):
		_interact()
	if projection_dirty:
		_rebuild_projection()
	_update_lever_shadows()
	_sync_silhouettes(delta)
	_update_lever_presence(delta)
	_update_shadow_reveal()
	_update_shadow_preview(delta)
	_check_star_pickup()
	if ending: return
	_update_prompt()
	message.text = message_queue.update(delta)
	if shadow_deployed and not _shadow_fits_in_illumination(shadow_u, shadow_y):
		_recall_shadow("Uh... your shadow ran out of light.||No light... back to you.")
	_update_camera(delta)

var message_timer := 0.0
## Lines on screen (SombraText: translation, random variants, short exchanges line after line).
var message_queue := SombraText.Queue.new()

func _physics_process(delta: float) -> void:
	if not game_started or ending or dying: return
	if physical_mode:
		_update_body(delta)
	_check_hazards()
	# As in the HTML prototype, a deployed shadow keeps its gravity and platform collision even
	# while the body is controlled, so moving a crate from under it lets it fall instead of float.
	if shadow_deployed:
		_update_shadow(delta, not physical_mode)
	if not physical_mode: audio.set_scraping(false)
	else: audio.set_shadow_motion(0.0)

func _update_body(delta: float) -> void:
	push_moved = false
	if hiding_in:
		body.velocity = Vector3.ZERO
		audio.set_scraping(false)
		return
	var input_2d := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if input_locked: input_2d = Vector2.ZERO
	if autopilot_target != null:
		var to: Vector3 = (autopilot_target as Vector3) - body.global_position
		to.y = 0.0
		if to.length() < 0.15: autopilot_target = null
		else:
			var fwd := Vector3(-sin(cam_angle), 0, -cos(cam_angle))
			var rgt := Vector3(cos(cam_angle), 0, -sin(cam_angle))
			var d := to.normalized() * clampf(to.length(), 0.35, 0.75)
			input_2d = Vector2(d.dot(rgt), -d.dot(fwd))
	var forward := Vector3(-sin(cam_angle), 0, -cos(cam_angle))
	var right := Vector3(cos(cam_angle), 0, -sin(cam_angle))
	var direction := right * input_2d.x + forward * -input_2d.y
	if direction.length_squared() > 1.0: direction = direction.normalized()
	var speed := BODY_SPEED
	if direction.length_squared() > 0.002:
		body.rotation.y = atan2(direction.x, direction.z)
		# Pushing slows the body to the object's pace (HTML pushSpeed) so both move together.
		if _try_push(direction, delta): speed = PUSH_SPEED
	body.velocity.x = direction.x * speed
	body.velocity.z = direction.z * speed
	if not body.is_on_floor(): body.velocity.y -= 25.0 * delta
	else: body.velocity.y = 0.0
	body.move_and_slide()
	_body_sounds(delta)
	# The active room follows the body once it is 0.2 m inside another room (the same
	# thresholds the two-room chapter used: z < -14.2 into room two, z > -9.8 back).
	for i in range(rooms.size()):
		if i + 1 != room_index and rooms[i].contains_z(body.global_position.z, 0.2):
			_enter_room(i + 1)
			break
	var room := _room()
	# A side exit (an opening in the LEFT/RIGHT wall): on to a marker in another room, or the end.
	if room.exit_side != "BACK" or not room.exit_to.is_empty():
		if not _side_exit_busy and room.is_past_side_exit(body.global_position - room.global_position):
			if not room.exit_to.is_empty() and room.get_node_or_null(room.exit_to) is Node3D:
				_through_side_exit(room.get_node(room.exit_to) as Node3D)
			elif room.is_final_room and not chapter_complete:
				chapter_complete = true
				_show_message(room.exit_message, 6.0)
				if room.next_sequence != "": _go_to_sequence(room.next_sequence, 1.6)
		return
	if room.is_final_room and body.global_position.z < room.get_back_z() - 0.5 and not chapter_complete:
		chapter_complete = true
		_show_message(room.exit_message, 6.0)
		if room.next_sequence != "": _go_to_sequence(room.next_sequence, 1.6)

var _side_exit_busy := false

## Crossing a room's side opening: a short fade, and the body walks on from `marker` (facing its
## -Z), in whatever room holds it.
func _through_side_exit(marker: Node3D) -> void:
	_side_exit_busy = true
	var state := get_node_or_null("/root/GameState")
	if state: state.flash(Color(0, 0, 0), 0.9)
	await get_tree().create_timer(0.25).timeout
	if not is_inside_tree(): return
	body.global_position = marker.global_position
	var forward := -marker.global_basis.z
	body.rotation.y = atan2(forward.x, forward.z)
	body.velocity = Vector3.ZERO
	autopilot_target = null
	var index := _room_index_of(marker.global_position.z)
	if index != room_index: _enter_room(index)
	_side_exit_busy = false

func _try_push(direction: Vector3, delta: float) -> bool:
	if direction.length_squared() < 0.01: return false
	var query := PhysicsRayQueryParameters3D.create(body.global_position + Vector3.UP * 0.7,
	body.global_position + Vector3.UP * 0.7 + direction.normalized() * 0.85)
	query.exclude = [body.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty(): return false
	var collider: Object = hit.collider
	if not (collider is Node3D and collider.is_in_group("pushable")): return false
	var object := collider as Node3D
	# Final iteration (crate crash): the body pushes only with its feet on the ground, and never the
	# crate it stands on. Standing on a small crate and walking into a bigger one moves the body or
	# the big crate, never the crate under the feet.
	if not body.is_on_floor() or _crate_under_body() == object: return false
	# Push along the contacted face's axis only (the HTML resolves pushes per axis), so crates
	# slide predictably along the floor grid instead of drifting diagonally.
	var normal: Vector3 = hit.normal
	normal.y = 0.0
	if normal.length_squared() < 0.01: return false
	var push_axis := -normal.normalized()
	if absf(push_axis.x) > absf(push_axis.z): push_axis = Vector3(signf(push_axis.x), 0, 0)
	else: push_axis = Vector3(0, 0, signf(push_axis.z))
	if direction.normalized().dot(push_axis) < 0.45: return false
	var movement := push_axis * PUSH_SPEED * delta
	if not _push_destination_clear(object, movement): return true
	object.global_position += movement
	push_moved = true
	# Pushing objects is never heard by the Extractor any more: moving crates to solve a puzzle must
	# not start a chase (iteration 7). Detection is visual only (its sensor, red windows).
	get_tree().call_group("sombra_hint", "notify_event", "push")
	if object.has_method("notify_moved"): object.notify_moved()
	projection_dirty = true
	return true

## The pushable crate the body stands on (null when it stands on anything else).
func _crate_under_body() -> Node3D:
	for i in range(body.get_slide_collision_count()):
		var c := body.get_slide_collision(i)
		if c == null or c.get_normal().y < 0.6: continue
		var other := c.get_collider() as Node3D
		if other and other.is_in_group("pushable"): return other
	return null

func _push_destination_clear(object: Node3D, movement: Vector3) -> bool:
	# Test the whole footprint at the destination, not one center ray, so corners cannot clip
	# through walls, the grate, other crates or lanterns.
	var bounds: AABB = object.get_collision_aabb()
	var size := bounds.size
	var center := bounds.get_center()
	# Keep pushed objects inside their own room (HTML WALL_LIMIT), so they cannot be shoved
	# through a doorway into the connector, where room ownership by z would flip.
	var destination := center + movement
	var room_center_z := _room(_room_index_of(object.global_position.z)).get_center_z()
	var margin_x := LIMIT - size.x * 0.5 - 0.05
	var margin_z := LIMIT - size.z * 0.5 - 0.05
	if absf(destination.x) > margin_x or absf(destination.z - room_center_z) > margin_z: return false
	var shape := BoxShape3D.new()
	shape.size = Vector3(maxf(0.1, size.x - 0.06), maxf(0.1, size.y - 0.16), maxf(0.1, size.z - 0.06))
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, center + movement + Vector3.UP * 0.06)
	query.exclude = [(object as CollisionObject3D).get_rid(), body.get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()

func _update_shadow(delta: float, has_control: bool = true) -> void:
	var horizontal := Input.get_axis("move_left", "move_right") if has_control else 0.0
	shadow_vu = horizontal * 4.0
	# A and D set the side the figure faces; it stays until the next A/D or a new release.
	if absf(horizontal) > 0.1: shadow_view = "right" if horizontal > 0.0 else "left"
	if has_control and Input.is_action_just_pressed("jump") and shadow_grounded:
		shadow_vy = 10.0
		shadow_grounded = false
		_sfx("shadow_jump", -17.0)
	shadow_vy -= 25.0 * delta
	var old_u := shadow_u
	shadow_u += shadow_vu * delta
	shadow_u = clampf(shadow_u, 0.4, 59.6)
	for platform in shadow_platforms:
		if _overlaps_shadow(platform) and shadow_vu != 0.0:
			# Stop against the side it walked into. If it was already level with the silhouette
			# (not beside it), stay put: never jump to the far side of it (iteration 8).
			if old_u + SHADOW_WIDTH * 0.5 <= platform.u_min + 0.02: shadow_u = platform.u_min - SHADOW_WIDTH * 0.5
			elif old_u - SHADOW_WIDTH * 0.5 >= platform.u_max - 0.02: shadow_u = platform.u_max + SHADOW_WIDTH * 0.5
			else: shadow_u = old_u
			shadow_vu = 0.0
	var current_zone := _zone_at(old_u, shadow_y + SHADOW_HEIGHT * 0.5)
	if current_zone.is_empty():
		shadow_u = old_u
		shadow_vu = 0.0
		return
	# Two light squares that touch (for example on two walls meeting at a corner) form one path.
	var span := _lit_span(old_u, shadow_y)
	if span.x > span.y: span = Vector2(current_zone.u_min, current_zone.u_max)
	var safe_u_min: float = span.x + SHADOW_WIDTH * 0.5
	var safe_u_max: float = span.y - SHADOW_WIDTH * 0.5
	if shadow_u < safe_u_min or shadow_u > safe_u_max:
		shadow_u = clampf(shadow_u, safe_u_min, safe_u_max)
		shadow_vu = 0.0
	var was_grounded := shadow_grounded
	var falling_speed := -shadow_vy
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
	var zone_here := _zone_at(shadow_u, shadow_y + SHADOW_HEIGHT * 0.5)
	if zone_here.is_empty(): zone_here = current_zone
	var safe_y_min: float = zone_here.y_min
	var safe_y_max: float = zone_here.y_max - SHADOW_HEIGHT
	if shadow_y < safe_y_min or shadow_y > safe_y_max:
		shadow_y = clampf(shadow_y, safe_y_min, safe_y_max)
		shadow_vy = 0.0
		shadow_grounded = is_equal_approx(shadow_y, safe_y_min)
	if has_control:
		if shadow_grounded and not was_grounded and falling_speed > 4.0: _sfx("shadow_land", -15.0)
		audio.set_shadow_motion(absf(shadow_vu) / 4.0 if shadow_grounded else 0.0)
	# 2D protagonist: side-view run / jump / fall animations for the figure on the wall.
	if shadow_model is SombraCharacterVisual:
		(shadow_model as SombraCharacterVisual).update_wall_motion(shadow_vu, shadow_grounded, shadow_vy, shadow_view)
	_place_shadow_visual()

func _place_shadow_visual() -> void:
	shadow_visual.position = _u_to_world(shadow_u)
	shadow_visual.position.y += shadow_y
	shadow_visual.rotation.y = _wall_rotation(shadow_u)
	var active_wall := _wall_at(shadow_u)
	if active_wall == "BACK": shadow_visual.position.z += 0.07
	elif active_wall == "LEFT": shadow_visual.position.x += 0.07
	else: shadow_visual.position.x -= 0.07
	_place_corner_fold()

## Half the drawn width of the figure (m): within it of a corner, the fold copy is shown.
const CORNER_FOLD_REACH := 0.75
var shadow_twin: SombraCharacterVisual

## Position and yaw of a point at u on a given receiver wall, extended past its ends (the fold copy
## lives on the neighbouring wall's plane, beyond the corner).
func _u_on_wall(u: float, wall: String, offset: float) -> Transform3D:
	var back := _current_back()
	var inset := 0.08 + offset
	if wall == "LEFT": return Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(-LIMIT + inset, 0.0, back + 20.0 - u))
	if wall == "RIGHT": return Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(LIMIT - inset, 0.0, back + u - 40.0))
	return Transform3D(Basis.IDENTITY, Vector3(u - 30.0, 0.0, back + inset))

func _place_corner_fold() -> void:
	if shadow_twin == null: return
	var other := ""
	for corner in [20.0, 40.0]:
		if absf(shadow_u - corner) < CORNER_FOLD_REACH:
			other = _wall_at(corner + 1.0) if shadow_u <= corner else _wall_at(corner - 1.0)
	shadow_twin.visible = other != ""
	if other == "": return
	var xf := _u_on_wall(shadow_u, other, 0.07)
	xf.origin.y += shadow_y
	shadow_twin.global_transform = xf * Transform3D(Basis.from_scale(shadow_model.scale), shadow_model.position)
	shadow_twin.mirror_frame_of(shadow_model as SombraCharacterVisual)

func _overlaps_shadow(platform: Dictionary) -> bool:
	return shadow_u - SHADOW_WIDTH * 0.5 < platform.u_max and shadow_u + SHADOW_WIDTH * 0.5 > platform.u_min and shadow_y < platform.y_max and shadow_y + SHADOW_HEIGHT > platform.y_min

func _current_back() -> float:
	return _room().get_back_z()

func _u_to_world(u: float) -> Vector3:
	return ShadowMath.u_to_world(u, _current_back()).position

func _wall_at(u: float) -> String:
	return "LEFT" if u <= 20 else ("BACK" if u <= 40 else "RIGHT")

func _wall_rotation(u: float) -> float:
	return ShadowMath.u_to_world(u, _current_back()).rotation

func _is_lit(u: float, y: float) -> bool:
	return ShadowMath.is_illuminated(u, y, shadow_zones)

## Tolerance (m) when deciding which lit piece holds a point: two pieces that touch (lights side
## by side, or one wall cut into pieces of different heights) leave float gaps of ~1e-7 between
## them; without it a shadow standing exactly there had no light and froze (iteration 9).
const ZONE_EPSILON := 0.01

func _zone_at(u: float, y: float) -> Dictionary:
	for zone in shadow_zones:
		if u >= zone.u_min - ZONE_EPSILON and u <= zone.u_max + ZONE_EPSILON and y >= zone.y_min and y <= zone.y_max:
			return zone
	return {}

func _shadow_fits_in_illumination(u: float, feet_y: float) -> bool:
	var span := _lit_span(u, feet_y)
	return span.x <= span.y and u - SHADOW_WIDTH * 0.5 >= span.x - 0.001 and u + SHADOW_WIDTH * 0.5 <= span.y + 0.001

## Lit stretch of wall around u for a shadow whose feet are at feet_y: the light square under u,
## grown by every square that touches or overlaps it (two lanterns lighting two walls that meet
## in a corner make one continuous path). Returns Vector2(u_min, u_max); empty (x > y) if unlit.
func _lit_span(u: float, feet_y: float) -> Vector2:
	var span := Vector2(INF, -INF)
	for zone in shadow_zones:
		if _zone_holds_height(zone, feet_y) and u >= zone.u_min - ZONE_EPSILON and u <= zone.u_max + ZONE_EPSILON:
			span = Vector2(minf(span.x, zone.u_min), maxf(span.y, zone.u_max))
	if span.x > span.y: return span
	var grown := true
	while grown:
		grown = false
		for zone in shadow_zones:
			if not _zone_holds_height(zone, feet_y): continue
			# Tolerance: span is a float32 Vector2 while zone bounds are float64, so a strict
			# comparison never settles for values like 43.4 (infinite loop).
			if zone.u_min <= span.y + 0.05 and zone.u_max >= span.x - 0.05 and (zone.u_min < span.x - 0.001 or zone.u_max > span.y + 0.001):
				span = Vector2(minf(span.x, zone.u_min), maxf(span.y, zone.u_max))
				grown = true
	return span

func _zone_holds_height(zone: Dictionary, feet_y: float) -> bool:
	return feet_y >= float(zone.y_min) - 0.001 and feet_y + SHADOW_HEIGHT <= float(zone.y_max) + 0.001

func _rebuild_projection() -> void:
	projection_dirty = false
	# A shadow standing on a crate's silhouette rides along when the body moves that crate.
	var riding := _platform_under_shadow()
	# Where every solid silhouette was before this rebuild: tells which way one moved (bug 4).
	var before: Dictionary = {}
	for platform in shadow_platforms:
		if platform.has("key"): before[platform.key] = platform
	shadow_zones.clear()
	shadow_platforms.clear()
	lever_shadows.clear()
	# Deferred free (final iteration, crate crash hardening): a visual may still be referenced this
	# frame (camera occlusion lists, tweens); it leaves the tree now and is freed at frame end.
	for visual in projection_root.get_children():
		projection_root.remove_child(visual)
		visual.queue_free()
	# Object silhouettes persist between rebuilds and fade in/out instead of popping.
	for entry in silhouettes.values(): entry.target = 0.0
	var back := _current_back()
	for lamp in lamps:
		if not _in_active_room(lamp) or not lamp.lit: continue
		_aim_lamp(lamp)
		var wall: String = lamp.facing
		var square := _lamp_zone(lamp)
		if square.is_empty(): continue
		# Light only exists where it lands on a real wall (iteration 8): the square is cut to the
		# receiver surfaces (no light, and so no shadow, over a doorway or above a wall's top).
		var pieces := _lit_pieces(square)
		for piece in pieces:
			shadow_zones.append(piece)
			_add_zone_visual(piece)
		if wall == "BACK" or wall == "LEFT" or wall == "RIGHT":
			for box in boxes:
				if not box.casts_wall_shadow or not _in_active_room(box): continue
				if box.cast_on_wall != "ANY" and box.cast_on_wall != wall: continue
				var bounds := box.get_collision_aabb()
				# A crate only casts a usable shadow when it actually intercepts the light on its way to
				# the wall: it must lie wholly beyond the lantern and cut the light pyramid.
				if not _box_in_light_path(bounds, lamp, wall, square, back): continue
				var size := bounds.size
				var box_center := bounds.get_center()
				var box_u: float = ShadowMath.wall_u(wall, box_center.x, box_center.z, back)
				var extent := size.x if wall == "BACK" else size.z
				var low := maxf(0.0, bounds.position.y)
				var high := bounds.end.y
				for k in range(pieces.size()):
					var piece: Dictionary = pieces[k]
					if box_u + extent * 0.5 <= piece.u_min or box_u - extent * 0.5 >= piece.u_max or high <= piece.y_min: continue
					var platform := ShadowMath.box_platform(box_u, extent, maxf(low, piece.y_min), minf(high, piece.y_max), piece)
					if platform.u_max > platform.u_min and platform.y_max > platform.y_min:
						platform["id"] = box.get_instance_id()
						platform["key"] = "%d:%d:%d" % [box.get_instance_id(), lamp.get_instance_id(), k]
						# Thin objects (a pipe stand) draw their shadow but never block the figure.
						if box.solid_shadow: shadow_platforms.append(platform)
						_keep_silhouette(platform.key, platform)
						# Final iteration 2: a hanging plank's chains cast their shadow too, from the
						# plank up to the top of the light (drawn only: the figure passes in front).
						_project_chains(box, wall, piece, back, high, k, lamp)
			for lever in levers:
				if lever.projected and _in_active_room(lever) and (lever.projected_wall == "ANY" or lever.projected_wall == wall) and _lands_on_piece(lever, wall, pieces, back):
					_project_lever(lever, lamp, wall, square, back)
	_draw_shadow_spikes(back)
	_carry_riding_shadow(riding)
	_resolve_shadow_overlaps(before)
	_update_shadow_reveal()

func _project_chains(box: Node3D, wall: String, piece: Dictionary, back: float, from_y: float, k: int, lamp: Node) -> void:
	for chain in box.get_children():
		if not (chain is Node3D and String(chain.name).begins_with("Chain")): continue
		var p := (chain as Node3D).global_position
		var u: float = ShadowMath.wall_u(wall, p.x, p.z, back)
		if u < float(piece.u_min) or u > float(piece.u_max): continue
		var top: float = float(piece.y_max)
		if from_y >= top: continue
		var line := {"u_min": u - 0.045, "u_max": u + 0.045, "y_min": maxf(from_y, float(piece.y_min)), "y_max": top, "wall": wall}
		_keep_silhouette("chain:%d:%s:%d:%d" % [box.get_instance_id(), chain.name, lamp.get_instance_id(), k], line)

## Shadow-world spikes (a SombraHazard with affects_shadow and shadow_teeth > 0, standing against a
## receiver wall): drawn on that wall as a row of teeth, in the same ink as every shadow and only
## where light falls. They are not platforms: the shadow falls onto them and is torn off.
func _draw_shadow_spikes(back: float) -> void:
	for hazard in hazards:
		if not hazard.affects_shadow or hazard.shadow_teeth <= 0 or not _in_active_room(hazard): continue
		var wall := _lever_wall(hazard)
		var c := hazard.global_position
		var half: float = (hazard.size.x if wall == "BACK" else hazard.size.z) * 0.5
		var u: float = ShadowMath.wall_u(wall, c.x, c.z, back)
		var rect := {"u_min": u - half, "u_max": u + half, "y_min": c.y, "y_max": c.y + hazard.size.y, "teeth": hazard.shadow_teeth}
		_keep_silhouette("spikes:%d" % hazard.get_instance_id(), rect)

## Distance from a receiver wall along its inward normal.
func _wall_distance(point: Vector3, wall: String, back: float) -> float:
	if wall == "LEFT": return point.x + LIMIT
	if wall == "RIGHT": return LIMIT - point.x
	return point.z - back

## True when a box intercepts the light of `lamp` before it reaches the wall. The light is the
## pyramid from the lantern glass (apex) to the logical square on the wall. The box must be
## wholly beyond the lantern (toward the wall) and overlap the pyramid cross-section, taken at the
## box face closest to the wall where the pyramid is widest over the box depth.
func _box_in_light_path(bounds: AABB, lamp: SombraLantern, wall: String, zone: Dictionary, back: float) -> bool:
	var apex := lamp.global_position + Vector3.UP * SombraLantern.GLASS_HEIGHT
	var lamp_depth := _wall_distance(apex, wall, back)
	var lamp_half := lamp.get_collision_aabb().size.x * 0.5
	# Whole box after the lantern: its far face (toward the lantern) is closer to the wall.
	if _wall_far_side_distance(bounds, wall, back) > lamp_depth - lamp_half: return false
	var near_depth := maxf(0.0, _wall_side_distance(bounds, wall, back))
	var f := clampf(1.0 - near_depth / lamp_depth, 0.0, 1.0)
	var apex_u: float = ShadowMath.wall_u(wall, apex.x, apex.z, back)
	var u_lo: float = apex_u + (float(zone.u_min) - apex_u) * f
	var u_hi: float = apex_u + (float(zone.u_max) - apex_u) * f
	var y_lo: float = apex.y + (float(zone.y_min) - apex.y) * f
	var y_hi: float = apex.y + (float(zone.y_max) - apex.y) * f
	var box_u: float = ShadowMath.wall_u(wall, bounds.get_center().x, bounds.get_center().z, back)
	var extent := bounds.size.x if wall == "BACK" else bounds.size.z
	return box_u + extent * 0.5 > u_lo and box_u - extent * 0.5 < u_hi and bounds.end.y > y_lo and bounds.position.y < y_hi

## Distance from a receiver wall to the face of a box that looks away from it.
func _wall_far_side_distance(bounds: AABB, wall: String, back: float) -> float:
	if wall == "LEFT": return bounds.end.x + LIMIT
	if wall == "RIGHT": return LIMIT - bounds.position.x
	return bounds.end.z - back

## Distance from a receiver wall to the face of a box that looks toward it.
func _wall_side_distance(bounds: AABB, wall: String, back: float) -> float:
	if wall == "LEFT": return bounds.position.x + LIMIT
	if wall == "RIGHT": return LIMIT - bounds.end.x
	return bounds.position.z - back

## The silhouette the deployed shadow stands on: {id, u_min, y_max}, or {} when it stands on
## nothing (or on the floor of the light).
func _platform_under_shadow() -> Dictionary:
	if not shadow_deployed or not shadow_grounded: return {}
	for platform in shadow_platforms:
		if not platform.has("id"): continue
		if absf(shadow_y - float(platform.y_max)) < 0.06 and shadow_u + SHADOW_WIDTH * 0.5 > platform.u_min and shadow_u - SHADOW_WIDTH * 0.5 < platform.u_max:
			return {"id": platform.id, "u_min": platform.u_min, "u_max": platform.u_max, "y_max": platform.y_max}
	return {}

## After a rebuild, moves the shadow by as much as the crate under it moved, so pushing a crate
## carries its shadow passenger (a moving platform for the shadow).
func _carry_riding_shadow(riding: Dictionary) -> void:
	if riding.is_empty() or not shadow_deployed: return
	# One object can cast a silhouette on two walls (a plank in a corner): the shadow rides the one
	# that moved least, never its twin on the other wall (iteration 9).
	var best := {}
	var best_moved := INF
	for platform in shadow_platforms:
		if platform.get("id", -1) != riding.id: continue
		# Use the edge that did not get clipped by the light square to measure the movement.
		var moved: float = float(platform.u_min) - float(riding.u_min)
		if absf(float(platform.u_max) - float(riding.u_max)) < absf(moved): moved = float(platform.u_max) - float(riding.u_max)
		if absf(moved) < absf(best_moved):
			best = platform
			best_moved = moved
	if best.is_empty(): return
	shadow_u += best_moved
	shadow_y = best.y_max
	shadow_vy = 0.0
	shadow_grounded = true
	_place_shadow_visual()

## Iteration 8 — a solid silhouette that ends up over the deployed shadow (the body pushed a crate
## into it, a light came on over it, a column rose into it). Before, the shadow was put on top of
## the silhouette: a jump onto the crate. Now it is a collision between two shadows:
##  B) pushed: the shadow moves out of the way, sideways in the direction the silhouette moved
##     (or up, when it rose from under the feet), if that spot is lit and free;
##  C) a silhouette that did not move (it appeared) makes room on the nearest free side;
##  A) no room (crushed against another silhouette, the end of the light or the light's top):
##     the shadow is not forced through anything; it returns to the body (recall with its fade).
## `before` = solid silhouettes of the previous rebuild by key.
var shadow_crushes := 0

func _resolve_shadow_overlaps(before: Dictionary) -> void:
	if not shadow_deployed: return
	# Never keep a shadow at an invalid position (it would poison every later collision test).
	if not (is_finite(shadow_u) and is_finite(shadow_y)):
		shadow_u = clampf(shadow_camera_u, 0.4, 59.6) if is_finite(shadow_camera_u) else 5.0
		shadow_y = 0.0
		_recall_shadow(tr("You just crushed your shadow. That shouldn't be legal.||Breaking news: YOU CRUSHED YOUR SHADOW."))
		return
	for attempt in range(4):
		var hit := {}
		for platform in shadow_platforms:
			if _overlaps_shadow_deeply(platform, shadow_u, shadow_y):
				hit = platform
				break
		if hit.is_empty():
			_place_shadow_visual()
			return
		var move := _silhouette_motion(hit, before.get(hit.get("key", ""), {}))
		var options: Array[Vector2] = []
		var left := Vector2(float(hit.u_min) - SHADOW_WIDTH * 0.5 - 0.002, shadow_y)
		var right := Vector2(float(hit.u_max) + SHADOW_WIDTH * 0.5 + 0.002, shadow_y)
		var top := Vector2(shadow_u, float(hit.y_max))
		var prev: Dictionary = before.get(hit.get("key", ""), {})
		if move.y > 0.001 and not prev.is_empty() and shadow_y >= float(prev.y_max) - 0.08:
			options = [top]
		elif move.x > 0.001: options = [right]
		elif move.x < -0.001: options = [left]
		else:
			# The nearer side first (typed appends: a ternary of array literals is untyped).
			if absf(left.x - shadow_u) <= absf(right.x - shadow_u): options.append_array([left, right])
			else: options.append_array([right, left])
		var placed := false
		for spot in options:
			if _shadow_spot_free(spot.x, spot.y):
				shadow_u = spot.x
				if spot.y != shadow_y:
					shadow_y = spot.y
					shadow_vy = 0.0
					shadow_grounded = true
				placed = true
				break
		if not placed:
			shadow_crushes += 1
			_recall_shadow("You just crushed your shadow. That shouldn't be legal.||Breaking news: YOU CRUSHED YOUR SHADOW.")
			return
	_place_shadow_visual()

## Overlap of more than a hair (touching edges is not a collision).
func _overlaps_shadow_deeply(platform: Dictionary, u: float, y: float) -> bool:
	var e := 0.004
	return u - SHADOW_WIDTH * 0.5 < float(platform.u_max) - e and u + SHADOW_WIDTH * 0.5 > float(platform.u_min) + e \
		and y < float(platform.y_max) - e and y + SHADOW_HEIGHT > float(platform.y_min) + e

## How a silhouette moved since the last rebuild: x = along the wall, y = its top. An edge cut by
## the end of the light does not move, so the edge that moved most tells the direction.
func _silhouette_motion(now: Dictionary, prev: Dictionary) -> Vector2:
	if prev.is_empty(): return Vector2.ZERO
	var a: float = float(now.u_min) - float(prev.u_min)
	var b: float = float(now.u_max) - float(prev.u_max)
	return Vector2(a if absf(a) > absf(b) else b, float(now.y_max) - float(prev.y_max))

## A place where the whole figure is lit and touches no solid silhouette.
func _shadow_spot_free(u: float, y: float) -> bool:
	if not _shadow_fits_in_illumination(u, y): return false
	for platform in shadow_platforms:
		if _overlaps_shadow_deeply(platform, u, y): return false
	return true

## A lever's silhouette needs real wall under its pivot too (not a doorway).
func _lands_on_piece(lever: SombraLever, wall: String, pieces: Array[Dictionary], back: float) -> bool:
	var pivot := lever.get_pivot_world()
	var u: float = ShadowMath.wall_u(wall, pivot.x, pivot.z, back)
	for piece in pieces:
		if u >= piece.u_min and u <= piece.u_max and pivot.y >= piece.y_min and pivot.y <= piece.y_max: return true
	return false

## Iteration 8 — projectable surfaces. A lantern's square is real light only where it lands on a
## receiver wall: the meshes tagged metadata/receiver_wall whose face lies on the wall plane
## (LeftReceiver, BackReceiver_0, BackLintel...). Doorways, gaps and the space above a wall's top
## are not surfaces: no light square, no shadow there. Rooms without tagged walls keep the whole
## wall (the old behaviour).
var _surface_cache: Dictionary = {}

func _receiver_surfaces(back: float) -> Dictionary:
	var key := snappedf(back, 0.01)
	if _surface_cache.has(key): return _surface_cache[key]
	var by_wall := {}
	for wall in ["LEFT", "BACK", "RIGHT"]:
		var rects: Array[Dictionary] = []
		var start := 0.0 if wall == "LEFT" else (20.0 if wall == "BACK" else 40.0)
		for node in get_tree().get_nodes_in_group("room_wall_%s" % wall):
			var mesh := node as MeshInstance3D
			if mesh == null or mesh.mesh == null or not mesh.has_meta("receiver_wall"): continue
			var box: AABB = mesh.global_transform * mesh.get_aabb()
			var on_plane := false
			var lo := 0.0
			var hi := 0.0
			if wall == "LEFT":
				on_plane = absf(box.end.x + LIMIT) < 0.08
				lo = back + 20.0 - box.end.z
				hi = back + 20.0 - box.position.z
			elif wall == "RIGHT":
				on_plane = absf(box.position.x - LIMIT) < 0.08
				lo = 40.0 + box.position.z - back
				hi = 40.0 + box.end.z - back
			else:
				on_plane = absf(box.end.z - back) < 0.08
				lo = 30.0 + box.position.x
				hi = 30.0 + box.end.x
			if not on_plane: continue
			lo = maxf(lo, start)
			hi = minf(hi, start + 20.0)
			if hi - lo < 0.05 or box.size.y < 0.05: continue
			rects.append({"u_min": lo, "u_max": hi, "y_min": maxf(0.0, box.position.y), "y_max": box.end.y})
		if not rects.is_empty(): by_wall[wall] = _merge_surfaces(rects)
	_surface_cache[key] = by_wall
	return by_wall

## Joins touching pieces of one wall that cover the same heights (two halves of a wall).
func _merge_surfaces(rects: Array[Dictionary]) -> Array[Dictionary]:
	rects.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.u_min < b.u_min)
	var merged: Array[Dictionary] = []
	for r in rects:
		if not merged.is_empty():
			var last: Dictionary = merged[-1]
			if r.u_min <= last.u_max + 0.02 and absf(r.y_min - last.y_min) < 0.02 and absf(r.y_max - last.y_max) < 0.02:
				last.u_max = maxf(last.u_max, r.u_max)
				continue
		merged.append(r.duplicate())
	return merged

## The parts of a lantern's square that land on a receiver surface. Each keeps the lantern, its
## wall and the whole square (the light pyramid for crates and the body).
func _lit_pieces(square: Dictionary) -> Array[Dictionary]:
	var pieces: Array[Dictionary] = []
	var surfaces: Dictionary = _receiver_surfaces(_current_back())
	if not surfaces.has(square.wall):
		var whole := square.duplicate()
		whole["square"] = square
		pieces.append(whole)
		return pieces
	for s in surfaces[square.wall]:
		var lo := maxf(square.u_min, s.u_min)
		var hi := minf(square.u_max, s.u_max)
		var y_lo := maxf(square.y_min, s.y_min)
		var y_hi := minf(square.y_max, s.y_max)
		if hi - lo < 0.05 or y_hi - y_lo < 0.05: continue
		var piece := square.duplicate()
		piece.u_min = lo
		piece.u_max = hi
		piece.y_min = y_lo
		piece.y_max = y_hi
		piece["square"] = square
		pieces.append(piece)
	return pieces

func _add_zone_visual(zone: Dictionary) -> void:
	if wall_wash_material == null: wall_wash_material = _make_wall_wash_material()
	var light_material := wall_wash_material
	for bounds in [[0.0, 20.0], [20.0, 40.0], [40.0, 60.0]]:
		var low: float = maxf(zone.u_min, bounds[0])
		var high: float = minf(zone.u_max, bounds[1])
		if high <= low: continue
		var middle := (low + high) * 0.5
		var wall := _wall_at(middle)
		var dims := Vector3(high - low, zone.y_max - zone.y_min, 0.025)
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

func _make_wall_wash_material() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
	shader_type spatial;
	render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;
	uniform float strength = 0.15;

	void fragment() {
		vec2 edge = min(UV, vec2(1.0) - UV);
		float edge_distance = min(edge.x, edge.y);
		float soft_edge = smoothstep(0.0, 0.19, edge_distance);
		float mottled = sin(UV.x * 61.0 + sin(UV.y * 27.0)) * 0.025;
		vec3 amber = vec3(1.0, 0.62, 0.34) * (0.96 + mottled);
		ALBEDO = amber;
		EMISSION = amber * 0.11;
		ALPHA = soft_edge * strength;
	}
	"""
	var material := ShaderMaterial.new()
	material.shader = shader
	# With real lights the projector square already shows the area; keep only a faint tint.
	if SombraLantern.uses_real_lighting(): material.set_shader_parameter("strength", 0.035)
	return material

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
	if frame_material == null:
		frame_material = _mat(Color(0.56, 0.43, 0.28, 0.055), 0.85, 0.0, Color(0.012, 0.006, 0.002))
		frame_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		frame_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		frame_material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var edge_material := frame_material
	for side in [-1.0, 1.0]:
		_add_frame_bar(frame, Vector3(side * width * 0.5, 0, 0), Vector3(0.018, height + 0.018, 0.025), edge_material)
		_add_frame_bar(frame, Vector3(0, side * height * 0.5, 0), Vector3(width + 0.018, 0.018, 0.025), edge_material)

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
	var dimensions := Vector2(span, platform.y_max - platform.y_min)
	var mesh := MeshInstance3D.new()
	var shape := QuadMesh.new()
	shape.size = dimensions
	mesh.mesh = shape
	if platform_material == null: platform_material = _make_platform_material()
	mesh.material_override = platform_material
	mesh.set_instance_shader_parameter("size_m", dimensions)
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mapped: Dictionary = ShadowMath.u_to_world(center_u, _current_back())
	mesh.position = mapped.position
	mesh.position.y = (platform.y_min + platform.y_max) * 0.5
	mesh.rotation.y = mapped.rotation
	if wall == "BACK": mesh.position.z += 0.05
	elif wall == "LEFT": mesh.position.x += 0.05
	else: mesh.position.x -= 0.05
	mesh.name = "BoxShadowPlatform"
	projection_root.add_child(mesh, true)

func _make_platform_material() -> ShaderMaterial:
	# Crate, column and lever silhouettes: the same shader and color as the controllable figure,
	# revealed only inside lit areas (see _update_shadow_reveal). Drawn above the light wash.
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/shadow_silhouette.gdshader")
	material.render_priority = 1
	return material

## The square a lantern paints on its wall (computed also while its light fades out), or {}.
## Carries the lantern and the wall so the light path can be checked later.
func _lamp_zone(lamp: SombraLantern) -> Dictionary:
	var back := _current_back()
	var wall: String = lamp.facing
	var center: float = ShadowMath.wall_u(wall, lamp.global_position.x, lamp.global_position.z, back)
	var zone: Dictionary = ShadowMath.zone(center, lamp.light_size * 0.5, lamp.light_size, lamp.light_size)
	# The square is real light on one wall: the part past a corner never reaches the next wall.
	var wall_start := 0.0 if wall == "LEFT" else (20.0 if wall == "BACK" else 40.0)
	zone.u_min = maxf(zone.u_min, wall_start)
	zone.u_max = minf(zone.u_max, wall_start + 20.0)
	if zone.u_max - zone.u_min < 0.05: return {}
	zone["lamp"] = lamp
	zone["wall"] = wall
	return zone

## Feeds every lantern square of the active room to the shadow materials WITH its current light
## (SombraLantern.get_glow): shadows fade in exactly as the light comes up, and out as it dies.
func _update_shadow_reveal() -> void:
	var rects: Array[Vector4] = []
	var strengths: Array[float] = []
	for lamp in lamps:
		if rects.size() >= 16 or not _in_active_room(lamp): continue
		var glow := lamp.get_glow()
		if glow <= 0.001: continue
		var square := _lamp_zone(lamp)
		if square.is_empty(): continue
		for zone in _lit_pieces(square):
			if rects.size() >= 16: break
			rects.append(Vector4(zone.u_min, zone.u_max, zone.y_min, zone.y_max))
			strengths.append(glow)
	var count := rects.size()
	while rects.size() < 16: rects.append(Vector4.ZERO)
	while strengths.size() < 16: strengths.append(0.0)
	if platform_material == null: platform_material = _make_platform_material()
	for material in [platform_material, figure_material, preview_material]:
		if material == null: continue
		material.set_shader_parameter("back_z", _current_back())
		material.set_shader_parameter("zones", rects)
		material.set_shader_parameter("zone_strength", strengths)
		material.set_shader_parameter("zone_count", count)
	# Drawings on the walls (SombraWallInk) appear only where the light falls, like the shadows.
	for ink in get_tree().get_nodes_in_group("sombra_wall_ink"):
		var visible_here := _in_active_room(ink as Node3D)
		ink.set_light(_current_back(), rects, strengths, count if visible_here else 0)

## Object silhouettes (crates, columns, stands) are persistent, keyed by object and lantern. When
## an object enters a light path its silhouette grows in; when it leaves, it fades out where it was.
var silhouettes: Dictionary = {}
var silhouette_root: Node3D
const SILHOUETTE_FADE_TIME := 0.3

func _keep_silhouette(key: String, platform: Dictionary) -> void:
	if not silhouettes.has(key):
		var mesh := MeshInstance3D.new()
		mesh.mesh = QuadMesh.new()
		if platform_material == null: platform_material = _make_platform_material()
		mesh.material_override = platform_material
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.name = "BoxShadowPlatform"
		mesh.set_instance_shader_parameter("presence", 0.0)
		silhouette_root.add_child(mesh, true)
		silhouettes[key] = {"node": mesh, "presence": 0.0, "target": 1.0, "platform": platform}
	var entry: Dictionary = silhouettes[key]
	entry.platform = platform
	entry.target = 1.0
	(entry.node as MeshInstance3D).set_instance_shader_parameter("teeth", float(platform.get("teeth", 0)))
	_place_platform_quad(entry.node, platform)

func _place_platform_quad(mesh: MeshInstance3D, platform: Dictionary) -> void:
	var span: float = platform.u_max - platform.u_min
	var center_u: float = (platform.u_min + platform.u_max) * 0.5
	var wall := _wall_at(center_u)
	var dimensions := Vector2(span, platform.y_max - platform.y_min)
	(mesh.mesh as QuadMesh).size = dimensions
	mesh.set_instance_shader_parameter("size_m", dimensions)
	var mapped: Dictionary = ShadowMath.u_to_world(center_u, _current_back())
	mesh.position = mapped.position
	mesh.position.y = (platform.y_min + platform.y_max) * 0.5
	mesh.rotation = Vector3(0, mapped.rotation, 0)
	if wall == "BACK": mesh.position.z += 0.05
	elif wall == "LEFT": mesh.position.x += 0.05
	else: mesh.position.x -= 0.05

func _sync_silhouettes(delta: float) -> void:
	for key in silhouettes.keys():
		var entry: Dictionary = silhouettes[key]
		entry.presence = move_toward(entry.presence, entry.target, delta / SILHOUETTE_FADE_TIME)
		var mesh: MeshInstance3D = entry.node
		if not is_instance_valid(mesh):
			silhouettes.erase(key)
			continue
		mesh.set_instance_shader_parameter("presence", entry.presence)
		if entry.presence <= 0.0 and entry.target <= 0.0:
			mesh.queue_free()
			silhouettes.erase(key)

func _clear_silhouettes() -> void:
	for entry in silhouettes.values():
		if is_instance_valid(entry.node): entry.node.queue_free()
	silhouettes.clear()

func _toggle_shadow() -> void:
	if physical_mode:
		if shadow_deployed:
			if _shadow_fits_in_illumination(shadow_u, shadow_y):
				physical_mode = false
				shadow_camera_u = shadow_u
				shadow_camera_zone = {}
				_stop_body()
				_sfx("shadow_enter", -9.0)
				_show_message("Back into the dark.||I think this works better...||Little shadow, we're back.", 2.5)
			else:
				_recall_shadow("No light, no shadow, little one.")
			return
		if not _room().shadow_allowed:
			_show_message(_room().no_shadow_message, 2.6)
			return
		var candidate := _nearest_lit_wall_u(body.global_position)
		if candidate < 0.0:
			if release_relay_only: _show_message(relay_light_message, 3.0)
			elif release_blocked_by_room: _show_message(_room().blocked_release_message, 3.0)
			elif release_outside_beam: _show_message("You do know the shadow only appears when you're between the lantern and the wall, right?||Step into the beam of light to get a shadow.", 2.6)
			else: _show_message("Hmm... I don't see a lit wall to cast your shadow on...||You need a lit wall, little one.", 2.0)
			return
		# The silhouette is born on the wall at the body's height: if a crate (or any solid caster)
		# already throws its shadow there, the spot is occupied. Never stand it on top of the crate.
		if _release_spot_occupied(candidate):
			_show_message("Another shadow beat you to that spot...||Find a place where your shadow fits.", 2.6)
			_sfx("shadow_recall", -18.0)
			return
		shadow_u = candidate
		shadow_view = _view_from_body(candidate)
		shadow_y = 0.25
		shadow_vu = 0.0
		shadow_vy = 0.0
		shadow_grounded = false
		shadow_deployed = true
		physical_mode = false
		shadow_camera_u = shadow_u
		shadow_camera_zone = {}
		_stop_body()
		_resolve_shadow_overlaps({})
		_place_shadow_visual()
		_fade_figure(true)
		_sfx("shadow_enter", -9.0)
		_show_message("Shadow, I choose you.||Looks like your shadow wants to go another way.||I like your shadow better.", 2.5)
	else:
		physical_mode = true
		_sfx("shadow_exit", -12.0)
		_show_message("Your shadow stays still... How obedient.||Are you going to leave it there?||I guess you have a reason to leave your shadow there.", 1.8)

## Persistent orientation of the shadow figure (iteration 8): "down" = seen from the front,
## "up" = from the back, "left"/"right" = side. Set when the shadow is released, from where the
## body faces; then only A/D change it (W, S, jumping and stopping never do). Kept while the
## shadow stays on the walls (also around corners); cleared when it returns to the body.
var shadow_view := ""

## The orientation a shadow released at u takes from the body: facing the wall -> front,
## back to the wall -> back, otherwise the side it faces along the wall.
func _view_from_body(u: float) -> String:
	var wall := _wall_at(u)
	var yaw := body.rotation.y
	var facing := Vector3(sin(yaw), 0.0, cos(yaw))
	var inward := _wall_inward(wall)
	var toward_wall := facing.dot(-inward)
	if toward_wall > 0.7071: return "down"
	if toward_wall < -0.7071: return "up"
	var along := Vector3(1, 0, 0) if wall == "BACK" else (Vector3(0, 0, -1) if wall == "LEFT" else Vector3(0, 0, 1))
	return "right" if facing.dot(along) >= 0.0 else "left"

func _stop_body() -> void:
	# Leaving the body mid-stride would keep its walk wobble playing while it stands still.
	body.velocity = Vector3.ZERO

## True when the shadow's release rectangle (feet on the floor of the light square) overlaps a
## solid projected silhouette such as a crate's.
func _release_spot_occupied(u: float) -> bool:
	for platform in shadow_platforms:
		if u - SHADOW_WIDTH * 0.5 < platform.u_max - 0.02 and u + SHADOW_WIDTH * 0.5 > platform.u_min + 0.02 \
				and platform.y_min < SHADOW_HEIGHT + 0.25 and platform.y_max > 0.02:
			return true
	return false

## Set by _nearest_lit_wall_u when a lit wall was found but the room forbids releasing there.
var release_blocked_by_room := false
## Set when a lit wall faces the body but the body is not inside that lantern's beam.
var release_outside_beam := false
## Set when the body stands in a relay light (SombraLantern.allow_release off).
var release_relay_only := false

func _nearest_lit_wall_u(pos: Vector3) -> float:
	release_blocked_by_room = false
	release_outside_beam = false
	release_relay_only = false
	var candidates: Array[Dictionary] = [
		{"u": ShadowMath.wall_u("LEFT", pos.x, pos.z, _current_back()), "distance": absf(pos.x + LIMIT)},
		{"u": ShadowMath.wall_u("BACK", pos.x, pos.z, _current_back()), "distance": absf(pos.z - _current_back())},
		{"u": ShadowMath.wall_u("RIGHT", pos.x, pos.z, _current_back()), "distance": absf(pos.x - LIMIT)}
	]
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.distance < b.distance)
	for candidate in candidates:
		# Like the HTML, the body's projection only needs to fall inside the lit area; the shadow
		# is then nudged inward so its full width fits, instead of refusing near the square's edge.
		for zone in shadow_zones:
			var u: float = candidate.u
			if u >= zone.u_min and u <= zone.u_max and pos.y + 0.75 >= zone.y_min and pos.y + 0.75 <= zone.y_max:
				# Light -> body -> wall: the body casts on this wall only from inside the lantern's
				# beam, between the lantern and the wall (never from behind or beside the lantern).
				var lamp: SombraLantern = zone.get("lamp")
				var body_box := AABB(pos + Vector3(-0.38, 0.0, -0.38), Vector3(0.76, 1.45, 0.76))
				if lamp and not _box_in_light_path(body_box, lamp, zone.wall, zone.get("square", zone), _current_back()):
					release_outside_beam = true
					continue
				# A relay light: the shadow can only reach it from another light, never be released in it.
				if lamp and not lamp.allow_release:
					release_relay_only = true
					continue
				# Per-room projection route: a forbidden wall is skipped (the next lit wall may work).
				if not _room().allows_release(_wall_at(u)):
					release_blocked_by_room = true
					continue
				return clampf(u, zone.u_min + SHADOW_WIDTH * 0.5, zone.u_max - SHADOW_WIDTH * 0.5)
	return -1.0

## While the body is controlled, its shadow is already drawn where it falls (only when the body
## stands in a lantern's beam): the player sees where Q will put it. Dimmed if that spot is taken.
var preview_visual: Node3D
var preview_material: ShaderMaterial
var _preview_alpha := 0.0

func _update_shadow_preview(delta: float) -> void:
	if preview_visual == null: _build_shadow_preview()
	var target := 0.0
	if physical_mode and not shadow_deployed and hiding_in == null and not dying and _room().shadow_allowed:
		var u := _nearest_lit_wall_u(body.global_position)
		if u >= 0.0:
			target = 0.35 if _release_spot_occupied(u) else 0.85
			_place_figure_on_wall(preview_visual, u, maxf(0.0, body.global_position.y - _room().global_position.y), 0.065)
			(preview_visual.get_child(0) as SombraCharacterVisual).update_wall_motion(0.0, true, 0.0, _view_from_body(u))
	_preview_alpha = move_toward(_preview_alpha, target, delta * 4.0)
	preview_material.set_shader_parameter("fade", _preview_alpha)
	preview_visual.visible = _preview_alpha > 0.01

func _build_shadow_preview() -> void:
	preview_visual = Node3D.new()
	preview_visual.name = "ShadowPreview"
	add_child(preview_visual)
	var silhouette := (load("res://scenes/characters/protagonist_visual.tscn") as PackedScene).instantiate() as SombraCharacterVisual
	preview_visual.add_child(silhouette)
	silhouette.scale = Vector3(0.85, 0.85, 0.04)
	silhouette.position.y = 0.02
	preview_material = ShaderMaterial.new()
	preview_material.shader = load("res://shaders/shadow_silhouette.gdshader")
	preview_material.render_priority = 2
	preview_material.set_shader_parameter("fade", 0.0)
	silhouette.set_silhouette(preview_material)
	preview_visual.visible = false

## Puts a figure flat on the active room's receiver wall at (u, feet y).
func _place_figure_on_wall(node: Node3D, u: float, y: float, offset: float) -> void:
	node.position = _u_to_world(u)
	node.position.y += y
	node.rotation.y = _wall_rotation(u)
	var wall := _wall_at(u)
	if wall == "BACK": node.position.z += offset
	elif wall == "LEFT": node.position.x += offset
	else: node.position.x -= offset

func _recall_shadow(text: String) -> void:
	shadow_deployed = false
	shadow_view = ""
	physical_mode = true
	_fade_figure(false)
	shadow_vu = 0.0
	shadow_vy = 0.0
	_sfx("shadow_recall", -10.0)
	_show_message(text, 2.6)

## The figure dissolves (or condenses) instead of popping in and out.
func _fade_figure(show: bool) -> void:
	if _figure_tween and _figure_tween.is_valid(): _figure_tween.kill()
	if figure_material == null:
		shadow_visual.visible = show
		return
	if show:
		shadow_visual.visible = true
		figure_material.set_shader_parameter("fade", 0.0)
		_figure_tween = create_tween()
		_figure_tween.tween_method(func(v: float) -> void: figure_material.set_shader_parameter("fade", v), 0.0, 1.0, 0.25)
	else:
		_figure_tween = create_tween()
		_figure_tween.tween_method(func(v: float) -> void: figure_material.set_shader_parameter("fade", v), 1.0, 0.0, 0.3)
		_figure_tween.tween_callback(func() -> void: if not shadow_deployed: shadow_visual.visible = false)

func _interact() -> void:
	if not physical_mode:
		var lever := _lever_in_reach()
		if lever: lever.activate()
		return
	if hiding_in:
		_leave_hiding()
		return
	var usable := _interactable_in_reach()
	if usable:
		var reply: String = usable.interact()
		if reply != "": _show_message(reply, 3.0)
		return
	var spot := _hide_spot_in_reach()
	var nearest := _nearest_interactive_lamp()
	if spot and (nearest == null or body.global_position.distance_to(spot.global_position) < body.global_position.distance_to(nearest.global_position)):
		_enter_hiding(spot)
		return
	if nearest == null: return
	if nearest.interaction == SombraLantern.Interaction.TOGGLE:
		nearest.toggle()
		_show_message("You lit the lantern. Now what?" if nearest.lit else "You put out the lantern... You'd better have a good plan.", 2.0)
		_sfx("lantern_on" if nearest.lit else "lantern_off", -5.0, nearest.global_position)
	elif not nearest.lit:
		nearest.lit = true
		_show_message("You lit the lantern. Can it turn?", 2.5)
		_sfx("lantern_on", -5.0, nearest.global_position)
	else:
		nearest.rotate_facing()
		_show_message("Side to side...||We turned it a bit.", 1.8)
		_sfx("lantern_rotate", -7.0, nearest.global_position)
	_aim_lamp(nearest)
	projection_dirty = true

## Generic interactables (group "sombra_interactable": can_interact / interact / prompt_text),
## e.g. the star socket of the final core.
func _interactable_in_reach() -> Node:
	for node in get_tree().get_nodes_in_group("sombra_interactable"):
		if node.can_interact(body.global_position): return node
	return null

## Only the active room's monster acts and is shown: each room has its own instance of the same
## Extractor, so it is never in two places at once.
func _activate_room_monsters() -> void:
	for monster in monsters:
		if monster.scripted: continue
		var here := _monster_room(monster) == room_index
		monster.active = here
		monster.visible = here
	# Red detection lights of other rooms rest (no processing, not drawn).
	for red in red_lights:
		var here := _monster_room(red) == room_index
		red.visible = here
		red.in_active_room = here
		if not here: red.exposure = 0.0

## A monster belongs to the SombraRoom that contains it in the scene tree (it may wait outside
## the room's 20x20 area, e.g. behind a breach in the back wall); else to the nearest room.
func _monster_room(monster: Node3D) -> int:
	var node: Node = monster.get_parent()
	while node != null:
		if node is SombraRoom: return rooms.find(node) + 1
		node = node.get_parent()
	return _room_index_of(monster.global_position.z)

func _hide_spot_in_reach() -> SombraHideSpot:
	for spot in hide_spots:
		if _in_active_room(spot) and spot.is_in_reach(body.global_position): return spot
	return null

func _enter_hiding(spot: SombraHideSpot) -> void:
	if shadow_deployed: _recall_shadow("Leaving your shadow outside? Take responsibility. Your shadow comes back to you.||You left your shadow alone. It came back to you; feel bad about what you did.")
	hiding_in = spot
	spot.set_occupied(true)
	body.velocity = Vector3.ZERO
	body.set_meta("hidden", true)
	body.global_position = Vector3(spot.global_position.x, body.global_position.y, spot.global_position.z)
	if character_model: character_model.visible = false
	_sfx("hide_in", -6.0, spot.global_position)
	get_tree().call_group("sombra_hint", "notify_event", "hide")
	_show_message("DON'T BREATHE.", 2.0)

func _leave_hiding() -> void:
	if hiding_in == null: return
	var spot := hiding_in
	hiding_in = null
	spot.set_occupied(false)
	body.set_meta("hidden", false)
	var out := spot.get_exit_position()
	body.global_position = Vector3(out.x, body.global_position.y, out.z)
	if character_model: character_model.visible = true
	_sfx("hide_out", -6.0, spot.global_position)

## Deadly volumes: the body (and the controlled shadow, for hazards that affect it) restart the room.
func _check_hazards() -> void:
	# A fall into a pit (off a bridge, an edge, a hanging plank): below the room's floor there is
	# nothing to stand on, so the body dies instead of wandering under the level.
	if not dying and not ending and hiding_in == null and body.global_position.y < _room(room_index).global_position.y - fall_death_depth:
		_die(fall_death_message, Color(0.2, 0.2, 0.25))
		return
	if hazards.is_empty() or hiding_in: return
	for hazard in hazards:
		if not hazard.is_active() or not _in_active_room(hazard): continue
		if hazard.affects_body and hazard.contains_point(body.global_position + Vector3.UP * 0.4):
			_die(hazard.death_message, Color(0.9, 0.6, 0.35))
			return
		if hazard.affects_shadow and shadow_deployed and hazard.contains_point(shadow_visual.global_position + Vector3.UP * SHADOW_HEIGHT * 0.5, 0.15):
			_recall_shadow("Try not to play with scissors.||You didn't have to fall there...||Measure your jump better. I don't want that to happen again.")
			return

## Called by SombraMonster (group "sombra_game") when it reaches the body.
func on_player_caught(by: Node) -> void:
	if by is SombraRedLight:
		_die("I don't think that's a good sign...", Color(0.55, 0.05, 0.03))
		return
	_die("The machine didn't even leave your shadow...||The machine even licked its fingers.||The machine enjoyed how slow you were...", Color(0.55, 0.05, 0.03))

func _die(text: String, color: Color) -> void:
	if dying or ending: return
	dying = true
	if shadow_deployed: _recall_shadow("")
	body.velocity = Vector3.ZERO
	audio.set_scraping(false)
	_sfx("death_sting", -4.0)
	var game := get_node_or_null("/root/GameState")
	if game: game.flash(color, 1.2)
	_show_message(text, 3.5)
	await get_tree().create_timer(0.7).timeout
	if not is_inside_tree(): return
	_restart_room()
	_show_message(text, 3.0)
	dying = false

func _go_to_sequence(id: String, delay: float) -> void:
	var game := get_node_or_null("/root/GameState")
	if game == null: return
	await get_tree().create_timer(delay).timeout
	if is_inside_tree(): game.go_to(id)

func _nearest_interactive_lamp() -> SombraLantern:
	var nearest: SombraLantern = null
	var best := 2.2
	for lamp in lamps:
		if lamp.interaction == SombraLantern.Interaction.NONE or not _in_active_room(lamp): continue
		var distance := body.global_position.distance_to(lamp.global_position)
		if distance < best:
			best = distance
			nearest = lamp
	return nearest

## The lever the deployed, lit shadow can currently pull, or null. A lever is reached when the
## shadow's center is within its reach of the lever origin, measured on the lever's wall.
func _lever_in_reach() -> SombraLever:
	if not shadow_deployed: return null
	var shadow_center_y := shadow_y + SHADOW_HEIGHT * 0.5
	if not _is_lit(shadow_u, shadow_center_y): return null
	for entry in lever_shadows:
		var shadow_lever: SombraLever = entry.lever
		if shadow_lever.needs_footing and not shadow_grounded: continue
		if absf(shadow_u - float(entry.u)) < shadow_lever.reach_along_wall and absf(shadow_center_y - float(entry.y)) < shadow_lever.reach_vertical:
			return shadow_lever
	for lever in levers:
		if lever.projected or not _in_active_room(lever): continue
		var pos := lever.global_position
		var lever_u := ShadowMath.wall_u(_lever_wall(lever), pos.x, pos.z, _current_back())
		if absf(shadow_u - lever_u) < lever.reach_along_wall and absf(shadow_center_y - pos.y) < lever.reach_vertical:
			return lever
	return null

func _on_lever_activated(_active: bool, lever: SombraLever) -> void:
	projection_dirty = true
	if lever.activation_message != "": _show_message(lever.activation_message, 3.0)
	_sfx("lever_pull", -4.0, lever.global_position)

## Pillar lever: when a lantern's light reaches it, its silhouette (housing and handle) lands on
## the lit wall exactly like a crate's (orthographic, 1:1), and that silhouette is what the shadow
## reaches and pulls. The handle follows the physical lever every frame.
func _project_lever(lever: SombraLever, lamp: SombraLantern, wall: String, zone: Dictionary, back: float) -> void:
	for existing in lever_shadows:
		if existing.lever == lever: return
	if not _box_in_light_path(lever.get_shadow_bounds(), lamp, wall, zone, back): return
	var pivot := lever.get_pivot_world()
	var u: float = ShadowMath.wall_u(wall, pivot.x, pivot.z, back)
	if u < zone.u_min or u > zone.u_max or pivot.y < zone.y_min or pivot.y > zone.y_max: return
	var entry := {"lever": lever, "wall": wall, "u": u, "y": pivot.y}
	var housing := lever.get_node_or_null("LeverHousing") as VisualInstance3D
	if housing:
		var b := housing.global_transform * housing.get_aabb()
		var c := b.get_center()
		var width := b.size.x if wall == "BACK" else b.size.z
		entry["housing"] = _add_shadow_quad(Vector2(ShadowMath.wall_u(wall, c.x, c.z, back), c.y), Vector2(width, b.size.y), 0.0)
	entry["handle"] = _add_shadow_quad(Vector2(u, pivot.y), Vector2(0.6, 0.085), 0.0)
	entry["knob"] = _add_shadow_quad(Vector2(u, pivot.y), Vector2(0.16, 0.2), 0.0)
	lever_shadows.append(entry)
	_place_lever_shadow(entry)

func _place_lever_shadow(entry: Dictionary) -> void:
	var lever: SombraLever = entry.lever
	var back := _current_back()
	var wall: String = entry.wall
	var pivot := lever.get_pivot_world()
	var tip := lever.get_handle_tip_world()
	var a := Vector2(ShadowMath.wall_u(wall, pivot.x, pivot.z, back), pivot.y)
	var b := Vector2(ShadowMath.wall_u(wall, tip.x, tip.z, back), tip.y)
	entry.u = a.x
	entry.y = a.y
	var d := b - a
	var handle: MeshInstance3D = entry.handle
	var size := Vector2(maxf(0.05, d.length()), 0.085)
	(handle.mesh as QuadMesh).size = size
	handle.set_instance_shader_parameter("size_m", size)
	_place_on_wall(handle, (a + b) * 0.5, atan2(d.y, d.x))
	_place_on_wall(entry.knob, b, 0.0)

func _update_lever_shadows() -> void:
	for entry in lever_shadows:
		if is_instance_valid(entry.get("handle")): _place_lever_shadow(entry)

## A soft shadow quad on the active room's wall at (u, y), rotated by `angle` in the wall plane.
func _add_shadow_quad(at: Vector2, size: Vector2, angle: float) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var shape := QuadMesh.new()
	shape.size = size
	mesh.mesh = shape
	if platform_material == null: platform_material = _make_platform_material()
	mesh.material_override = platform_material
	mesh.set_instance_shader_parameter("size_m", size)
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.name = "LeverShadow"
	mesh.set_instance_shader_parameter("presence", 0.0)
	projection_root.add_child(mesh, true)
	_place_on_wall(mesh, at, angle)
	return mesh

func _place_on_wall(mesh: Node3D, at: Vector2, angle: float) -> void:
	var mapped: Dictionary = ShadowMath.u_to_world(at.x, _current_back())
	mesh.position = mapped.position
	mesh.position.y = at.y
	mesh.rotation = Vector3(0.0, mapped.rotation, angle)
	var wall := _wall_at(at.x)
	if wall == "BACK": mesh.position.z += 0.05
	elif wall == "LEFT": mesh.position.x += 0.05
	else: mesh.position.x -= 0.05

func _on_plate_changed(pressed: bool, plate: SombraPressurePlate) -> void:
	projection_dirty = true
	_sfx("plate_press" if pressed else "plate_release", -6.0, plate.global_position)

func _on_column_move_started(active: bool, column: SombraLiftColumn) -> void:
	_sfx("column_grind", -3.0, column.global_position + Vector3.UP * 3.0)
	if active and physical_mode and column.move_message != "": _show_message(column.move_message, 2.2)

## The body picks up the star fragment by walking into it: the demo ends.
func _check_star_pickup() -> void:
	if ending or not physical_mode: return
	for star in stars:
		if star.is_collected or not _in_active_room(star): continue
		var p := star.get_pickup_point()
		var flat := Vector2(body.global_position.x - p.x, body.global_position.z - p.z).length()
		if flat < star.pickup_radius and absf(body.global_position.y + 0.7 - p.y) < 1.6:
			_collect_star(star)
			return

var ending_star: SombraStarFragment

func _collect_star(star: SombraStarFragment) -> void:
	ending = true
	ending_star = star
	chapter_complete = true
	body.velocity = Vector3.ZERO
	if shadow_deployed:
		shadow_deployed = false
		shadow_visual.visible = false
	prompt.text = ""
	message_queue.clear()
	message.text = ""
	audio.set_scraping(false)
	audio.set_shadow_motion(0.0)
	_sfx("star_collect", -3.0)
	audio.ambience_to(-32.0, 5.0)
	var hum: Node = star_hums.get(star.get_instance_id())
	if hum: create_tween().tween_property(hum, "volume_db", -60.0, 2.0)
	var game := get_node_or_null("/root/GameState")
	var id := star.fragment_id if star.fragment_id != "" else fragment_id
	if id != "" and game:
		# Full game: the fragment is stored and the player returns to the underground world.
		game.collect_fragment(id)
		var spawn_id := star.return_spawn_id if star.return_spawn_id != "" else fragment_return_spawn
		if spawn_id != "": game.hub_spawn = spawn_id
		star.collected.connect(_show_fragment_card.bind(star), CONNECT_ONE_SHOT)
	else:
		star.collected.connect(_show_ending, CONNECT_ONE_SHOT)
	star.collect()

## Fragment obtained inside an installation: a short card, then back to the underground world.
func _show_fragment_card(star: SombraStarFragment) -> void:
	var game := get_node_or_null("/root/GameState")
	var count: int = game.fragment_count() if game else 1
	ending_layer = CanvasLayer.new()
	ending_layer.layer = 6
	add_child(ending_layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ending_layer.add_child(root)
	var line := "It's as if the fragment were calling your name..." if count < 2 else "The fragment seems to be looking for the door. Let's go."
	var title := _title_label(tr("FRAGMENT %d OF 2") % count, 40, 14, Color(0.95, 0.86, 0.62), 0.42, 0.52)
	var sub := _title_label(line, 20, 2, Color(0.86, 0.8, 0.68), 0.53, 0.6)
	for label in [title, sub]:
		label.modulate.a = 0.0
		root.add_child(label)
	var tween := create_tween()
	tween.tween_property(title, "modulate:a", 1.0, 1.0)
	tween.tween_property(sub, "modulate:a", 1.0, 1.0)
	tween.tween_interval(2.2)
	tween.tween_callback(func() -> void:
		if game: game.go_to(star.next_sequence if star.next_sequence != "" else "hub", 1.4))

## End of the demo: the room washes out in the fragment's light, then fades to the night with a
## short closing line. Space plays again from the title.
func _show_ending() -> void:
	ending_layer = CanvasLayer.new()
	ending_layer.name = "DemoEnding"
	ending_layer.layer = 6
	add_child(ending_layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ending_layer.add_child(root)
	var veil := ColorRect.new()
	veil.color = Color(1.0, 0.93, 0.8, 0.0)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(veil)
	var line_one := _title_label("A third of something that once shone.", 22, 3, Color(0.86, 0.8, 0.68), 0.36, 0.44)
	var title := _title_label("END OF THE DEMO", 54, 18, Color(0.9, 0.86, 0.76), 0.44, 0.56)
	ending_prompt = _title_label("PRESS SPACE TO PLAY AGAIN", 15, 8, Color(0.62, 0.6, 0.56), 0.7, 0.76)
	for label in [line_one, title, ending_prompt]:
		label.modulate.a = 0.0
		root.add_child(label)
	var tween := create_tween()
	tween.tween_property(veil, "color", Color(1.0, 0.93, 0.8, 0.92), 0.7).set_ease(Tween.EASE_OUT)
	tween.tween_property(veil, "color", Color(0.008, 0.01, 0.016, 1.0), 2.4).set_trans(Tween.TRANS_SINE)
	tween.tween_property(line_one, "modulate:a", 1.0, 1.4)
	tween.tween_property(title, "modulate:a", 1.0, 1.6)
	tween.tween_callback(func() -> void: ending_ready = true)

func _update_ending(delta: float) -> void:
	ending_time += delta
	# A slow push toward the fragment while it rises.
	if ending_star and camera:
		var target := ending_star.global_position
		var desired := target + (camera.global_position - target).normalized() * 5.5 + Vector3.UP * 0.4
		camera.global_position = camera.global_position.lerp(desired, minf(1.0, delta * 0.35))
		camera.look_at(target + Vector3.UP * 0.3, Vector3.UP)
	if ending_ready and ending_prompt:
		ending_prompt.modulate.a = 0.3 + 0.55 * (0.5 + 0.5 * sin(ending_time * 2.2))
		if Input.is_action_just_pressed("jump") and get_tree().current_scene == self:
			get_tree().reload_current_scene()

func _update_prompt() -> void:
	if not physical_mode:
		if _lever_in_reach(): prompt.text = "E   Pull the lever"
		else: prompt.text = ""
		return
	if hiding_in:
		prompt.text = "E   Leave the hiding spot"
		return
	var usable := _interactable_in_reach()
	if usable:
		prompt.text = usable.prompt_text
		return
	var spot := _hide_spot_in_reach()
	if spot:
		prompt.text = spot.prompt_text
		return
	var lamp := _nearest_interactive_lamp()
	if lamp:
		if lamp.interaction == SombraLantern.Interaction.TOGGLE: prompt.text = "E   Light / put out"
		elif lamp.pushable: prompt.text = "E   Turn the lantern"
		else: prompt.text = "E   Turn the lantern"
		return
	for box in boxes:
		if box.pushable and _in_active_room(box) and body.global_position.distance_to(box.get_collision_aabb().get_center()) < 1.8:
			prompt.text = ""
			return
	prompt.text = ""

func _show_message(text: String, duration: float = 2.4) -> void:
	message_queue.show(text, duration)
	message.text = message_queue.current
	message_timer = duration

func _enter_room(index: int) -> void:
	# Leaving a room recalls the shadow; the camera and wall math switch to the new room.
	room_index = index
	if _room().camera_mode == "FRONT":
		cam_angle = 0.0
		cam_target = 0.0
	physical_mode = true
	if shadow_deployed: shadow_visual.visible = false; shadow_deployed = false
	_set_room_camera(index)
	_clear_silhouettes()
	projection_dirty = true
	_activate_room_monsters()
	if _room().enter_message != "": _show_message(_room().enter_message, 3.2)
	_sfx("room_transition", -15.0)

func _restart_room() -> void:
	# Every library object of the active room returns to its authored state.
	body.position = _room().get_spawn_position()
	body.velocity = Vector3.ZERO
	_set_room_camera(room_index)
	chapter_complete = false
	for gate in gates:
		if _in_active_room(gate): gate.reset_state()
	for lever in levers:
		if _in_active_room(lever): lever.reset_state()
	for box in boxes:
		if _in_active_room(box): box.reset_state()
	for lamp in lamps:
		if _in_active_room(lamp):
			lamp.reset_state()
			_aim_lamp(lamp)
	for plate in plates:
		if _in_active_room(plate): plate.reset_state()
	if hiding_in: _leave_hiding()
	for spot in hide_spots: spot.reset_state()
	body.set_meta("hidden", false)
	if character_model: character_model.visible = true
	for monster in monsters:
		if _monster_room(monster) == room_index: monster.reset_state()
	for red in red_lights:
		if _monster_room(red) == room_index: red.reset_state()
	for hazard in hazards:
		if _in_active_room(hazard): hazard.reset_state()
	shadow_deployed = false
	physical_mode = true
	shadow_visual.visible = false
	projection_dirty = true
	_activate_room_monsters()
	_show_message("Do you feel a kind of déjà vu?||Just like we started. Don't ruin it.", 2.2)
	room_restarted.emit(room_index)

func _on_resize() -> void:
	if camera: camera.force_update_transform()

func _idle_character(delta: float) -> void:
	if character_model == null or not is_instance_valid(character_model): return
	if character_model is SombraCharacterVisual:
		(character_model as SombraCharacterVisual).update_motion(body.velocity, push_moved, camera.global_rotation.y if camera else 0.0, delta)

func _sfx(key: String, volume_db: float, at: Variant = null) -> void:
	if audio: audio.play(key, volume_db, at)

func _on_gate_opened(gate: SombraGate) -> void:
	# The room-wide grate rattles up; the sealed door is heavier.
	_sfx("gate_open" if gate.has_meta("hide_on_side_view") else "door_open", -3.0, gate.global_position + Vector3.UP * 1.5)

func _body_sounds(delta: float) -> void:
	# Soft rag-doll steps every ~0.7 m walked; slower, quieter steps while pushing.
	var moved := Vector2(body.velocity.x, body.velocity.z).length() * delta
	if body.is_on_floor() and moved > 0.0005:
		step_distance += moved
		if step_distance > (0.55 if push_moved else 0.72):
			step_distance = 0.0
			audio.footstep(-22.0 if push_moved else -19.0)
	else:
		step_distance = 0.5
	audio.set_scraping(push_moved)

func _build_title_screen() -> void:
	# The dark first room stays visible behind a veil: title, a thin lantern-amber line, prompt.
	title_layer = CanvasLayer.new()
	title_layer.name = "TitleScreen"
	title_layer.layer = 5
	add_child(title_layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_layer.add_child(root)
	var veil := ColorRect.new()
	veil.color = Color(0.008, 0.01, 0.016, 0.8)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(veil)
	var title := _title_label("UNNAMED", 88, 26, Color(0.82, 0.79, 0.72), 0.3, 0.5)
	root.add_child(title)
	var line := ColorRect.new()
	line.color = Color(1.0, 0.68, 0.38, 0.4)
	line.anchor_left = 0.43
	line.anchor_right = 0.57
	line.anchor_top = 0.525
	line.anchor_bottom = 0.527
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(line)
	title_prompt = _title_label("PRESS SPACE TO START", 17, 9, Color(0.66, 0.63, 0.58), 0.62, 0.68)
	root.add_child(title_prompt)

func _title_label(text: String, size: int, spacing: int, color: Color, top: float, bottom: float) -> Label:
	var label := Label.new()
	label.text = text
	label.anchor_left = 0.0
	label.anchor_right = 1.0
	label.anchor_top = top
	label.anchor_bottom = bottom
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var font := FontVariation.new()
	font.base_font = ThemeDB.fallback_font
	font.spacing_glyph = spacing
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	label.add_theme_constant_override("shadow_offset_x", 3)
	label.add_theme_constant_override("shadow_offset_y", 3)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

func _update_title_screen(delta: float) -> void:
	title_time += delta
	if title_prompt: title_prompt.modulate.a = 0.3 + 0.55 * (0.5 + 0.5 * sin(title_time * 2.2))
	if Input.is_action_just_pressed("jump"): _start_game()

func _start_game() -> void:
	game_started = true
	_sfx("title_start", -12.0)
	if title_layer:
		var layer := title_layer
		title_layer = null
		var tween := create_tween()
		tween.tween_method(func(a: float) -> void: for c in layer.get_children(): (c as CanvasItem).modulate.a = a, 1.0, 0.0, 1.6)
		tween.tween_callback(layer.queue_free)

## Legacy procedural tone (no longer used: the game plays SombraAudio sounds).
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

## Lever silhouettes grow in as a lever enters the light path (and keep their value across the
## frequent rebuilds while crates move), like every other object silhouette.
var lever_presence: Dictionary = {}

func _update_lever_presence(delta: float) -> void:
	var present: Dictionary = {}
	for entry in lever_shadows:
		var id: int = (entry.lever as Node).get_instance_id()
		present[id] = true
		var value := move_toward(float(lever_presence.get(id, 0.0)), 1.0, delta / SILHOUETTE_FADE_TIME)
		lever_presence[id] = value
		for part in ["housing", "handle", "knob"]:
			var quad = entry.get(part)
			if quad != null and is_instance_valid(quad): (quad as GeometryInstance3D).set_instance_shader_parameter("presence", value)
	for id in lever_presence.keys():
		if not present.has(id): lever_presence[id] = 0.0

## Arriving through a named entry (a SombraSequenceDoor with `entry_point`, e.g. the cave mouth of
## the open world): the body starts at the Marker3D "Entry_<id>" of this scene, in its room.
func _apply_entry_point() -> void:
	var game := get_node_or_null("/root/GameState")
	if game == null or game.entry_point == "": return
	arrived_from = game.entry_point
	game.entry_point = ""
	var marker := find_child("Entry_" + arrived_from, true, false) as Node3D
	if marker == null: return
	for i in range(rooms.size()):
		if rooms[i].contains_z(marker.global_position.z, 0.0):
			_enter_room(i + 1)
			break
	body.global_position = marker.global_position
	body.rotation.y = marker.global_rotation.y
	_set_room_camera(room_index)
