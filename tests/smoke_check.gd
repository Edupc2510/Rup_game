extends SceneTree

const BOX_SHADOW_LAYER := 1 << 19

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var math = load("res://scripts/shadow_projection.gd")
	assert(is_equal_approx(math.wall_u("LEFT", -10.0, 10.0, -10.0), 0.0))
	assert(is_equal_approx(math.wall_u("LEFT", -10.0, -10.0, -10.0), 20.0))
	assert(is_equal_approx(math.wall_u("BACK", -10.0, -10.0, -10.0), 20.0))
	assert(is_equal_approx(math.wall_u("BACK", 10.0, -10.0, -10.0), 40.0))
	assert(is_equal_approx(math.wall_u("RIGHT", 10.0, -10.0, -10.0), 40.0))
	assert(is_equal_approx(math.wall_u("RIGHT", 10.0, 10.0, -10.0), 60.0))

	var room = load("res://scenes/main.tscn").instantiate()
	root.add_child(room)
	await process_frame
	await physics_frame
	var authored_level_one: Node = room.get_node("Rooms/01_The_Awakening")
	var authored_level_two: Node = room.get_node("Rooms/02_The_Manipulation_of_Light")
	var grate: SombraGate = authored_level_one.get_node("ImpassableIronGrate")
	var first_lever: SombraLever = authored_level_one.get_node("ShadowLever_1")
	var room_two_door: SombraGate = authored_level_two.get_node("SealedDoor_2")
	assert(authored_level_one.scene_file_path == "res://scenes/rooms/level_01.tscn", "The main scene should instance Level 01 as an editable PackedScene")
	assert(authored_level_two.scene_file_path == "res://scenes/rooms/level_02.tscn", "The main scene should instance Level 02 as an editable PackedScene")
	assert(authored_level_one.find_children("*", "MeshInstance3D", true, false).size() > 40, "Level 01 architecture must exist in its saved scene before runtime")
	assert(authored_level_two.find_children("*", "MeshInstance3D", true, false).size() > 40, "Level 02 architecture must exist in its saved scene before runtime")
	assert(authored_level_one.get_node("RoomFloor").scene_file_path == "res://scenes/library/Environment/stone_floor.tscn", "Level 01 must own its editable floor and collision")
	assert(authored_level_one.get_node("RoomConnectorFloor").scene_file_path == "res://scenes/library/Environment/stone_floor_connector.tscn", "Level 01 must own its connector floor")
	assert(authored_level_two.get_node("RoomFloor").scene_file_path == "res://scenes/library/Environment/stone_floor.tscn", "Level 02 must own its editable floor and collision")
	assert(authored_level_two.get_node("ExitConnectorFloor").scene_file_path == "res://scenes/library/Environment/stone_floor_connector.tscn", "Level 02 must own its exit floor")
	assert(room.get_node("Rooms").get_node_or_null("ChapterFoundation") == null, "The continuous chapter floor must not be instantiated a second time")
	assert(not room.has_method("_build_room_one") and not room.has_method("_build_room_two"), "The controller must not recreate authored level geometry")
	assert(room.camera.projection == Camera3D.PROJECTION_PERSPECTIVE, "The room camera should use the orbiting perspective view")
	var camera_origin: Vector3 = room.camera.global_position
	var camera_basis: Basis = room.camera.global_basis
	room.body.position.x += 2.0
	room._process(0.016)
	assert(room.camera.global_position.is_equal_approx(camera_origin) and room.camera.global_basis.is_equal_approx(camera_basis), "The camera must orbit the room center, not follow the body")
	assert(InputMap.action_get_events("camera_left")[0].physical_keycode == KEY_LEFT, "Left arrow should be mapped in InputMap")
	room._rotate_camera_quarter_turn(1)
	assert(is_equal_approx(room.cam_target, PI * 0.5), "Left arrow should rotate the orbit target by exactly 90 degrees")
	for frame in range(90): room._update_camera(1.0 / 60.0)
	assert(absf(room.cam_angle - PI * 0.5) < 0.02, "The orbit should ease to the quarter-turn target")
	assert(not room.get_tree().get_nodes_in_group("room_wall_RIGHT")[0].visible, "The wall nearest the orbiting camera should disappear")
	assert(InputMap.action_get_events("camera_right")[0].physical_keycode == KEY_RIGHT, "Right arrow should be mapped in InputMap")
	room._rotate_camera_quarter_turn(-1)
	for frame in range(90): room._update_camera(1.0 / 60.0)
	assert(absf(room.cam_angle) < 0.02 and room.get_tree().get_nodes_in_group("room_wall_RIGHT")[0].visible, "Right arrow should return the camera and restore the wall")
	room.body.position = Vector3(0, 0.08, 7.0)
	var imported_character = load("res://assets/main_character.glb").instantiate()
	assert(_count_meshes(imported_character) > 0, "The imported character must contain a mesh")
	imported_character.free()
	var room_one_lamps := _lamps_in_room(room, 1)
	assert(room_one_lamps.size() == 1, "Room one must contain one usable lamp")
	assert(room_one_lamps[0].scene_file_path == "res://scenes/library/Static_Lanterns/static_lantern.tscn", "The first lantern should be a reusable authored prop scene")
	assert(grate.scene_file_path == "res://scenes/library/Gates/iron_grate.tscn", "The physical grate should be a reusable authored prop scene")
	assert(not room_one_lamps[0].lit, "The room one lamp must start off")
	assert(room_one_lamps[0].get_light() is SpotLight3D, "Lanterns should illuminate only their aimed receiver")
	var grate_shape := grate.get_node("GrateCollision") as CollisionShape3D
	assert(not grate_shape.disabled, "The closed grate must have collision")
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.38
	capsule.height = 1.45
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.transform = Transform3D(Basis.IDENTITY, Vector3(0, 1.0, 0))
	assert(not room.get_world_3d().direct_space_state.intersect_shape(query, 16).is_empty(), "The body must collide with the closed grate")

	room.body.position = Vector3(0, 0.08, 7.0)
	room._interact()
	room._rebuild_projection()
	var first_light: SpotLight3D = room_one_lamps[0].get_light()
	_check_lit_lantern(room_one_lamps[0], -10.0, true)
	var square_wash: ShaderMaterial = room._make_wall_wash_material()
	assert(square_wash.shader.code.contains("smoothstep(0.0, 0.19") and square_wash.shader.code.contains("ALPHA = soft_edge * strength"), "The receiver focus should be a softly feathered square")
	var first_target_u: float = math.wall_u("BACK", room_one_lamps[0].global_position.x, room_one_lamps[0].global_position.z, -10.0)
	var first_target: Vector3 = math.u_to_world(first_target_u, -10.0).position
	first_target.y = room_one_lamps[0].beam_target_height()
	assert((-first_light.global_basis.z).normalized().dot((first_target - first_light.global_position).normalized()) > 0.995, "The first lamp must point at the wall receiver")
	if not SombraLantern.uses_real_lighting():
		assert((room_one_lamps[0].get_beam() as Node3D).global_basis.y.normalized().dot((first_target - first_light.global_position).normalized()) > 0.995, "The visible beam should terminate along the spotlight axis")
	assert(room.shadow_zones.size() == 1, "The first lamp should create exactly one illumination area")
	var first_zone: Dictionary = room.shadow_zones[0]
	assert(is_equal_approx(first_zone.u_max - first_zone.u_min, 6.0))
	assert(is_equal_approx(first_zone.y_max - first_zone.y_min, 6.0), "The first projection must be square")
	assert(first_zone.u_max <= 33.6, "The first light square must stay on the solid BACK receiver beside the exit opening")
	room.body.position = Vector3(0, 0.08, 1.0)
	room._interact()
	assert(not grate.is_open, "The body cannot activate the far-side lever from behind the grate")
	# Behind the lantern (z = 7) the body throws no shadow on BACK: it must stand in the light.
	room.body.position = Vector3(0, 0.08, 7.6)
	room._toggle_shadow()
	assert(not room.shadow_deployed and room.physical_mode, "A body behind the lantern casts no shadow on the wall it lights")
	room.body.position = Vector3(-1.0, 0.08, 4.6)
	room._toggle_shadow()
	assert(room.shadow_deployed and not room.physical_mode)
	assert(is_equal_approx(room.shadow_u, 29.0), "The body should deploy onto the only illuminated wall square, right where it stands")
	room._update_shadow(1.0 / 60.0)
	for frame in range(90): room._update_camera(1.0 / 60.0)
	assert((-room.camera.global_basis.z).normalized().dot(Vector3(0, 0, -1)) > 0.995, "Shadow control on BACK should frame the wall frontally")
	var bar_layers: int = (grate.get_node("VerticalBar_0") as GeometryInstance3D).layers
	assert((room.camera.cull_mask & bar_layers) == 0, "In shadow mode every physical object (here the grate) is hidden")
	assert((room.camera.cull_mask & (room.lamps[0].get_node("Ember") as GeometryInstance3D).layers) == 0 and (room.camera.cull_mask & 1) != 0, "Lanterns hide too; walls stay visible")
	# Semi-fixed frontal camera: frames the whole light square, ignores jumps, follows sideways.
	var frame_y: float = room.camera.global_position.y
	assert(absf(frame_y - ((first_zone.y_min + first_zone.y_max) * 0.5 - room.SHADOW_VIEW_UI_SPACE * 0.5)) < 0.05, "The shadow camera height is fixed by the light square (with room for prompts below)")
	var half_view: float = tan(deg_to_rad(room.camera.fov * 0.5)) * absf(room.camera.global_position.z - (-10.0))
	assert(frame_y + half_view >= first_zone.y_max and frame_y - half_view <= first_zone.y_min, "The whole height of the light square is in frame")
	room.shadow_y = 3.5
	for frame in range(30): room._update_camera(1.0 / 60.0)
	assert(absf(room.camera.global_position.y - frame_y) < 0.01, "Jumping never moves the shadow camera vertically")
	room.shadow_y = 0.0
	var camera_x_before: float = room.camera.global_position.x
	room.shadow_u += 1.5
	for frame in range(120): room._update_camera(1.0 / 60.0)
	assert(room.camera.global_position.x > camera_x_before + 1.0 and absf(room.camera.global_position.y - frame_y) < 0.01, "The shadow camera follows horizontally only")
	room.shadow_u -= 1.5
	Input.action_press("move_right")
	for frame in range(240): room._update_shadow(1.0 / 60.0)
	Input.action_release("move_right")
	assert(room.shadow_u < 40.0 and room.shadow_u <= first_zone.u_max - room.SHADOW_WIDTH * 0.5 + 0.02, "The shadow must stay inside the lit square and off unlit walls")
	room._toggle_shadow()
	room._update_camera(1.0 / 60.0)
	assert((room.camera.cull_mask & bar_layers) != 0, "Returning to the body shows every object again")
	room.body.position = Vector3(0, 0.08, 7.0)
	room._interact()
	room._rebuild_projection()
	room._process(0.016)
	assert(not room.shadow_deployed and room.shadow_zones.is_empty(), "Turning off the lamp must recall the shadow and remove its light area")
	_check_lit_lantern(room_one_lamps[0], -10.0, false)
	room._interact()
	room._rebuild_projection()
	room.body.position = Vector3(-1.0, 0.08, 4.6)
	room._toggle_shadow()
	room.shadow_u = 30.0
	room.shadow_y = 0.0
	assert((room._lever_in_reach() != null), "The shadow should reach the lever inside the illuminated square")
	room._interact()
	assert(grate.is_open and first_lever.is_active, "The shadow lever should lift the grate")
	await physics_frame
	assert(grate_shape.disabled, "The lifted grate should stop blocking the body")
	# Final iteration: the grate is hauled up by chains in short pulls (PORTCULLIS), a bit slower.
	await create_timer(3.4).timeout
	assert(grate.global_position.y > 4.5, "The grate should visibly lift into the overhead track")
	room._toggle_shadow()
	room.body.position = Vector3(5.5, 0.08, 1.0)
	Input.action_press("move_forward")
	for frame in range(120):
		await process_frame
	Input.action_release("move_forward")
	assert(room.body.position.z < 0.0, "The body should walk across the raised grate")
	room.body.position = Vector3(5.5, 0.08, -14.0)
	Input.action_press("move_forward")
	for frame in range(50):
		await process_frame
		if room.room_index == 2: break
	Input.action_release("move_forward")
	assert(room.room_index == 2, "The body should continue into room two after crossing the grate")
	for divider in room.get_tree().get_nodes_in_group("room_divider"):
		assert(divider.visible, "The wall between the rooms must stay in place when entering room two")
	assert(room.camera.global_position.z < -10.5, "The room-two camera stays on its own side of the dividing wall")
	assert(room.get_node("Rooms/02_The_Manipulation_of_Light/Room2BackReceiverLeft").visible, "The second-room BACK receiver should stay visible from the room-two entrance")

	var room_two_lamps := _lamps_in_room(room, 2)
	assert(room_two_lamps.size() == 1, "Room two must not have decorative filler lamps")
	assert(room_two_lamps[0].scene_file_path == "res://scenes/library/Movable_Lanterns/movable_lantern.tscn", "The second lamp should be an authored reusable scene")
	_check_lit_lantern(room_two_lamps[0], -34.0, true)
	var initial_room_two_u: float = math.wall_u("LEFT", room_two_lamps[0].global_position.x, room_two_lamps[0].global_position.z, -34.0)
	var initial_room_two_target: Vector3 = math.u_to_world(initial_room_two_u, -34.0).position
	initial_room_two_target.y = room_two_lamps[0].beam_target_height()
	var initial_room_two_light: SpotLight3D = room_two_lamps[0].get_light()
	var initial_room_two_direction := (initial_room_two_target - initial_room_two_light.global_position).normalized()
	assert((-initial_room_two_light.global_basis.z).normalized().dot(initial_room_two_direction) > 0.995, "The second lantern should aim at its LEFT wall from startup")
	if not SombraLantern.uses_real_lighting():
		assert((room_two_lamps[0].get_beam() as Node3D).global_basis.y.normalized().dot(initial_room_two_direction) > 0.995, "The second lantern's visible beam should point at the same wall as its logical zone")
	assert((room_two_lamps[0].get_light().shadow_caster_mask & BOX_SHADOW_LAYER) == 0, "The room-two lantern must not render perspective shadows from crates")
	var directional_lights: Array[Node] = room.find_children("*", "DirectionalLight3D", true, false)
	for directional in directional_lights:
		assert((directional.shadow_caster_mask & BOX_SHADOW_LAYER) == 0, "Ambient directional lights must also exclude crate shadow casters")
	# Every authored light that can reach a receiver wall keeps crates out of its shadows too.
	for light in room.find_children("*", "Light3D", true, false):
		if (light as Light3D).shadow_enabled:
			assert(((light as Light3D).shadow_caster_mask & BOX_SHADOW_LAYER) == 0, "%s must not let crates cast shadows" % light.name)
	var room_two_boxes := _crates_in_room(room, 2)
	assert(room_two_boxes.size() == 2, "Room two must contain its two authored movable crates")
	assert(is_equal_approx(room_two_boxes[0].get_collision_aabb().size.y, 1.4) and is_equal_approx(room_two_boxes[1].get_collision_aabb().size.y, 3.2), "Crate instances must preserve their two original heights")
	assert(is_equal_approx(room_two_boxes[1].scale.y, 1.0), "The tall crate is a real model, no longer a stretched small crate")
	for crate in room.boxes:
		for visual in crate.get_children():
			if visual is GeometryInstance3D:
				assert(visual.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "Crate meshes must not cast perspective shadows")
				assert((visual.layers & BOX_SHADOW_LAYER) != 0, "Crate meshes must stay outside physical light shadow-caster masks")
	var crate_visual := room_two_boxes[0].get_node("CrateVisual") as MeshInstance3D
	var crate_material: Material = crate_visual.material_override
	room._hide_shadow_camera_mesh(crate_visual)
	assert(crate_visual.visible and crate_visual.material_override.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA and is_equal_approx((crate_visual.material_override as BaseMaterial3D).albedo_color.a, 0.36), "A crate blocking shadow view should become semi-transparent")
	room._restore_shadow_camera_hidden()
	assert(crate_visual.material_override == crate_material, "The crate material should restore after leaving shadow view")
	room._rebuild_projection()
	assert(room.shadow_zones.size() == 1, "Room two should also expose only its active lamp square")
	var room_two_door_shape := room_two_door.get_node("DoorCollision") as CollisionShape3D
	assert(not room_two_door_shape.disabled, "The last door must start locked")
	assert(room_two_lamps[0].get_light() is SpotLight3D, "The room two lantern should be a directed spotlight")
	var left_wash_is_flat := false
	for projected in room.projection_root.get_children():
		if projected.name == "LogicalIlluminationWash":
			var wash_size: Vector3 = ((projected as MeshInstance3D).mesh as BoxMesh).size
			if wash_size.x > 9.0 and wash_size.z < 0.1: left_wash_is_flat = true
	assert(left_wash_is_flat, "A LEFT receiver wash must lie flat on the LEFT wall")
	room.body.position = room_two_lamps[0].position + Vector3(0, 0, 1.0)
	room._interact()
	room._rebuild_projection()
	assert(room_two_lamps[0].facing == "BACK")
	var back_target_u: float = math.wall_u("BACK", room_two_lamps[0].global_position.x, room_two_lamps[0].global_position.z, -34.0)
	var back_target: Vector3 = math.u_to_world(back_target_u, -34.0).position
	back_target.y = room_two_lamps[0].beam_target_height()
	var room_two_light: SpotLight3D = room_two_lamps[0].get_light()
	assert((-room_two_light.global_basis.z).normalized().dot((back_target - room_two_light.global_position).normalized()) > 0.995, "Rotating the lamp must aim it onto, not across, the BACK wall")
	for expected_wall in ["RIGHT", "LEFT", "BACK"]:
		room._interact()
		room._rebuild_projection()
		assert(room_two_lamps[0].facing == expected_wall)
		var receiver_panel: MeshInstance3D
		var platform_panel: MeshInstance3D
		var receiver_panel_count := 0
		for projected in room.projection_root.get_children():
			if projected.name == "LogicalIlluminationWash":
				receiver_panel = projected as MeshInstance3D
				receiver_panel_count += 1
			elif projected.name == "BoxShadowPlatform": platform_panel = projected as MeshInstance3D
		assert(receiver_panel != null and receiver_panel_count == 1, "Every lamp orientation should illuminate one unambiguous receiver plane")
		var expected_normal := Vector3(0, 0, 1)
		if expected_wall == "LEFT": expected_normal = Vector3(1, 0, 0)
		elif expected_wall == "RIGHT": expected_normal = Vector3(-1, 0, 0)
		var plane_dot := receiver_panel.global_basis.z.normalized().dot(expected_normal)
		assert(plane_dot > 0.995, "The illumination plane must lie on its selected wall")
		if expected_wall == "RIGHT":
			# The small crate (x = 1.5, z = -27) is 4 m to the side of the light pyramid that goes
			# from the lantern (z = -23) to the RIGHT wall: the light never reaches it.
			assert(platform_panel == null and room.shadow_platforms.is_empty(), "A crate beside the light path must not project a shadow platform")
		elif expected_wall == "LEFT":
			# The same crate is BEHIND the lantern as seen from the LEFT wall: it is out of the
			# light path, so it must not cast a usable shadow there.
			assert(platform_panel == null and room.shadow_platforms.is_empty(), "A crate behind the lantern must not project a shadow platform")
		var receiver_u: float = math.wall_u(expected_wall, room_two_lamps[0].global_position.x, room_two_lamps[0].global_position.z, -34.0)
		var receiver_point: Vector3 = math.u_to_world(receiver_u, -34.0).position
		receiver_point.y = room_two_lamps[0].beam_target_height()
		assert((-room_two_light.global_basis.z).normalized().dot((receiver_point - room_two_light.global_position).normalized()) > 0.995, "The lamp should aim at each wall rather than perpendicular to it")
	var box = room_two_boxes[0]
	# Crate position relative to the lantern (facing BACK, at x = -6, z = -23): only a crate that
	# lies wholly beyond the lantern AND inside the light pyramid casts a usable platform.
	var box_start: Vector3 = box.global_position
	var placements := [
		[Vector3(-6.0, 0, -26.0), true, "directly in front of the lantern, toward the wall"],
		[Vector3(-4.1, 0, -23.6), false, "almost beside the lantern"],
		[Vector3(-2.1, 0, -24.8), false, "beyond the lantern but slightly off to the side"],
		[Vector3(-6.0, 0, -20.0), false, "behind the lantern"],
	]
	for placement in placements:
		box.global_position = placement[0]
		room._rebuild_projection()
		var casts := false
		for platform in room.shadow_platforms:
			if platform.get("id") == box.get_instance_id(): casts = true
		assert(casts == placement[1], "Crate %s: platform expected = %s" % [placement[2], placement[1]])
	box.global_position = box_start
	room._rebuild_projection()
	var lever_reachable_before_push := false
	for platform in room.shadow_platforms:
		if platform.y_max < 2.0 and platform.u_max > 25.0 and platform.u_min < 25.6: lever_reachable_before_push = true
	assert(not lever_reachable_before_push and box.position.x > 0.0, "The small crate must start away from the tall crate so the stair has to be built by pushing")
	# A diagonal walk into the crate's +X face pushes it only along X.
	room.body.position = Vector3(box.position.x + 1.3, 0.08, -27.0)
	var start_z: float = box.position.z
	assert(room._try_push(Vector3(-1, 0, -0.6).normalized(), 1.0 / 60.0), "Walking into the crate should report a push")
	assert(box.position.x < 1.5 and is_equal_approx(box.position.z, start_z) and room.projection_dirty, "Pushing should move the crate along the contacted face axis only")
	for step in range(400):
		if box.position.x <= -5.5: break
		room.body.position = Vector3(box.position.x + 1.3, 0.08, -27.0)
		room._try_push(Vector3(-1, 0, 0), 1.0 / 60.0)
		await physics_frame
	assert(box.position.x <= -5.4, "The small crate should be pushable across room two to the tall crate")
	box.position.x = -5.5
	# The crate must stop against the room boundary instead of passing through the wall.
	var probe_start: float = box.position.x
	for step in range(400):
		room.body.position = Vector3(box.position.x + 1.3, 0.08, -27.0)
		room._try_push(Vector3(-1, 0, 0), 1.0 / 60.0)
		await physics_frame
	assert(box.position.x > -9.2 and box.position.x < probe_start, "A pushed crate must stop at the wall")
	box.position.x = -5.5
	room._rebuild_projection()
	# Lever towers cast solid shadows too (final iteration 2): count only the crates.
	var crate_platforms: Array = room.shadow_platforms.filter(func(p: Dictionary) -> bool: return not String((instance_from_id(p.id) as Node).scene_file_path).contains("/Levers/"))
	assert(crate_platforms.size() == 2, "The two boxes should retain only their generated 1:1 gameplay shadow platforms")
	assert(room.shadow_platforms[0].y_max < room.shadow_platforms[1].y_max, "The box projections should form a climbable height sequence")
	room.shadow_deployed = true
	room.shadow_visual.visible = true
	room.shadow_u = 23.0
	room.shadow_y = 0.0
	room.shadow_grounded = true
	room.physical_mode = true
	room.shadow_u = 25.5
	room.shadow_y = 3.2
	room._interact()
	assert(not room_two_door.is_open, "The physical body must not activate the raised shadow lever")
	room.physical_mode = false
	room.shadow_u = 23.0
	room.shadow_y = 0.0
	assert(not (room._lever_in_reach() != null), "The raised lever must not be reachable from the floor")
	Input.action_press("move_right")
	Input.action_press("jump")
	for frame in range(42): await physics_frame
	Input.action_release("jump")
	assert(is_equal_approx(room.shadow_y, 1.4), "The first projected crate should catch and support the jumping shadow")
	Input.action_press("jump")
	for frame in range(30): await physics_frame
	Input.action_release("jump")
	Input.action_release("move_right")
	assert(room.shadow_y >= 3.15 and absf(room.shadow_u - 25.5) < 1.2, "The second projected crate should lift the shadow to the high lever")
	assert((room._lever_in_reach() != null), "The second lever should be reachable from the top projected crate platform")
	room._interact()
	assert(room_two_door.is_open, "The second shadow lever should open the exit")
	await physics_frame
	# Final iteration: solid doors swing on their hinge (SombraGate motion SWING) instead of rising.
	await create_timer(0.6).timeout
	var moved: bool = room_two_door.position.y > 0.0 or absf(room_two_door.rotation.y - 0.0) > 0.05 or room_two_door.motion == "SWING"
	assert(moved and room_two_door.get_node("DoorCollision").disabled, "The shadow lever should open (swing) and unlock the final door")
	room.physical_mode = true
	room.body.position = Vector3(5.5, 0.08, -32.0)
	Input.action_press("move_forward")
	for frame in range(120):
		await process_frame
		if room.body.position.z < -34.5: break
	Input.action_release("move_forward")
	assert(room.body.position.z < -34.5 and room.room_index == 2, "The body should walk through room two's opened exit, toward room three")
	room._restart_room()
	assert(not room_two_door.is_open and not room.chapter_complete and not room_two_door.get_node("DoorCollision").disabled, "Restarting room two should relock the authored door")
	assert(room_two_boxes[1].position.is_equal_approx(Vector3(-3.5, 0, -31.5)), "Restarting room two should restore the authored tall crate position")
	assert(room_two_boxes[0].position.is_equal_approx(Vector3(1.5, 0, -27.0)), "Restarting room two should restore the small crate")

	# The second lantern can be pushed like a crate (HTML behaviour) and its light square follows it.
	var lamp_two: SombraLantern = room_two_lamps[0]
	var lamp_start: Vector3 = lamp_two.position
	room._rebuild_projection()
	var zone_before: float = room.shadow_zones[0].u_min
	for step in range(60):
		# Facing LEFT, the receiver coordinate follows z, so push the lantern along z.
		room.body.position = lamp_two.position + Vector3(0, 0.03, 0.9)
		room._try_push(Vector3(0, 0, -1), 1.0 / 60.0)
		await physics_frame
	assert(lamp_two.position.z < lamp_start.z - 0.5, "The room-two lantern should be pushable")
	room._rebuild_projection()
	assert(not is_equal_approx(room.shadow_zones[0].u_min, zone_before), "Moving the lantern should move its light square")
	room._restart_room()
	assert(lamp_two.position.is_equal_approx(lamp_start) and lamp_two.facing == "LEFT" and lamp_two.lit, "Restart should restore the lantern's authored transform, facing and light")

	# A released shadow keeps gravity while the body is in control, and lands instead of floating.
	room.body.position = Vector3(-9.0, 0.08, -23.0)
	room._rebuild_projection()
	room._toggle_shadow()
	assert(room.shadow_deployed and not room.physical_mode and is_zero_approx(room.body.velocity.length()), "Releasing the shadow should stop the body")
	room.shadow_y = 3.0
	room._toggle_shadow()
	assert(room.physical_mode and room.shadow_deployed)
	for frame in range(60): await physics_frame
	assert(room.shadow_y < 0.05 and room.shadow_grounded, "An uncontrolled deployed shadow should fall to the floor")
	room._recall_shadow("")

	# Walking back through the connector returns room one's camera and wall math.
	room.body.position = Vector3(5.5, 0.08, -9.0)
	for frame in range(3): await physics_frame
	assert(room.room_index == 1, "Walking back into room one should switch the active room")

	print("SOMBRA smoke checks passed: editable level scenes, authored props, soft square lantern focus, both aimed beams, crate dimensions, three flat receivers, raised grate, crate-shadow steps, locked door, transitions, and restart.")
	room.free()
	for frame in range(35): await process_frame
	quit(0)

## Real lighting (Forward+): the lantern really emits, and its receiver projector covers exactly
## the logical light square. Compatibility: the physical spot stays dark and the mesh beam shows.
func _check_lit_lantern(lamp: SombraLantern, back_z: float, expect_lit: bool) -> void:
	# Lanterns ease their light in and out (no pop): let the fade finish before measuring.
	lamp._process(SombraLantern.LIGHT_FADE_TIME + 0.05)
	if not SombraLantern.uses_real_lighting():
		assert((lamp.get_beam() as Node3D).visible == expect_lit, "The mesh beam follows the lit state")
		if expect_lit: assert(is_zero_approx(lamp.get_light().light_energy), "Compatibility keeps the round spot dark so only the square reads")
		return
	var receiver := lamp.get_receiver_light()
	assert(receiver != null and receiver.light_projector != null, "Lit lanterns light the wall square through a projector")
	assert(receiver.visible == expect_lit and lamp.get_square_beam().visible == expect_lit, "The wall square and its visual beam follow the lit state")
	assert(not lamp.get_light().visible or is_zero_approx(lamp.get_light().light_energy), "A lantern never lights its surroundings: only the wall square")
	# Final iteration (the `ambience` reference): a small warm pool around the lantern, never shadowed.
	var pool := lamp.get_node_or_null("WarmPool") as OmniLight3D
	assert(pool == null or (not pool.shadow_enabled and pool.omni_range <= 8.0), "The warm pool is small and casts no shadows")
	if pool and expect_lit and lamp.get_glow() > 0.5: assert(pool.visible and pool.light_energy > 0.0, "A lit lantern warms the floor around it")
	assert(not (lamp.get_beam() as Node3D).visible, "The square beam replaces the round mesh beam")
	if not expect_lit: return
	assert(receiver.light_energy > 0.5, "The wall square is real light")
	var u: float = ShadowProjection.wall_u(lamp.facing, lamp.global_position.x, lamp.global_position.z, back_z)
	var center: Vector3 = ShadowProjection.u_to_world(u, back_z).position
	center.y = lamp.light_size * 0.5
	assert((-receiver.global_basis.z).normalized().dot((center - receiver.global_position).normalized()) > 0.999, "The projector is aimed at the centre of the logical square")
	var half_width := tan(deg_to_rad(receiver.spot_angle)) * receiver.global_position.distance_to(center) / sqrt(2.0)
	assert(absf(half_width - lamp.light_size * 0.5) < 0.05, "The projected square has the logical square size")
	assert(receiver.shadow_caster_mask == 0, "Nothing casts into the wall square, so it stays exact")

## Pushable crates of one room (fixed shadow casters such as lever posts are not crates).
func _crates_in_room(room: Node, room_num: int) -> Array[SombraMovableBox]:
	var result: Array[SombraMovableBox] = []
	for box in room.boxes:
		if box.pushable and room._room_index_of(box.global_position.z) == room_num: result.append(box)
	return result

func _lamps_in_room(room: Node, room_num: int) -> Array[SombraLantern]:
	var result: Array[SombraLantern] = []
	for lamp in room.lamps:
		var lamp_room: int = room._room_index_of(lamp.global_position.z)
		if lamp_room == room_num: result.append(lamp)
	return result

func _count_meshes(node: Node) -> int:
	var count := 1 if node is MeshInstance3D else 0
	for child in node.get_children(): count += _count_meshes(child)
	return count
