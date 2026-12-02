extends "res://tests/level_design_check.gd"
## Iteration 9: plays the body tutorial (references/Level Design: «Level Design 2.pdf» + .docx)
## with simulated input. The body WALKS every route (autopilot between corridor points, never
## teleported inside a room) and pushes every crate with the keys, so the test also proves the
## maze and the strip are passable.
##   Godot --headless --path . --script res://tests/tutorial_cuerpo_check.gd [-- --only=room2|room3]

var rooms_node: Node

func _run() -> void:
	state = root.get_node("GameState")
	state.transitioning = false
	state.entry_point = ""
	change_scene_to_file(state.SEQUENCES["body_tutorial"])
	await process_frame
	await process_frame
	await physics_frame
	game = current_scene
	state.current_sequence = "body_tutorial"
	rooms_node = game.get_node("Rooms")
	var only := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="): only = arg.trim_prefix("--only=")
	await _start()
	if only == "" or only == "room1": await _room_1()
	if only == "room2": game._through_side_exit(rooms_node.get_node("02_ElLaberinto/Entrada/Entry")); await _frames(40)
	if only == "" or only == "room2": await _room_2()
	if only == "room3": game._through_side_exit(rooms_node.get_node("03_ElAlmacen/Entrada/Entry")); await _frames(40)
	if only == "" or only == "room3": await _room_3()
	print("Body tutorial check: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)

func _r(path: String) -> Node:
	return rooms_node.get_node(path)

## Walks the body through room-local points (x, z) of the room centred at cz. False if it died
## or got stuck on the way.
func _route(points: Array, cz: float) -> bool:
	for p in points:
		var target := Vector3(p.x, game.body.global_position.y, cz + p.y)
		if not await _walk_body_to(target, 900):
			print("    stuck or dead on the way to (%.2f, %.2f), at (%.2f, %.2f)" % [p.x, p.y, game.body.global_position.x, game.body.global_position.z - cz])
			return false
	return true

## Holds the key that pushes `crate` along `axis` until it reaches `target` (room-local). The body
## must already stand behind it.
func _push_to(crate: SombraMovableBox, axis: String, target: float, cz: float) -> bool:
	var cur := crate.global_position.x if axis == "x" else crate.global_position.z - cz
	var dir := signf(target - cur)
	var key := ("move_right" if dir > 0 else "move_left") if axis == "x" else ("move_back" if dir > 0 else "move_forward")
	Input.action_press(key)
	for i in range(600):
		await physics_frame
		cur = crate.global_position.x if axis == "x" else crate.global_position.z - cz
		if (target - cur) * dir <= 0.02 or game.dying: break
	Input.action_release(key)
	await _frames(10)
	var ok: bool = absf(target - cur) < 0.15 and not game.dying
	if not ok: print("    push %s %s -> %.2f stopped at %.2f" % [crate.name, axis, target, cur])
	return ok

## Waits until a cyclic smoke is off with at least `margin` seconds left.
func _until_off(h: SombraHazard, margin: float = 1.0) -> void:
	for i in range(900):
		if not h.is_active() and h.get_state() != "warning" and h._until_active() > margin: return
		await physics_frame

# ---------------------------------------------------------------------------------------------
func _start() -> void:
	print("Tutorial del cuerpo · inicio")
	_check(game.rooms.size() == 3, "Three rooms")
	_check(game.start_lying and game.input_locked, "The body starts lying on the floor, with no control")
	var art: Node3D = game.character_model.get_art()
	_check(art != null and art.rotation_degrees.z > 80.0, "It lies on its side")
	for i in range(600):
		if not game.input_locked: break
		await physics_frame
	_check(not game.input_locked and absf(art.rotation_degrees.z) < 1.0, "It gets up and the player takes control")
	await _frames(10)

func _room_1() -> void:
	print("Tutorial del cuerpo · sala 1: la caída")
	var cz := 0.0
	var r1: SombraRoom = _r("01_LaCaida")
	_check(r1.exit_side == "RIGHT" and not r1.shadow_allowed, "Room 1 is left on the right; no shadow")
	_check(r1.get_node_or_null("Suelo") is CSGPolygon3D and r1.get_node_or_null("RoomFloor") == null, "Its floor is the strip only (the rest is chasm)")
	var steady := true
	for n in ["HumoA", "HumoB", "HumoC"]:
		var h: SombraHazard = r1.get_node("Humos/%s/%s_0" % [n, n])
		steady = steady and h.active_time == 0.0 and h.is_active()
	_check(steady, "Smokes a, b, c blow without stopping")
	var d: SombraHazard = r1.get_node("Humos/HumoD/HumoD_0")
	var e: SombraHazard = r1.get_node("Humos/HumoE/HumoE_0")
	var f: SombraHazard = r1.get_node("Humos/HumoF/HumoF_0")
	_check(d.active_time > 0.0 and e.active_time > 0.0 and f.active_time > 0.0 and d.cycle_offset < e.cycle_offset and e.cycle_offset < f.cycle_offset, "Smokes d, e, f cycle one after the other")
	# The edge of the chasm stops the body.
	game.body.global_position = Vector3(-7.0, 0.1, 4.0)
	await _frames(5)
	Input.action_press("move_forward")
	await _frames(90)
	Input.action_release("move_forward")
	_check(game.body.global_position.z > 2.9 and game.body.global_position.y > -0.2, "The cliff edge stops the body (no fall into the chasm)")
	# Straight through smoke a: it burns.
	game.body.global_position = r1.get_spawn_position()
	await _frames(5)
	_check(not await _walk_body_to(Vector3(-1.0, 0.1, cz + 4.5), 600) and game.dying, "Walking straight into smoke a burns the body")
	for t in range(400):
		await physics_frame
		if not game.dying: break
	await _frames(30)
	game.body.global_position = r1.get_spawn_position()
	await _frames(5)
	# The slalom: under a, up between a and b, over the end of b, down between b and c, past c.
	var a0 := Vector2(-4.84, 2.33)
	var n := Vector2(0.6, 0.8)
	var u := Vector2(0.8, -0.6)
	var slalom := [Vector2(-6.0, 8.8), a0 + n * 6.0, a0 + n * 6.0 + u * 1.45, a0 + n * 1.5 + u * 1.45,
		a0 + n * 1.5 + u * 4.43, a0 + n * 6.8 + u * 4.43, a0 + n * 6.8 + u * 7.5, a0 + n * 4.0 + u * 7.5]
	_check(await _route(slalom, cz), "Room 1: the body weaves round smokes a, b and c")
	# The wave: cross each cyclic smoke while it is off.
	var crossed := true
	var spots := [[d, 10.16], [e, 12.56], [f, 14.96]]
	for s in spots:
		await _until_off(s[0], 1.2)
		var p: Vector2 = a0 + n * 4.0 + u * s[1]
		if not await _route([p], cz): crossed = false; break
	_check(crossed and not game.dying, "Room 1: it crosses d, e and f in turn")
	game.autopilot_target = Vector3(12.0, game.body.global_position.y, cz - 4.2)
	for i in range(300):
		await physics_frame
		if game.room_index == 2: break
	await _frames(40)
	_check(game.room_index == 2 and game.body.global_position.x < -7.5, "Out on the right of room 1, in on the left of room 2")

func _room_2() -> void:
	print("Tutorial del cuerpo · sala 2: el laberinto")
	var cz := -24.0
	var p := "02_ElLaberinto/Puzzle/"
	var h: SombraHazard = _r(p + "HumoH")
	var i: SombraHazard = _r(p + "HumoI")
	var j: SombraHazard = _r(p + "HumoJ")
	var k: SombraHazard = _r(p + "HumoK")
	_check(h.is_active() and i.is_active() and j.is_active() and k.is_active(), "Smokes h, i, j, k start on")
	var caja_a: SombraMovableBox = _r(p + "CajaA")
	_check(caja_a.get_collision_aabb().size.x < 1.2, "Crates are drawn 1 m wide (the small crate)")
	# Start zone: round the low walls to crate a; push it onto plate b.
	var to_a := [Vector2(-8.6, 8.8), Vector2(-6.45, 8.8), Vector2(-6.45, 6.3), Vector2(-4.5, 6.3), Vector2(-4.5, 8.9),
		Vector2(-2.5, 8.9), Vector2(-2.5, 6.2), Vector2(-0.6, 6.2), Vector2(-0.62, 9.35)]
	# Smoke h closes the way north until plate b is pressed.
	_check(await _route([Vector2(-8.6, 8.8), Vector2(-6.45, 8.8), Vector2(-6.45, 6.3)], cz), "The body walks to smoke h")
	_check(not await _walk_body_to(Vector3(-6.45, 0.1, cz + 4.0), 400) and game.dying, "Smoke h burns the body while it is on")
	for t in range(400):
		await physics_frame
		if not game.dying: break
	await _frames(30)
	_check(await _route(to_a, cz), "The body walks the start zone to crate a")
	_check(await _push_to(caja_a, "x", 1.5, cz), "Crate a pushed onto plate b")
	await _frames(10)
	_check(not h.is_active(), "Plate b switches smoke h off")
	# Through h, round to the top corridor, above crate c; push it onto plate d.
	var to_c := [Vector2(-0.6, 6.2), Vector2(-2.5, 6.2), Vector2(-2.5, 8.9), Vector2(-4.5, 8.9), Vector2(-4.5, 6.3),
		Vector2(-6.45, 6.3), Vector2(-6.45, 4.4), Vector2(-2.4, 4.0), Vector2(-2.4, -0.9), Vector2(-4.0, -1.5),
		Vector2(-4.0, -4.6), Vector2(-6.3, -4.6), Vector2(-6.3, -7.5), Vector2(-9.2, -7.5), Vector2(-9.2, -9.4), Vector2(-2.95, -9.4)]
	_check(await _route(to_c, cz), "Through h and round the maze to crate c")
	_check(await _push_to(_r(p + "CajaC"), "z", -7.2, cz), "Crate c pushed onto plate d")
	await _frames(10)
	_check(not i.is_active(), "Plate d switches smoke i off")
	# Back down, under the long wall, up through i, through the gap at the top to the right half.
	var to_e := [Vector2(-2.95, -9.4), Vector2(-9.2, -9.4), Vector2(-9.2, -7.5), Vector2(-6.3, -7.5), Vector2(-6.3, -4.6),
		Vector2(-4.0, -4.6), Vector2(-4.0, -3.5), Vector2(-0.5, -3.5), Vector2(-0.5, -8.6), Vector2(1.4, -8.6),
		Vector2(1.4, -9.4), Vector2(4.0, -9.4), Vector2(4.0, -6.5), Vector2(1.35, -6.5), Vector2(1.35, -4.0),
		Vector2(4.2, -4.0), Vector2(4.2, -1.6), Vector2(1.575, -1.6), Vector2(1.575, -0.62)]
	_check(await _route(to_e, cz), "Through i, the top gap and down to crate e")
	_check(await _push_to(_r(p + "CajaE"), "z", 1.6, cz), "Crate e pushed onto plate f")
	await _frames(10)
	_check(not j.is_active(), "Plate f switches smoke j off")
	# Through j, down the right side, above crate g; push it onto k and walk round it.
	var to_g := [Vector2(1.575, -1.6), Vector2(4.2, -1.6), Vector2(4.2, -4.4), Vector2(6.5, -4.4), Vector2(6.5, -7.4),
		Vector2(8.7, -7.4), Vector2(8.7, 1.5), Vector2(4.0, 1.5), Vector2(4.0, 3.3), Vector2(2.4, 3.3)]
	_check(await _route(to_g, cz), "Through j and round to crate g")
	_check(await _push_to(_r(p + "CajaG"), "z", 5.3, cz), "Crate g pushed onto smoke k")
	await _frames(10)
	_check(k.get_state() == "blocked" and not k.is_active(), "Crate g plugs smoke k")
	_check(await _route([Vector2(2.4, 3.3), Vector2(3.5, 3.3), Vector2(3.5, 6.8), Vector2(8.0, 6.8), Vector2(8.0, 4.2)], cz), "The body walks round crate g, over the plugged vent")
	game.autopilot_target = Vector3(12.0, game.body.global_position.y, cz + 4.2)
	for t in range(300):
		await physics_frame
		if game.room_index == 3: break
	await _frames(40)
	_check(game.room_index == 3 and game.body.global_position.x < -7.5, "Out on the right of room 2, in on the left of room 3")

func _room_3() -> void:
	print("Tutorial del cuerpo · sala 3: el almacén")
	var cz := -48.0
	var r3: SombraRoom = _r("03_ElAlmacen")
	_check(r3.get_node_or_null("LairFloor") == null and r3.get_node_or_null("WatcherGlow") == null and r3.get_node_or_null("Surveillance") == null, "No red room at the back any more")
	var eyes: Array = r3.get_node("Ojos").get_children()
	var sweeping := eyes.size() == 3
	for eye in eyes: sweeping = sweeping and eye is SombraRedLight and eye.pattern == "SWEEP" and eye.on_detect == "CATCH" and eye.get_node_or_null("Aim") != null
	_check(sweeping, "Three eyes (robotic cameras) sweep the store from the ceiling")
	_check(r3.exit_side == "RIGHT" and r3.is_final_room, "The store is left on the right, and that ends the tutorial")
	# Standing in a red circle: caught, back to the entrance.
	var first: SombraRedLight = eyes[0]
	var caught := false
	for t in range(60 * 12):
		await physics_frame
		var spot: Dictionary = first.get_spot()
		if spot.lit: game.body.global_position = Vector3(spot.center.x, 0.1, spot.center.z)
		if game.dying: caught = true; break
	_check(caught, "Standing in the red light gets the body caught")
	for t in range(400):
		await physics_frame
		if not game.dying: break
	await _frames(30)
	# Crossing: wait at each safe gap until the next eye looks away, then go.
	var lane := -4.5
	var gaps := [-2.5, 3.25, 9.0]
	_check(await _route([Vector2(-8.4, lane)], cz), "To the lane across the store")
	var ok := true
	for g in range(3):
		var eye: SombraRedLight = eyes[g]
		for t in range(60 * 15):
			var c: Vector3 = eye.get_spot().center
			if absf(c.z - (cz + lane)) > 5.0: break
			await physics_frame
		if not await _route([Vector2(gaps[g], lane)], cz): ok = false; break
	_check(ok and not game.dying, "The body crosses under the three eyes while they look away")
	await _route([Vector2(9.0, -6.4)], cz)
	game.autopilot_target = Vector3(12.0, game.body.global_position.y, cz - 6.4)
	for t in range(300):
		await physics_frame
		if game.chapter_complete: break
	_check(game.chapter_complete, "Through the opening on the right: the tutorial ends")
	await _frames(240)
	_check(state.current_sequence == "discovery", "The store leads to the discovery cave")
