extends "res://tests/level_design_check.gd"
## Iteration 9: plays Installation 1 (rooms 1-3 rebuilt from references/Level Design) with
## simulated input. Crates the player would push are put in place directly (one real push is
## checked); everything the shadow does is played with keys.
##   Godot --headless --path . --script res://tests/instalacion_1_check.gd

var rooms_node: Node

func _run() -> void:
	state = root.get_node("GameState")
	state.transitioning = false
	state.entry_point = ""
	state.fragments.clear()
	change_scene_to_file(state.SEQUENCES["installation_1"])
	await process_frame
	await process_frame
	await physics_frame
	game = current_scene
	state.current_sequence = "installation_1"
	rooms_node = game.get_node("Rooms")
	await _frames(20)
	var only := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="): only = arg.trim_prefix("--only=")
	if only == "" or only == "room1": await _room_1()
	if only != "": await _enter(only)
	if only == "" or only == "room2": await _room_2()
	if only == "room3": await _enter(only)
	if only == "" or only == "room3": await _room_3()
	print("Installation 1 check: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)

func _r(room: String, path: String) -> Node:
	return rooms_node.get_node(room + "/" + path)

func _place(node: Node3D, x: float, z: float, room_cz: float) -> void:
	node.global_position = Vector3(x, node.global_position.y, room_cz + z)
	if node.has_method("notify_moved"): node.notify_moved()
	game.projection_dirty = true

func _q() -> void:
	await _tap("shadow_switch")
	await _frames(5)

## Releases the shadow from (x, z) of the active room (recalls any first).
func _release_at(x: float, z: float, cz: float) -> bool:
	if game.shadow_deployed: game._recall_shadow("")
	await _frames(5)
	game.body.global_position = Vector3(x, 0.1, cz + z)
	await _frames(5)
	game.projection_dirty = true
	await _frames(2)
	game._toggle_shadow()
	await _frames(15)
	return game.shadow_deployed and not game.physical_mode

## Walks the shadow along u (not x) on any wall: like _shadow_run but in wall coordinates.
func _u_run(dir: String, stop_u: float, jump_u: float = NAN, max_frames: int = 300) -> float:
	var sign := 1.0 if dir == "move_right" else -1.0
	Input.action_press(dir)
	var jumped_at := -100
	for i in range(max_frames):
		var u: float = game.shadow_u
		if (u - stop_u) * sign >= 0.0:
			Input.action_release(dir)
			if game.shadow_grounded: break
		if not is_nan(jump_u) and jumped_at < 0 and game.shadow_grounded and (u - jump_u) * sign >= 0.0:
			Input.action_press("jump")
			jumped_at = i
		elif jumped_at >= 0 and i - jumped_at == 2:
			Input.action_release("jump")
		await physics_frame
		if not game.shadow_deployed: break
	Input.action_release(dir)
	Input.action_release("jump")
	await _frames(12)
	return game.shadow_u

func _on(u: float, y: float, tol: float = 0.06) -> bool:
	return game.shadow_deployed and game.shadow_grounded and absf(game.shadow_y - y) < tol and absf(game.shadow_u - u) < 1.2

# ---------------------------------------------------------------------------------------------
func _room_1() -> void:
	print("Instalación 1 · sala 1: la reja")
	_check(game.rooms.size() == 4 and game.rooms[0].name == "01_LaReja" and game.rooms[1].name == "02_DosPalancas" and game.rooms[2].name == "03_ElAbismo", "Rooms 1-3 rebuilt from the drawing, room 4 (the fragment) kept")
	var a: SombraMovableBox = _r("01_LaReja", "Puzzle/CajaA")
	var b: SombraMovableBox = _r("01_LaReja", "Puzzle/CajaB")
	var reja: SombraGate = _r("01_LaReja", "Puzzle/Reja")
	var lever: SombraLever = _r("01_LaReja", "Puzzle/Palanca")
	var lamp: SombraLantern = _r("01_LaReja", "Linterna")
	_check(not a.pushable and b.pushable and b.get_collision_aabb().size.y > 3.0, "Crate a is fixed, crate b is tall and movable")
	_check(b.get_collision_aabb().position.x - a.get_collision_aabb().end.x > 1.5, "Crates a and b start apart")
	_check(not lamp.lit and lamp.interaction == SombraLantern.Interaction.TOGGLE, "The lantern starts dark; E lights it")
	# E next to the lantern.
	game.body.global_position = Vector3(-1.5, 0.1, 7.8)
	await _frames(5)
	await _tap("interact")
	await _frames(30)
	_check(lamp.lit, "Lit: wall 1 gets its square of light")
	# A real push: b slides along the floor (it is put back afterwards).
	var b_z0 := b.global_position.z
	game.body.global_position = Vector3(-0.3, 0.1, 3.6)
	await _frames(5)
	Input.action_press("move_forward")
	for i in range(240):
		await physics_frame
		if b.global_position.z <= b_z0 - 1.5: break
	Input.action_release("move_forward")
	await _frames(10)
	_check(b.global_position.z < b_z0 - 1.2, "The body pushes crate b along the floor (%.2f m)" % (b_z0 - b.global_position.z))
	_place(b, -0.3, 1.5, 0.0)
	await _frames(10)
	# The shadow: floor -> a -> b, over the spikes, the lever on the tower behind the grate.
	_check(await _release_at(-2.15, 0.5, 0.0), "Between the crates, the shadow is released (u %.2f)" % game.shadow_u)
	await _u_run("move_left", 26.6, 27.35)
	_check(_on(26.0, 1.4), "Onto crate a's silhouette (u %.2f, y %.2f)" % [game.shadow_u, game.shadow_y])
	await _u_run("move_right", 30.9, 26.5)
	_check(_on(30.4, 3.2), "Onto tall crate b (u %.2f, y %.2f)" % [game.shadow_u, game.shadow_y])
	_check(game._lever_in_reach() == lever, "From b the lever on the tower is in reach, over the spikes")
	await _tap("interact")
	await _frames(80)
	_check(reja.is_open, "The lever lifts the grate")
	await _q()
	var ok: bool = await _walk_body_to(Vector3(5.6, 0.1, -9.4))
	game.autopilot_target = Vector3(5.6, 0.1, -16.0)
	for i in range(300):
		await physics_frame
		if game.room_index == 2: break
	await _frames(30)
	game.autopilot_target = null
	_check(ok and game.room_index == 2, "Past the grate, through the door at the back right, into room 2")

# ---------------------------------------------------------------------------------------------
func _room_2() -> void:
	print("Instalación 1 · sala 2: dos palancas")
	var cz := -24.0
	var a: SombraMovableBox = _r("02_DosPalancas", "Puzzle/CajaA")
	var b: SombraMovableBox = _r("02_DosPalancas", "Puzzle/CajaB")
	var lamp: SombraLantern = _r("02_DosPalancas", "Puzzle/LinternaGiratoria")
	var door: SombraGate = _r("02_DosPalancas", "Puerta")
	var lever_1: SombraLever = _r("02_DosPalancas", "Puzzle/PalancaColgante")
	var lever_2: SombraLever = _r("02_DosPalancas", "Puzzle/PalancaTorre")
	var c: SombraHazard = _r("02_DosPalancas", "Puzzle/HumoC")
	var d: SombraHazard = _r("02_DosPalancas", "Puzzle/HumoD")
	var e: SombraHazard = _r("02_DosPalancas", "Puzzle/HumoE")
	_check(game.body.global_position.x > 3.0 and game.body.global_position.z > cz + 5.0, "The body walks in at the front right (out through the back right of room 1)")
	var lamps := rooms_node.get_node("02_DosPalancas").find_children("*", "SombraLantern", true, false)
	_check(lamps.size() == 1 and lamp.lit and lamp.interaction == SombraLantern.Interaction.ROTATE and not lamp.pushable and lamp.facing == "LEFT", "One lantern only: lit, it turns with E, it does not move")
	_check(a.pushable and b.pushable and door.required_inputs == 2, "Crates a and b movable; the door needs both levers")
	_check(c.get_state() == "active" and d.get_state() == "active" and e.active_time > 0.0 and e.inactive_time > 0.0, "Smokes c and d burn steadily, e cycles")
	_check(c.global_position.z < cz - 5.0 and d.global_position.z < cz - 5.0 and e.global_position.z < cz - 5.0, "The smokes are at the back, before the door")
	# Wall 1: a and b pushed by the body (for real) as steps up to the hanging plank and its lever.
	var pushed := await _push(b, "z", -6.6, cz) and await _push(a, "x", -8.0, cz) and await _push(a, "z", -4.8, cz)
	_check(pushed, "The body pushes b and a to the left wall")
	await _frames(10)
	_check(await _release_at(-8.5, -3.0, cz), "On wall 1, the shadow is released (u %.2f)" % game.shadow_u)
	await _u_run("move_right", 14.6, 13.45)
	_check(_on(14.8, 1.4), "Onto crate a (u %.2f, y %.2f)" % [game.shadow_u, game.shadow_y])
	await _u_run("move_right", 16.6, 15.3)
	_check(_on(16.6, 3.2), "Onto tall crate b (u %.2f, y %.2f)" % [game.shadow_u, game.shadow_y])
	await _u_run("move_right", 18.6, 17.1)
	_check(_on(18.6, 4.4), "Onto the hanging plank (u %.2f, y %.2f)" % [game.shadow_u, game.shadow_y])
	_check(game._lever_in_reach() == lever_1, "The lever on the hanging plank is in reach")
	await _tap("interact")
	await _frames(20)
	_check(lever_1.is_active and not door.is_open, "One lever is not enough")
	# The body walks the rock path to the island and turns the lantern to wall 2.
	await _q()
	var ok: bool = await _walk_body_to(Vector3(-4.0, 0.1, cz + 5.0))
	if ok: ok = await _walk_body_to(Vector3(-0.3, 0.1, cz + 5.0))
	if ok: ok = await _walk_body_to(Vector3(-0.3, 0.1, cz + 0.1))
	_check(ok and not game.dying, "Along the narrow rock path onto the island")
	game.body.global_position = Vector3(3.0, 0.1, cz - 1.0)
	await _frames(20)
	_check(game.body.global_position.x < 1.5 or game.body.global_position.y < -0.5, "Chasm all round the island (the body can't stand beside it)")
	game.body.global_position = Vector3(-0.3, 0.1, cz + 0.1)
	await _frames(10)
	await _tap("interact")
	await _frames(40)
	_check(lamp.facing == "BACK", "E turns the lantern: now it lights wall 2 (%s)" % lamp.facing)
	# Wall 2: the crates pushed onto the back strip, left of the tower; the shadow by the back wall.
	pushed = await _push(b, "x", -0.2, cz) and await _push(b, "z", -7.0, cz) and await _push(a, "z", -7.0, cz) and await _push(a, "x", -2.0, cz)
	_check(pushed, "The body pushes b and a along the back strip")
	await _frames(10)
	_check(await _release_at(-3.4, -9.2, cz) and game._wall_at(game.shadow_u) == "BACK", "Close to the back wall, the shadow is released on wall 2 (u %.2f)" % game.shadow_u)
	await _u_run("move_right", 28.0, 26.65)
	_check(_on(28.0, 1.4), "Onto crate a on wall 2 (u %.2f, y %.2f)" % [game.shadow_u, game.shadow_y])
	await _u_run("move_right", 30.3, 28.35)
	_check(_on(29.8, 3.2), "Onto tall crate b on wall 2 (u %.2f, y %.2f)" % [game.shadow_u, game.shadow_y])
	_check(game._lever_in_reach() == lever_2, "The tower's lever is in reach")
	await _tap("interact")
	await _frames(80)
	_check(door.is_open, "Both levers pulled: the barred door opens")
	await _q()
	# The smokes at the back: a onto c first; then b, along the lane by the back wall behind a, onto d.
	pushed = await _push(b, "z", -7.7, cz) and await _push(a, "z", -5.8, cz) and await _push(a, "x", 4.2, cz) and await _push(b, "x", 6.2, cz)
	_check(pushed, "The body pushes a onto c, then b past it onto d")
	await _frames(10)
	_check(c.get_state() == "blocked" and d.get_state() == "blocked", "Crates on c and d plug them")
	ok = await _walk_body_to(Vector3(2.4, 0.1, cz - 7.7))
	if ok: ok = await _walk_body_to(Vector3(2.4, 0.1, cz - 4.3))
	if ok: ok = await _walk_body_to(Vector3(6.8, 0.1, cz - 4.3))
	_check(ok and not game.dying, "The body passes beside the plugged vents")
	await _until_state(e, "safe")
	ok = await _walk_body_to(Vector3(9.6, 0.1, cz - 6.0))
	_check(ok and not game.dying, "Past smoke e while it is off")
	game.autopilot_target = Vector3(12.0, 0.1, cz - 6.0)
	for i in range(240):
		await physics_frame
		if game.room_index == 3: break
	await _frames(30)
	_check(game.room_index == 3, "Through the barred door into room 3")

## The body pushes `crate` along one axis (x or z, room-local) until it reaches `target`: it
## stands behind the crate and holds the key, like a player. Snaps the last few cm. False if the
## crate got stuck (no room) or the body died.
func _push(crate: SombraMovableBox, axis: String, target: float, cz: float) -> bool:
	if game.shadow_deployed: game._recall_shadow("")
	var pos := crate.global_position
	var cur := pos.x if axis == "x" else pos.z - cz
	if absf(target - cur) < 0.1: return true
	var dir := signf(target - cur)
	var size := crate.get_collision_aabb().size
	var half := (size.x if axis == "x" else size.z) * 0.5 + 0.55
	game.body.global_position = Vector3(pos.x - dir * half, 0.1, pos.z) if axis == "x" else Vector3(pos.x, 0.1, pos.z - dir * half)
	await _frames(5)
	var key := ("move_right" if dir > 0 else "move_left") if axis == "x" else ("move_back" if dir > 0 else "move_forward")
	Input.action_press(key)
	for i in range(900):
		await physics_frame
		cur = crate.global_position.x if axis == "x" else crate.global_position.z - cz
		if (target - cur) * dir <= 0.03 or game.dying: break
	Input.action_release(key)
	await _frames(10)
	cur = crate.global_position.x if axis == "x" else crate.global_position.z - cz
	var ok: bool = absf(target - cur) < 0.3 and not game.dying
	if not ok: print("    push %s %s -> %.2f stopped at %.2f" % [crate.name, axis, target, cur])
	var p := crate.global_position
	_place(crate, target if axis == "x" else p.x, (target if axis == "z" else p.z - cz), cz)
	return ok

func _until_state(h: SombraHazard, wanted: String) -> void:
	for i in range(600):
		if h.get_state() == wanted and h._until_active() > 1.0: return
		await physics_frame

# ---------------------------------------------------------------------------------------------
func _room_3() -> void:
	print("Instalación 1 · sala 3: el abismo")
	var cz := -48.0
	var left_lamp: SombraLantern = _r("03_ElAbismo", "Puzzle/LinternaIzquierda")
	var right_lamp: SombraLantern = _r("03_ElAbismo", "Puzzle/LinternaDerecha")
	var c: SombraMovableBox = _r("03_ElAbismo", "Puzzle/CajaC")
	var d: SombraMovableBox = _r("03_ElAbismo", "Puzzle/CajaD")
	var platform: SombraSwingPlatform = _r("03_ElAbismo", "Puzzle/PlataformaColgante")
	var bridge: SombraLiftColumn = _r("03_ElAbismo", "Puzzle/Puente")
	var lever: SombraLever = _r("03_ElAbismo", "Puzzle/Palanca")
	_check(game.body.global_position.x < -7.0, "Out on the right of room 2, in on the left of room 3")
	_check(right_lamp.lit and not left_lamp.lit and left_lamp.pushable and right_lamp.pushable, "Both lanterns are pushable; the right one starts lit")
	var wall2_lit := false
	for z in game.shadow_zones:
		if z.wall == "BACK" and z.u_min <= 20.05 and z.u_max >= 39.95: wall2_lit = true
	_check(wall2_lit, "Wall 2 is lit all along, by a light nobody sees")
	# The left lantern pushed back so its square reaches the corner, then lit: the right one goes out.
	_place(left_lamp, -3.4, -4.0, cz)
	game.body.global_position = Vector3(-3.4, 0.1, cz - 2.6)
	await _frames(5)
	await _tap("interact")
	await _frames(40)
	_check(left_lamp.lit and not right_lamp.lit, "Lighting the left lantern puts the right one out")
	# Crates c and d as steps up to rock a, at the corner of walls 1 and 2.
	_place(c, -7.2, -4.8, cz)
	_place(d, -5.0, -6.6, cz)
	await _frames(10)
	_check(await _release_at(-7.0, -1.0, cz), "On wall 1, the shadow is released (u %.2f)" % game.shadow_u)
	await _u_run("move_right", 14.6, 13.45)
	_check(_on(14.8, 1.4), "Onto crate c (u %.2f, y %.2f)" % [game.shadow_u, game.shadow_y])
	await _u_run("move_right", 16.6, 15.2)
	_check(_on(16.6, 3.2), "Onto tall crate d (u %.2f, y %.2f)" % [game.shadow_u, game.shadow_y])
	await _u_run("move_right", 18.6, 17.0)
	_check(_on(18.6, 4.0), "Onto rock a (u %.2f, y %.2f)" % [game.shadow_u, game.shadow_y])
	await _u_run("move_right", 21.9)
	_check(_on(21.9, 4.0) and game._wall_at(game.shadow_u) == "BACK", "Along rock a round the corner onto wall 2 (u %.2f)" % game.shadow_u)
	await _u_run("move_right", 23.8, 22.0)
	_check(_on(23.8, 4.0), "Onto the hanging platform, at rest (u %.2f, y %.2f)" % [game.shadow_u, game.shadow_y])
	# The body holds plate e: the platform carries the shadow across wall 2.
	await _q()
	var ok: bool = await _walk_body_to(Vector3(-6.0, 0.1, cz + 7.2))
	_check(ok, "The body steps onto plate e")
	var far := false
	for i in range(400):
		await physics_frame
		if platform._t > 0.97: far = true; break
	_check(far and _on(34.8, 4.0), "The platform carries the shadow across wall 2 (u %.2f)" % game.shadow_u)
	await _q()
	await _u_run("move_right", 38.6, 35.2)
	_check(_on(38.6, 4.0), "From the platform onto rock b (u %.2f, y %.2f)" % [game.shadow_u, game.shadow_y])
	await _q()
	# Off the plate the platform goes back; the left lantern out, the right one lights wall 3.
	await _walk_body_to(Vector3(-3.4, 0.1, cz - 2.6))
	await _frames(5)
	await _tap("interact")
	await _frames(40)
	_check(not left_lamp.lit and right_lamp.lit and game.shadow_deployed, "Left lantern out: the right one lights wall 3; the shadow waits on b")
	await _frames(120)
	_check(platform._t < 0.05, "Released, the platform went back to its start")
	await _q()
	await _u_run("move_right", 41.8)
	_check(_on(41.8, 4.0) and game._wall_at(game.shadow_u) == "RIGHT", "Along rock b onto wall 3 (u %.2f)" % game.shadow_u)
	await _u_run("move_right", 44.6, 42.2)
	_check(_on(44.6, 3.2), "Over the spikes onto crate f (u %.2f, y %.2f)" % [game.shadow_u, game.shadow_y])
	await _u_run("move_right", 45.6)
	_check(game._lever_in_reach() == lever, "The lever over the second spikes is in reach")
	await _tap("interact")
	await _frames(170)
	_check(bridge.is_active and absf(bridge.get_collision_aabb().end.y) < 0.05, "The lever lowers the bridge over the chasm")
	await _q()
	ok = await _walk_body_to(Vector3(-2.6, 0.1, cz + 6.2))
	if ok: ok = await _walk_body_to(Vector3(2.8, 0.1, cz + 6.2))
	_check(ok and not game.dying, "The body crosses the chasm on the bridge")
	game.autopilot_target = Vector3(12.0, 0.1, cz + 6.2)
	for i in range(300):
		await physics_frame
		if game.room_index == 4: break
	await _frames(30)
	_check(game.room_index == 4 and game.body.global_position.x < -7.0, "Out on the right of room 3, in on the left of the fragment room")

## Starts a room on its own (for --only=room2 / room3): the body at that room's entrance.
func _enter(which: String) -> void:
	if which == "room2":
		game.body.global_position = Vector3(5.6, 0.1, -24.0 + 9.0)
		game._enter_room(2)
		await _frames(40)
		return
	var names := {"room3": "03_ElAbismo"}
	if not names.has(which): return
	var entry: Node3D = rooms_node.get_node(names[which] + "/Entrada/Entry")
	game._through_side_exit(entry)
	await _frames(40)
