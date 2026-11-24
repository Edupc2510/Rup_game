extends SceneTree
## Plays the whole chapter through the real game loop with simulated key presses, from the
## UNNAMED title screen to picking up the star fragment: room one (grate lever), room two (crate
## stair), room three (two lanterns, crates, pressure plate, two-wall shadow path, pillar lever),
## the restart with R, and the ending. Run:
##   Godot --headless --path . --script res://tests/chapter_playthrough.gd

const KEYS := ["move_forward", "move_back", "move_left", "move_right"]

var game: Node
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, label: String) -> void:
	if condition: print("  ok  ", label)
	else:
		failures += 1
		printerr("  FAIL ", label)

func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await process_frame
	await process_frame
	game = current_scene
	# ---- Title screen ---------------------------------------------------------------------------
	print("Title")
	_check(not game.game_started and game.title_layer != null, "UNNAMED title screen is shown first")
	for i in range(30): await process_frame
	_check(game.body.global_position.is_equal_approx(game._room(1).get_spawn_position()), "The body waits at the spawn while the title is up")
	await _tap("jump")
	_check(game.game_started, "Space starts the game")
	for i in range(20): await physics_frame

	# ---- Room one -------------------------------------------------------------------------------
	print("Room one")
	var lever_one: SombraLever = _lever_in(1)
	_check(lever_one.projected and _lever_in(2).projected, "Rooms one and two use physical pillar levers")
	await _walk_to(Vector2(-1.0, 8.0))
	await _tap("interact")
	_check(game.shadow_zones.size() == 1, "E lights the first lantern")
	await _walk_path([Vector2(0.6, 8.0), Vector2(0.6, 4.6), Vector2(-1.0, 4.6)])
	await _tap("shadow_switch")
	_check(game.shadow_deployed and not game.physical_mode, "Q releases the shadow onto the lit wall")
	for i in range(40): await physics_frame
	if lever_one.projected: _check(game.lever_shadows.size() == 1, "The lantern casts the lever's silhouette on the wall")
	_check(game._lever_in_reach() == lever_one, "The shadow reaches the lever's projected silhouette")
	await _tap("interact")
	_check(lever_one.is_active, "E pulls the projected lever")
	for i in range(80): await physics_frame
	_check(game.get_node("Rooms/01_The_Awakening/ImpassableIronGrate").is_open, "The grate rises")
	if lever_one.projected: _check(absf(lever_one.get_node("LeverHandle").rotation.z + 0.6) < 0.05, "The physical lever turned with its shadow")
	await _tap("shadow_switch")
	_check(game.physical_mode, "Q returns to the body")
	await _walk_path([Vector2(0.0, 3.0), Vector2(5.5, 3.0), Vector2(5.5, -13.0)])
	await _walk_until(func() -> bool: return game.room_index == 2, "move_forward", 200)
	_check(game.room_index == 2, "The body walks into room two")

	# ---- Room two -------------------------------------------------------------------------------
	print("Room two")
	var lamp_two: SombraLantern = game.get_node("Rooms/02_The_Manipulation_of_Light/MoveableLantern")
	var small: SombraMovableBox = game.get_node("Rooms/02_The_Manipulation_of_Light/PushableCrate")
	var door_two: SombraGate = game.get_node("Rooms/02_The_Manipulation_of_Light/SealedDoor_2")
	await _walk_path([Vector2(5.5, -21.0), Vector2(-6.0, -21.0), Vector2(-6.0, -22.2)])
	await _tap("interact")
	_check(lamp_two.facing == "BACK", "E turns the room-two lantern to the BACK wall")
	await _walk_path([Vector2(-1.0, -22.0), Vector2(3.0, -22.0), Vector2(3.0, -27.0), Vector2(2.6, -27.0)])
	await _hold_until(func() -> bool: return small.position.x <= -5.4, "move_left", 900)
	_check(small.position.x <= -5.3, "The small crate is pushed next to the tall one")
	await _walk_path([Vector2(small.position.x + 1.4, -25.2), Vector2(-3.0, -25.2), Vector2(-7.1, -25.2)])
	await _tap("shadow_switch")
	_check(game.shadow_deployed and game._wall_at(game.shadow_u) == "BACK", "The shadow is released onto the BACK square")
	await _climb_to(func() -> bool: return game._lever_in_reach() != null, 600)
	_check(game._lever_in_reach() != null, "The shadow climbs the crate shadows to the lever")
	await _tap("interact")
	for i in range(80): await physics_frame
	_check(door_two.is_open, "The room-two lever opens the door")
	await _tap("shadow_switch")
	await _walk_path([Vector2(game.body.global_position.x, -24.0), Vector2(5.5, -24.0), Vector2(5.5, -36.0)])
	await _walk_until(func() -> bool: return game.room_index == 3, "move_forward", 200)
	_check(game.room_index == 3, "Room two's door leads into room three")
	for divider in get_nodes_in_group("room_divider"):
		if not divider.visible:
			_check(false, "Divider %s stays visible in room three" % divider.name)
			break
	_check(game.camera.global_position.z < -34.5, "The room-three camera stays on its side of the wall")

	# ---- Room three -----------------------------------------------------------------------------
	print("Room three")
	var room3: Node = game.get_node("Rooms/03_The_Meeting_of_Two_Lights")
	var puzzle: Node = room3.get_node("Puzzle")
	var lamp_back: SombraLantern = puzzle.get_node("BackWallLantern")
	var lamp_left: SombraLantern = puzzle.get_node("LeftWallLantern")
	var tall: SombraMovableBox = puzzle.get_node("TallCrate")
	var crate_a: SombraMovableBox = puzzle.get_node("Crate_A")
	var column: SombraLiftColumn = puzzle.get_node("LiftColumn")
	var lever_three: SombraLever = column.get_node("PillarLever_3")
	var gate: SombraGate = puzzle.get_node("RailingGate")
	var door_three: SombraGate = room3.get_node("SealedDoor_3")
	_check(game.shadow_zones.size() == 2, "Both room-three lanterns light their own wall")
	_check(_zone_on("LEFT").u_max < 19.0 and _zone_on("BACK").u_min > 21.0, "At first neither light reaches the corner")
	_check(game.lever_shadows.size() == 1 and game.lever_shadows[0].y > 6.5, "The lever's shadow sits high on the BACK wall, out of reach")
	# 1. The BACK lantern slides along the railing until the stop post.
	await _walk_path([Vector2(5.5, -46.0), Vector2(2.6, -46.0), Vector2(2.6, -55.05)])
	await _hold_until(func() -> bool: return lamp_back.position.x < -5.2, "move_left", 1200)
	_check(lamp_back.position.x < -4.99 and lamp_back.position.x > -5.2, "The BACK lantern stops at its post (x = %.2f)" % lamp_back.position.x)
	_check(absf(lamp_back.position.z + 55.2) < 0.05, "It stays against the railing")
	_check(is_equal_approx(_zone_on("BACK").u_min, 20.0), "Its square now reaches the corner")
	# R restarts the room: everything returns.
	await _tap("restart_room")
	await physics_frame
	_check(is_equal_approx(lamp_back.position.x, 1.5) and is_equal_approx(_zone_on("BACK").u_min, 26.5), "R restores the room (lantern back in place)")
	_check(game.body.global_position.distance_to(room3.get_spawn_position()) < 0.3, "R returns the body to the room-three spawn")
	await _walk_path([Vector2(2.6, game.body.global_position.z), Vector2(2.6, -55.05)])
	await _hold_until(func() -> bool: return lamp_back.position.x < -5.2, "move_left", 1200)
	# 2. The LEFT lantern rides its track toward the back wall.
	await _walk_path([Vector2(game.body.global_position.x, -43.0), Vector2(-2.0, -43.0)])
	await _hold_until(func() -> bool: return lamp_left.position.z < -53.6, "move_forward", 1200)
	_check(lamp_left.position.z < -53.5 and absf(lamp_left.position.x + 2.0) < 0.3, "The LEFT lantern is pushed along its track (z = %.2f)" % lamp_left.position.z)
	_check(is_equal_approx(_zone_on("LEFT").u_max, 20.0), "Its square now reaches the corner too")
	await _walk_until(func() -> bool: return game.body.global_position.z > -43.2, "move_back", 400)
	# 3. Tall crate against the railing, small crate against the tall one.
	await _walk_path([Vector2(-4.3, -42.4), Vector2(-7.0, -42.4)])
	await _hold_until(func() -> bool: return tall.position.z < -54.6, "move_forward", 1500)
	_check(tall.position.z < -54.5, "The tall crate stops at the railing (z = %.2f)" % tall.position.z)
	await _walk_path([Vector2(-5.2, game.body.global_position.z), Vector2(-5.2, -39.0), Vector2(-8.5, -39.0)])
	await _hold_until(func() -> bool: return crate_a.position.z < -52.8, "move_forward", 1500)
	_check(crate_a.position.z < -52.7, "The small crate stops against the tall one (z = %.2f)" % crate_a.position.z)
	# 4. The body stands on the pressure plate: the column sinks.
	await _walk_path([Vector2(-5.0, game.body.global_position.z + 0.6), Vector2(-5.0, -51.5)])
	for i in range(150): await physics_frame
	_check(puzzle.get_node("PressurePlate").is_pressed and column.is_active, "Standing on the plate lowers the column")
	_check(game.lever_shadows.size() == 1 and absf(game.lever_shadows[0].y - 5.32) < 0.05, "The lever's shadow came down with it")
	# 5. The shadow crosses from the LEFT wall to the BACK wall and pulls the lever.
	await _tap("shadow_switch")
	_check(game.shadow_deployed and game._wall_at(game.shadow_u) == "LEFT", "From the plate the shadow is released on the LEFT wall")
	var crossed := [false]
	await _climb_to(func() -> bool:
		if game._wall_at(game.shadow_u) == "BACK" and game.shadow_y > 4.0: crossed[0] = true
		return game._lever_in_reach() == lever_three, 900)
	_check(crossed[0], "The shadow crossed the corner onto the BACK wall along the crate stack")
	_check(game._lever_in_reach() == lever_three and game.shadow_y > 4.9, "The shadow stands on the column's shadow under the lever")
	await _tap("interact")
	for i in range(100): await physics_frame
	_check(lever_three.is_active and gate.is_open and door_three.is_open, "The pillar lever opens the railing gate and the door")
	await _tap("shadow_switch")
	# 6. To the final room.
	await _walk_path([Vector2(-5.0, -43.0), Vector2(7.0, -43.0), Vector2(7.0, -56.6), Vector2(5.5, -56.6), Vector2(5.5, -60.0)])
	await _walk_until(func() -> bool: return game.room_index == 4, "move_forward", 200)
	_check(game.room_index == 4, "The door leads to the final room")

	# ---- The fragment ---------------------------------------------------------------------------
	print("Fragment")
	var star: SombraStarFragment = game.get_node("Rooms/04_The_Fragment/StarFragment")
	await _walk_path([Vector2(5.5, -70.0), Vector2(1.6, -70.0), Vector2(1.6, -73.0)])
	await _walk_until(func() -> bool: return game.ending, "move_left", 200)
	_check(game.ending and star.is_collected, "Touching the fragment picks it up")
	await create_timer(9.0).timeout
	_check(game.ending_ready and game.ending_layer != null, "The ending screen appears")
	_check(not star.get_node("Fragment").visible, "The fragment is gone")
	var before: Vector3 = game.body.global_position
	Input.action_press("move_right")
	for i in range(30): await physics_frame
	Input.action_release("move_right")
	_check(game.body.global_position.is_equal_approx(before), "Controls stop during the ending")
	print("Chapter playthrough: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)

# ---------------------------------------------------------------- input helpers
func _tap(action: String) -> void:
	Input.action_press(action)
	await process_frame
	await physics_frame
	Input.action_release(action)
	await process_frame
	await physics_frame

func _release_all() -> void:
	for key in KEYS: Input.action_release(key)

## Walks to (x, z) with camera-relative keys (camera at its default angle: W = -z, D = +x).
func _walk_to(target: Vector2, tolerance := 0.12, max_frames := 1200) -> bool:
	for i in range(max_frames):
		var p: Vector3 = game.body.global_position
		var d := Vector2(target.x - p.x, target.y - p.z)
		if absf(d.x) <= tolerance and absf(d.y) <= tolerance:
			_release_all()
			return true
		for key in KEYS: Input.action_release(key)
		if d.x > tolerance: Input.action_press("move_right")
		elif d.x < -tolerance: Input.action_press("move_left")
		if d.y > tolerance: Input.action_press("move_back")
		elif d.y < -tolerance: Input.action_press("move_forward")
		await physics_frame
	_release_all()
	printerr("    walk_to %s stalled at %s" % [target, game.body.global_position])
	return false

## Waypoints walked one leg at a time (each leg along one axis keeps clear of crates).
func _walk_path(points: Array) -> void:
	for point in points: await _walk_to(point)

func _walk_until(done: Callable, key: String, max_frames: int) -> void:
	Input.action_press(key)
	for i in range(max_frames):
		if done.call(): break
		await physics_frame
	Input.action_release(key)

## Holds a key (pushing whatever is in front) until `done` or until nothing moves any more.
func _hold_until(done: Callable, key: String, max_frames: int) -> void:
	Input.action_press(key)
	var still := 0
	var last: Vector3 = game.body.global_position
	for i in range(max_frames):
		if done.call(): break
		await physics_frame
		still = still + 1 if game.body.global_position.distance_to(last) < 0.0005 else 0
		last = game.body.global_position
		if still > 90: break
	Input.action_release(key)
	for i in range(3): await physics_frame

## Shadow climbing like a player: hold D, jump in front of a higher shadow or at a ledge's end.
func _climb_to(done: Callable, max_frames: int) -> void:
	Input.action_press("move_right")
	for i in range(max_frames):
		if done.call(): break
		var feet: float = game.shadow_y
		var right: float = game.shadow_u + game.SHADOW_WIDTH * 0.5
		var want_jump := false
		if game.shadow_grounded:
			for platform in game.shadow_platforms:
				# A taller shadow just ahead: jump onto it.
				if platform.u_min >= right - 0.05 and platform.u_min - right < 0.35 and platform.y_max > feet + 0.05: want_jump = true
				# Standing on a shadow and about to run off its end with a gap ahead: leap.
				if absf(platform.y_max - feet) < 0.02 and game.shadow_u > platform.u_max - 0.05 and game.shadow_u < platform.u_max + 0.4 and not _floor_ahead(feet, platform.u_max): want_jump = true
		if want_jump: Input.action_press("jump")
		else: Input.action_release("jump")
		await physics_frame
	Input.action_release("jump")
	Input.action_release("move_right")
	for i in range(30): await physics_frame

func _floor_ahead(feet: float, from_u: float) -> bool:
	for platform in game.shadow_platforms:
		if absf(platform.y_max - feet) < 0.02 and platform.u_min <= from_u + 0.1 and platform.u_max > from_u + 0.1: return true
	return false

func _lever_in(room_num: int) -> SombraLever:
	for lever in game.levers:
		if game._room_index_of(lever.global_position.z) == room_num: return lever
	return null

func _zone_on(wall: String) -> Dictionary:
	for zone in game.shadow_zones:
		if game._wall_at((zone.u_min + zone.u_max) * 0.5) == wall: return zone
	return {}
