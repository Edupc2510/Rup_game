extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var math = load("res://scripts/shadow_projection.gd")
	var back := -10.0
	assert(is_equal_approx(math.wall_u("LEFT", -10.0, 10.0, back), 0.0))
	assert(is_equal_approx(math.wall_u("LEFT", -10.0, -10.0, back), 20.0))
	assert(is_equal_approx(math.wall_u("BACK", -10.0, -10.0, back), 20.0))
	assert(is_equal_approx(math.wall_u("BACK", 10.0, -10.0, back), 40.0))
	assert(is_equal_approx(math.wall_u("RIGHT", 10.0, -10.0, back), 40.0))
	assert(is_equal_approx(math.wall_u("RIGHT", 10.0, 10.0, back), 60.0))
	var room = load("res://scenes/main.tscn").instantiate()
	root.add_child(room)
	await process_frame
	await physics_frame
	assert(room.body != null)
	assert(room.grate != null and room.grate.get_child_count() > 0)
	var asset = load("res://assets/main_character.glb").instantiate()
	var mesh_count := _count_meshes(asset)
	assert(mesh_count > 0, "Imported GLB must render at least one mesh")
	print("GLB mesh instances: ", mesh_count)
	_print_asset_info(asset)
	asset.free()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.38
	capsule.height = 1.45
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.transform = Transform3D(Basis.IDENTITY, Vector3(0, 1.0, 0))
	query.collide_with_bodies = true
	var grate_hits: Array = room.get_world_3d().direct_space_state.intersect_shape(query, 16)
	assert(not grate_hits.is_empty(), "The body capsule must collide with the grate")
	room.body.position = Vector3(-8.2, 0.08, 5.0)
	room._interact()
	room._rebuild_projection()
	assert(not room._shadow_near_lever(1), "The body cannot directly use the shadow-only lever")
	room._toggle_shadow()
	assert(room.shadow_deployed and not room.physical_mode, "Lit nearby lantern should permit shadow control")
	Input.action_press("move_right")
	for frame in range(375): room._update_shadow(1.0 / 60.0)
	Input.action_release("move_right")
	assert(absf(room.shadow_u - 30.0) < 0.6, "Shadow should traverse all three connected wall surfaces")
	assert(room._shadow_near_lever(1), "The shadow should be able to reach the far wall lever")
	room._interact()
	assert(room.door_open, "Shadow lever should open the room one door")
	room.shadow_u = 59.5
	room._process(0.016)
	assert(not room.shadow_deployed, "Leaving the illuminated route should recall the shadow")
	room.body.position = Vector3(5.5, 0.08, -9.5)
	Input.action_press("move_forward")
	for frame in range(360):
		await process_frame
		if room.room_index == 2: break
	Input.action_release("move_forward")
	print("Room one opened passage reached.")
	assert(room.room_index == 2 and room.body.position.z < -14.2, "The physical body should walk through the opened passage into room two")
	room._rebuild_projection()
	assert(room.shadow_zones.size() >= 4, "Room two should preserve the connected three-wall route")
	assert(room.shadow_platforms.size() >= 1, "Room two crate should generate a logical projected platform")
	room._toggle_shadow()
	assert(room.shadow_deployed, "Room two receiving surfaces should accept deployment from the passage")
	room._recall_shadow("test")
	var box = room.boxes[0]
	var box_start_z: float = box.node.position.z
	room.body.position = Vector3(-2.0, 0.08, -24.2)
	room._try_push(Vector3(0, 0, -1), 0.5)
	assert(box.node.position.z < box_start_z and room.projection_dirty, "Pushing a crate should dirty its projected shadow")
	var movable_lamp = null
	for item in room.lamps:
		if item.node.name == "MoveableLantern": movable_lamp = item; break
	assert(movable_lamp != null)
	room.body.position = movable_lamp.node.position + Vector3(0, 0, 1.0)
	room._interact()
	assert(movable_lamp.wall == "BACK", "The room two lantern should rotate to another receiver")
	room._rebuild_projection()
	assert(room.shadow_platforms.size() >= 1, "The rotated lantern should retain a valid projected platform route")
	assert(not room._shadow_near_lever(2), "The physical body cannot activate the room two mechanism")
	room.shadow_deployed = true
	room.physical_mode = false
	room.shadow_visual.visible = true
	room.shadow_u = 30.0
	room.shadow_y = 0.0
	assert(room._shadow_near_lever(2), "The room two shadow should reach its far wall mechanism")
	room._interact()
	assert(room.room2_exit_open, "The room two shadow mechanism should unlock the exit")
	room.physical_mode = true
	room.body.position = Vector3(5.5, 0.08, -32.0)
	Input.action_press("move_forward")
	for frame in range(100):
		await process_frame
		if room.chapter_complete: break
	Input.action_release("move_forward")
	assert(room.chapter_complete and room.body.position.z < -34.5, "The body should walk through the second opened door to finish the chapter")
	print("Projection zones: ", room.shadow_zones.size(), "; platform rectangles: ", room.shadow_platforms.size())
	print("SOMBRA smoke checks passed.")
	room.free()
	for frame in range(35): await process_frame
	quit(0)

func _count_meshes(node: Node) -> int:
	var count := 1 if node is MeshInstance3D else 0
	for child in node.get_children(): count += _count_meshes(child)
	return count

func _print_asset_info(node: Node) -> void:
	if node is MeshInstance3D:
		print("GLB mesh AABB: ", (node as MeshInstance3D).get_aabb())
	if node is Skeleton3D: print("GLB skeleton: ", node.name)
	if node is AnimationPlayer:
		print("GLB animation count: ", node.get_animation_list().size())
	for child in node.get_children(): _print_asset_info(child)
