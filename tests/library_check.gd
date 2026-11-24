extends SceneTree
## Checks every scenes/library/ object standalone, then plays the library test room:
## static lantern -> shadow -> lever opens grate -> rotate movable lantern -> push crate into a
## shadow stair -> high lever lights a lantern -> restart. Run with:
## Godot --headless --path . --script res://tests/library_check.gd

const LIB := "res://scenes/library/"

var failures := 0

func _check(condition: bool, label: String = "unnamed check") -> void:
	if not condition:
		failures += 1
		push_error("LIBRARY CHECK FAILED: " + label)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	await _check_standalone_objects()
	await _check_test_room()
	for frame in range(10): await process_frame
	if failures > 0:
		print("SOMBRA library checks FAILED: %d" % failures)
		quit(1)
		return
	print("SOMBRA library checks passed: 6 priority objects standalone + test room puzzle, duplicate, decorative crate, restart.")
	quit(0)

func _check_standalone_objects() -> void:
	var holder := Node3D.new()
	root.add_child(holder)

	var static_lantern := _spawn(holder, "Static_Lanterns/static_lantern.tscn") as SombraLantern
	_check(static_lantern != null, "Static lantern root must use SombraLantern")
	_check(static_lantern.interaction == SombraLantern.Interaction.TOGGLE and not static_lantern.pushable and not static_lantern.lit)
	_check(static_lantern.get_light() is SpotLight3D and static_lantern.get_beam() != null and _has_box_collision(static_lantern))
	_check(is_zero_approx(static_lantern.position.length()), "Library scenes must not carry a baked world position")
	static_lantern.lit = true
	_check((static_lantern.get_node("Ember") as MeshInstance3D).material_override == static_lantern.ember_lit_material, "Lighting a lantern should switch its ember material")
	static_lantern.set_mechanism_active(false)
	_check(not static_lantern.lit, "Levers drive lanterns through set_mechanism_active")

	var movable_lantern := _spawn(holder, "Movable_Lanterns/movable_lantern.tscn") as SombraLantern
	_check(movable_lantern != null and movable_lantern.pushable and movable_lantern.interaction == SombraLantern.Interaction.ROTATE and movable_lantern.lit)
	_check(movable_lantern.is_in_group("pushable"), "A pushable lantern joins the push system")
	movable_lantern.rotate_facing()
	_check(movable_lantern.facing == "BACK", "Rotation cycles LEFT -> BACK")

	var decorative := _spawn(holder, "Decorative_Boxes/decorative_crate.tscn")
	_check(decorative is StaticBody3D and not (decorative is SombraMovableBox) and decorative.get_script() == null, "Decorative crates have collision but no gameplay script")
	_check(_has_box_collision(decorative) and not decorative.is_in_group("pushable"))

	var crate := _spawn(holder, "Movable_Boxes/movable_crate.tscn") as SombraMovableBox
	var crate_bounds := crate.get_collision_aabb()
	_check(crate.is_in_group("pushable") and crate_bounds.size.is_equal_approx(Vector3(1.8, 1.4, 1.8)), "Movable crate keeps its 1.8 x 1.4 x 1.8 collision")
	_check(absf(crate_bounds.position.y) < 0.01, "Crate pivots sit on the floor so dropping one at y = 0 rests on the ground")
	var tall := _spawn(holder, "Movable_Boxes/movable_crate_tall.tscn") as SombraMovableBox
	_check(is_equal_approx(tall.get_collision_aabb().size.y, 3.2) and absf(tall.get_collision_aabb().position.y) < 0.01, "Tall crate is 3.2 high and rests on the floor")
	crate.rotation.y = PI * 0.5
	crate.scale = Vector3(1.0, 1.0, 2.0)
	await physics_frame
	_check(is_equal_approx(crate.get_collision_aabb().size.x, 3.6), "Size follows rotation and scale set in the editor")

	var grate := _spawn(holder, "Gates/iron_grate.tscn") as SombraGate
	var door := _spawn(holder, "Gates/sealed_door.tscn") as SombraGate
	for gate in [grate, door]:
		_check(gate != null and _has_box_collision(gate))
		var shape := _first_shape(gate)
		gate.open()
		await physics_frame
		_check(gate.is_open and shape.disabled, "An open gate stops blocking")
		gate.reset_state()
		_check(not gate.is_open and not shape.disabled and is_zero_approx(gate.position.y), "Reset closes the gate in place")
	_check(absf(_aabb_of_shape(grate).position.y) < 0.05 and absf(_aabb_of_shape(door).position.y) < 0.05, "Gate pivots sit on the floor")

	var lever := _spawn(holder, "Levers/shadow_lever.tscn") as SombraLever
	lever.targets = [lever.get_path_to(grate), lever.get_path_to(static_lantern)]
	_check(lever.activate() and grate.is_open and static_lantern.lit, "A lever drives every target: gates and lights")
	_check(not lever.activate(), "One-shot levers cannot be pulled twice")
	lever.reset_state()
	lever.one_shot = false
	lever.activate()
	lever.activate()
	_check(not lever.is_active and not static_lantern.lit and not grate.is_open, "Toggle levers switch their targets back")

	var floor_piece := _spawn(holder, "Environment/stone_floor.tscn")
	_check(absf(_aabb_of_shape(floor_piece).end.y) < 0.01, "Floor tiles have their walking surface at y = 0")
	var wall := _spawn(holder, "Environment/receiver_wall.tscn")
	_check(wall.get_node("WallSurface").get_meta("receiver_wall") == "AUTO" and _has_box_collision(wall))
	holder.free()

func _check_test_room() -> void:
	var scene: Node3D = load("res://scenes/test/library_test_room.tscn").instantiate()
	# Duplicating a library object (Ctrl+D in the editor) must give a second working object.
	var extra := scene.get_node("TestRoom/MovableCrate").duplicate() as SombraMovableBox
	extra.name = "MovableCrateCopy"
	extra.position = Vector3(-4.0, 0, -2.0)
	scene.get_node("TestRoom").add_child(extra)
	root.add_child(scene)
	await process_frame
	await physics_frame
	var game = scene
	var room_node := scene.get_node("TestRoom")
	var static_lantern: SombraLantern = room_node.get_node("StaticLantern")
	var movable_lantern: SombraLantern = room_node.get_node("MovableLantern")
	var reward: SombraLantern = room_node.get_node("RewardLantern")
	var grate: SombraGate = room_node.get_node("IronGrate")
	var grate_lever: SombraLever = room_node.get_node("GrateLever")
	var light_lever: SombraLever = room_node.get_node("LightLever")
	var crate: SombraMovableBox = room_node.get_node("MovableCrate")
	_check(game.rooms.size() == 1 and game.lamps.size() == 3 and game.boxes.size() == 3 and game.gates.size() == 1 and game.levers.size() == 2, "The controller discovers every library object, including the duplicate")
	_check(Vector2(game.body.global_position.x, game.body.global_position.z).is_equal_approx(Vector2(0, 7.5)), "The body spawns at the room spawn point")
	_check(game.get_tree().get_nodes_in_group("room_wall_BACK").size() > 0 and game.get_tree().get_nodes_in_group("room_wall_LEFT").size() > 0, "AUTO receiver walls are classified")

	# 1. Static lantern (E toggles) -> shadow -> low lever opens the grate. The body casts only
	# when it stands between the lantern (z = 6) and the BACK wall.
	game.body.position = Vector3(-5, 0.08, 7.6)
	await physics_frame
	game._interact()
	game._rebuild_projection()
	_check(static_lantern.lit and game.shadow_zones.size() == 2, "E lights the static lantern and adds its light square (the movable lantern starts lit)")
	for platform in game.shadow_platforms:
		_check(not (platform.u_min < 23.5 and platform.u_max > 21.5), "Decorative crates never project shadow platforms")
	# The duplicated crate (x = -4) throws its silhouette where the body stands: that spot is
	# occupied, so the shadow is NOT released on top of the crate.
	game.body.position = Vector3(-4.2, 0.08, 4.6)
	await physics_frame
	game._toggle_shadow()
	_check(not game.shadow_deployed and game.physical_mode, "The shadow is never released on top of a crate's silhouette")
	game.body.position = Vector3(-5.6, 0.08, 4.6)
	await physics_frame
	game._toggle_shadow()
	_check(game.shadow_deployed and absf(game.shadow_u - (30.0 + game.body.global_position.x)) < 0.05, "The shadow appears on a free spot of the lit BACK square")
	_check(game._lever_in_reach() == grate_lever, "The low lever is in reach of the floor-level shadow")
	game._interact()
	await physics_frame
	_check(grate.is_open and grate_lever.is_active and _first_shape(grate).disabled, "The lever opens the grate")
	game._toggle_shadow()
	_check(game.physical_mode)
	game.body.position = Vector3(0, 0.08, 4.5)
	Input.action_press("move_forward")
	for frame in range(60): await physics_frame
	Input.action_release("move_forward")
	_check(game.body.position.z < 2.0, "The body walks through the opened grate")

	# 2. Movable lantern: E rotates LEFT -> BACK.
	game.body.position = Vector3(4, 0.08, 0.4)
	await physics_frame
	game._interact()
	game._rebuild_projection()
	_check(movable_lantern.facing == "BACK" and game.shadow_zones.size() == 2, "E rotates the movable lantern onto the BACK wall")

	# 3. Push the small crate along +X until it meets the tall crate, forming a shadow stair.
	for step in range(200):
		if crate.position.x >= 4.1: break
		game.body.position = Vector3(crate.position.x - 1.3, 0.08, -5.0)
		game._try_push(Vector3(1, 0, 0), 1.0 / 60.0)
		await physics_frame
	_check(crate.position.x >= 4.05 and is_equal_approx(crate.position.z, -5.0), "The functional crate is pushable along one axis")
	game._rebuild_projection()
	var has_low := false
	var has_high := false
	for platform in game.shadow_platforms:
		if platform.u_min > 29.0 and absf(platform.y_max - 1.4) < 0.01: has_low = true
		if platform.u_min > 29.0 and absf(platform.y_max - 3.2) < 0.01: has_high = true
	_check(has_low and has_high, "Both functional crates project climbable platforms")

	# 4. Climb the stair as the shadow and pull the high lever, which lights the reward lantern.
	game.body.position = Vector3(2.0, 0.08, -8.5)
	await physics_frame
	game._toggle_shadow()
	_check(game.shadow_deployed and not game.physical_mode)
	game.shadow_u = 32.6
	game.shadow_y = 0.0
	Input.action_press("move_right")
	Input.action_press("jump")
	for frame in range(42): await physics_frame
	Input.action_release("jump")
	_check(is_equal_approx(game.shadow_y, 1.4), "The shadow lands on the small crate's projection")
	Input.action_press("jump")
	for frame in range(24): await physics_frame
	Input.action_release("jump")
	Input.action_release("move_right")
	for frame in range(10): await physics_frame
	_check(game.shadow_y >= 3.15, "The shadow reaches the tall crate's projection")
	_check(game._lever_in_reach() == light_lever, "The high lever is in reach from the top of the stair")
	game._interact()
	game._rebuild_projection()
	_check(reward.lit and game.shadow_zones.size() == 3, "The high lever lights the reward lantern (light mechanism)")
	game._interact()
	_check(not reward.lit, "A non one-shot lever toggles its light back off")

	# 5. Decorative crate collides with the body but is not pushable.
	var decor: Node3D = room_node.get_node("DecorativeCrate")
	var decor_start := decor.global_position
	game.physical_mode = true
	game.body.position = Vector3(decor_start.x + 1.3, 0.08, decor_start.z)
	await physics_frame
	_check(not game._try_push(Vector3(-1, 0, 0), 1.0 / 60.0) and decor.global_position.is_equal_approx(decor_start), "Decorative crates cannot be pushed")

	# 6. R restores every object of the room.
	game._restart_room()
	await physics_frame
	_check(not grate.is_open and not _first_shape(grate).disabled and not grate_lever.is_active and not light_lever.is_active)
	_check(crate.position.is_equal_approx(Vector3(1.5, 0, -5)) and not static_lantern.lit and movable_lantern.facing == "LEFT" and movable_lantern.lit and not reward.lit, "Restart restores crates and lanterns")
	_check(Vector2(game.body.global_position.x, game.body.global_position.z).is_equal_approx(Vector2(0, 7.5)), "Restart returns the body to the spawn point")
	scene.free()

func _spawn(parent: Node, path: String) -> Node3D:
	var node := (load(LIB + path) as PackedScene).instantiate() as Node3D
	parent.add_child(node)
	return node

func _first_shape(body: Node) -> CollisionShape3D:
	for child in body.get_children():
		if child is CollisionShape3D: return child
	return null

func _has_box_collision(body: Node) -> bool:
	var shape := _first_shape(body)
	return shape != null and shape.shape is BoxShape3D

func _aabb_of_shape(body: Node3D) -> AABB:
	return SombraMovableBox.collision_aabb(body)
