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
	var imported_character = load("res://assets/main_character.glb").instantiate()
	assert(_count_meshes(imported_character) > 0, "The imported character must contain a mesh")
	imported_character.free()
	var room_one_lamps := _lamps_in_room(room, 1)
	assert(room_one_lamps.size() == 1, "Room one must contain one usable lamp")
	assert(not room_one_lamps[0].lit, "The room one lamp must start off")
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
	assert(room.shadow_zones.size() == 1, "The first lamp should create exactly one illumination area")
	var first_zone: Dictionary = room.shadow_zones[0]
	assert(is_equal_approx(first_zone.u_max - first_zone.u_min, 6.0))
	assert(is_equal_approx(first_zone.y_max - first_zone.y_min, 6.0), "The first projection must be square")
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
	room.body.position = room_two_lamps[0].node.position + Vector3(0, 0, 1.0)
	room._interact()
	room._rebuild_projection()
	assert(room_two_lamps[0].wall == "BACK")
	var box = room.boxes[0]
	var box_start_z: float = box.node.position.z
	room.body.position = Vector3(-2.0, 0.08, -23.0)
	room._try_push(Vector3(0, 0, -1), 0.5)
	assert(box.node.position.z < box_start_z and room.projection_dirty, "Pushing the crate should change projected platform data")
	room._rebuild_projection()
	assert(not room.shadow_platforms.is_empty(), "The box shadow should create a traversable platform inside the active square")
	assert(not room._shadow_near_lever(2), "The physical body cannot activate the room two mechanism")
	room.shadow_deployed = true
	room.physical_mode = false
	room.shadow_visual.visible = true
	room.shadow_u = 22.5
	room.shadow_y = 0.0
	assert(room._shadow_near_lever(2), "The second lever should be reachable from its illuminated square")
	room._interact()
	assert(room.room2_exit_open, "The second shadow lever should open the exit")
	room.physical_mode = true
	room.body.position = Vector3(5.5, 0.08, -32.0)
	Input.action_press("move_forward")
	for frame in range(120):
		await process_frame
		if room.chapter_complete: break
	Input.action_release("move_forward")
	assert(room.chapter_complete and room.body.position.z < -34.5, "The body should walk through room two's opened exit")

	print("SOMBRA smoke checks passed: single lit square, shadow bounds, lifted grate, and both room exits.")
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
