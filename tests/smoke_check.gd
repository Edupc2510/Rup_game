extends SceneTree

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
	assert(room.camera.projection == Camera3D.PROJECTION_ORTHOGONAL, "The room camera should use a fixed overview")
	var camera_origin: Vector3 = room.camera.global_position
	var camera_basis: Basis = room.camera.global_basis
	room.body.position.x += 2.0
	room._process(0.016)
	assert(room.camera.global_position.is_equal_approx(camera_origin) and room.camera.global_basis.is_equal_approx(camera_basis), "The camera must stay fixed when the body moves")
	room.body.position = Vector3(0, 0.08, 7.0)
	var imported_character = load("res://assets/main_character.glb").instantiate()
	assert(_count_meshes(imported_character) > 0, "The imported character must contain a mesh")
	imported_character.free()
	var room_one_lamps := _lamps_in_room(room, 1)
	assert(room_one_lamps.size() == 1, "Room one must contain one usable lamp")
	assert(not room_one_lamps[0].lit, "The room one lamp must start off")
	assert(room_one_lamps[0].light is SpotLight3D, "Lanterns should illuminate only their aimed receiver")
	var grate_shape := room.grate.get_node("GrateCollision") as CollisionShape3D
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
	var first_light: SpotLight3D = room_one_lamps[0].light
	var first_target_u: float = math.wall_u("BACK", room_one_lamps[0].node.global_position.x, room_one_lamps[0].node.global_position.z, -10.0)
	var first_target: Vector3 = math.u_to_world(first_target_u, -10.0).position
	first_target.y = 4.6
	assert((-first_light.global_basis.z).normalized().dot((first_target - first_light.global_position).normalized()) > 0.995, "The first lamp must point at the wall receiver")
	assert(room.shadow_zones.size() == 1, "The first lamp should create exactly one illumination area")
	var first_zone: Dictionary = room.shadow_zones[0]
	assert(is_equal_approx(first_zone.u_max - first_zone.u_min, 6.0))
	assert(is_equal_approx(first_zone.y_max - first_zone.y_min, 6.0), "The first projection must be square")
	room.body.position = Vector3(0, 0.08, 1.0)
	room._interact()
	assert(not room.grate_open, "The body cannot activate the far-side lever from behind the grate")
	room.body.position = Vector3(0, 0.08, 7.0)
	room._toggle_shadow()
	assert(room.shadow_deployed and not room.physical_mode)
	assert(is_equal_approx(room.shadow_u, 30.0), "The body should deploy onto the only illuminated wall square")
	Input.action_press("move_right")
	for frame in range(240): room._update_shadow(1.0 / 60.0)
	Input.action_release("move_right")
	assert(room.shadow_u < 40.0 and room.shadow_u <= first_zone.u_max - room.SHADOW_WIDTH * 0.5 + 0.02, "The shadow must stay inside the lit square and off unlit walls")
	room._toggle_shadow()
	room._interact()
	room._rebuild_projection()
	room._process(0.016)
	assert(not room.shadow_deployed and room.shadow_zones.is_empty(), "Turning off the lamp must recall the shadow and remove its light area")
	room._interact()
	room._rebuild_projection()
	room._toggle_shadow()
	room.shadow_u = 30.0
	room.shadow_y = 0.0
	assert(room._shadow_near_lever(1), "The shadow should reach the lever inside the illuminated square")
	room._interact()
	assert(room.grate_open and room.lever_open, "The shadow lever should lift the grate")
	await physics_frame
	assert(grate_shape.disabled, "The lifted grate should stop blocking the body")
	for frame in range(80): await process_frame
	assert(room.grate.position.y > 5.0, "The grate should visibly lift into the overhead track")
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

	var room_two_lamps := _lamps_in_room(room, 2)
	assert(room_two_lamps.size() == 1, "Room two must not have decorative filler lamps")
	room._rebuild_projection()
	assert(room.shadow_zones.size() == 1, "Room two should also expose only its active lamp square")
	var room_two_door_shape := room.room_two_door.get_node("DoorCollision") as CollisionShape3D
	assert(not room_two_door_shape.disabled, "The last door must start locked")
	assert(room_two_lamps[0].light is SpotLight3D, "The room two lantern should be a directed spotlight")
	var left_wash_is_flat := false
	for projected in room.projection_root.get_children():
		if projected.name == "LogicalIlluminationWash":
			var wash_size: Vector3 = ((projected as MeshInstance3D).mesh as BoxMesh).size
			if wash_size.x > 9.0 and wash_size.z < 0.1: left_wash_is_flat = true
	assert(left_wash_is_flat, "A LEFT receiver wash must lie flat on the LEFT wall")
	room.body.position = room_two_lamps[0].node.position + Vector3(0, 0, 1.0)
	room._interact()
	room._rebuild_projection()
	assert(room_two_lamps[0].wall == "BACK")
	var back_target_u: float = math.wall_u("BACK", room_two_lamps[0].node.global_position.x, room_two_lamps[0].node.global_position.z, -34.0)
	var back_target: Vector3 = math.u_to_world(back_target_u, -34.0).position
	back_target.y = 4.6
	var room_two_light: SpotLight3D = room_two_lamps[0].light
	assert((-room_two_light.global_basis.z).normalized().dot((back_target - room_two_light.global_position).normalized()) > 0.995, "Rotating the lamp must aim it onto, not across, the BACK wall")
	for expected_wall in ["RIGHT", "LEFT", "BACK"]:
		room._interact()
		room._rebuild_projection()
		assert(room_two_lamps[0].wall == expected_wall)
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
		if expected_wall != "BACK":
			assert(platform_panel != null and platform_panel.global_basis.z.normalized().dot(expected_normal) > 0.995, "Side-wall box shadows must lie flat on the same receiver")
		var receiver_u: float = math.wall_u(expected_wall, room_two_lamps[0].node.global_position.x, room_two_lamps[0].node.global_position.z, -34.0)
		var receiver_point: Vector3 = math.u_to_world(receiver_u, -34.0).position
		receiver_point.y = 4.6
		assert((-room_two_light.global_basis.z).normalized().dot((receiver_point - room_two_light.global_position).normalized()) > 0.995, "The lamp should aim at each wall rather than perpendicular to it")
	var box = room.boxes[0]
	var box_start_z: float = box.node.position.z
	room.body.position = Vector3(-5.5, 0.08, -25.8)
	room._try_push(Vector3(0, 0, -1), 0.5)
	assert(box.node.position.z < box_start_z and room.projection_dirty, "Pushing the crate should change projected platform data")
	room._rebuild_projection()
	assert(room.shadow_platforms.size() == 2, "Both movable boxes should create projected stair platforms")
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
	assert(not room.room2_exit_open, "The physical body must not activate the raised shadow lever")
	room.physical_mode = false
	room.shadow_u = 23.0
	room.shadow_y = 0.0
	assert(not room._shadow_near_lever(2), "The raised lever must not be reachable from the floor")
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
	assert(room._shadow_near_lever(2), "The second lever should be reachable from the top projected crate platform")
	room._interact()
	assert(room.room2_exit_open, "The second shadow lever should open the exit")
	await physics_frame
	assert(room.room_two_door.position.y > 2.0 and room.room_two_door.get_node("DoorCollision").disabled, "The shadow lever should raise and unlock the final door")
	room.physical_mode = true
	room.body.position = Vector3(5.5, 0.08, -32.0)
	Input.action_press("move_forward")
	for frame in range(120):
		await process_frame
		if room.chapter_complete: break
	Input.action_release("move_forward")
	assert(room.chapter_complete and room.body.position.z < -34.5, "The body should walk through room two's opened exit")

	print("SOMBRA smoke checks passed: fixed camera, directed wall lamps, three flat receivers, raised grate, crate-shadow steps, and locked final door.")
	room.free()
	for frame in range(35): await process_frame
	quit(0)

func _lamps_in_room(room: Node, room_num: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for lamp in room.lamps:
		var lamp_room := 1 if lamp.node.global_position.z > -12.0 else 2
		if lamp_room == room_num: result.append(lamp)
	return result

func _count_meshes(node: Node) -> int:
	var count := 1 if node is MeshInstance3D else 0
	for child in node.get_children(): count += _count_meshes(child)
	return count
