extends "res://tests/instalacion_2_check.gd"
## Iteration 9: plays the boss level, «El núcleo de extracción», with simulated input: rooms 1-3
## (rebuilt around red light and one giant) with the body and the shadow, then the core, the star
## and the final chase to the portal.
##   Godot --headless --path . --script res://tests/jefe_check.gd [-- --only=room2]

var director: Node

func _run() -> void:
	state = root.get_node("GameState")
	state.transitioning = false
	state.entry_point = ""
	state.fragments = {"installation_1": true, "installation_2": true}
	change_scene_to_file(state.SEQUENCES["boss"])
	await process_frame
	await process_frame
	await physics_frame
	game = current_scene
	state.current_sequence = "boss"
	rooms_node = game.get_node("Rooms")
	director = game.get_node("BossDirector")
	await _frames(20)
	var only := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="): only = arg.trim_prefix("--only=")
	if only == "" or only == "room1": await _antesala()
	if only == "room2": game._through_side_exit(rooms_node.get_node("02_LaSalaDeBombas/Entrada/Entry"))
	if only == "room3": game._through_side_exit(rooms_node.get_node("03_LaGaleria/Entrada/Entry"))
	if only != "": await _frames(40)
	if only == "" or only == "room2": await _bombas()
	if only == "" or only == "room3": await _galeria()
	if only == "" or only == "core": await _core()
	print("Boss check: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)

## Stands in `light`'s red circle until caught (or not, after 2 s).
func _caught_in(light: SombraRedLight) -> bool:
	await _until(func() -> bool: return not light.get_spot().lit, 600)
	await _until(func() -> bool: return light.get_spot().lit, 600)
	var caught := false
	for i in range(150):
		game.body.global_position = light.get_spot().center + Vector3(0, 0.1, 0)
		await physics_frame
		if game.dying: caught = true; break
	await _until(func() -> bool: return not game.dying, 300)
	await _frames(30)
	return caught

func _spot_x(light: SombraRedLight) -> float:
	return light.get_spot().center.x

# ---------------------------------------------------------------------------------------------
func _antesala() -> void:
	print("Jefe · sala 1: la antesala")
	var room := "01_LaAntesala"
	var cz := 0.0
	var all_monsters := game.find_children("*", "SombraMonster", true, false)
	_check(all_monsters.size() == 1 and game.monsters.size() == 1, "One giant in the whole level (%d)" % all_monsters.size())
	_check(not (all_monsters[0] as Node3D).visible, "At the start it is not in sight: it is felt first")
	_check(game.rooms.size() == 5 and game.rooms[0].name == room and game.rooms[1].name == "02_LaSalaDeBombas" and game.rooms[2].name == "03_LaGaleria",
		"Rooms 1-3 rebuilt; the core and the portal kept")
	_check(_r(room, "Presence") != null, "Its presence (steps, its shadow) is kept")
	var eye_1: SombraRedLight = _r(room, "Ojos/Ojo_1")
	var eye_2: SombraRedLight = _r(room, "Ojos/Ojo_2")
	var lamp: SombraLantern = _r(room, "Puzzle/Linterna")
	var tall: SombraMovableBox = _r(room, "Puzzle/CajaAlta")
	var lever: SombraLever = _r(room, "Puzzle/Palanca")
	var door: SombraGate = _r(room, "Puerta")
	_check(eye_1.on_detect == "CATCH" and eye_2.on_detect == "CATCH", "Its eyes catch")
	_check(await _caught_in(eye_1), "Standing in an eye's light gets the body caught")
	# The broken floor: its lair at the back left.
	game.body.global_position = Vector3(-6.0, 0.1, cz + 2.0)
	await _frames(3)
	await _walk_body_to(Vector3(-6.0, 0.1, cz - 6.0), 150)
	_check(game.body.global_position.z > cz - 2.2 and game.body.global_position.y > -0.2, "The broken floor stops the body at the lair (z %.2f)" % game.body.global_position.z)
	game.autopilot_target = null
	# The lantern stands under the first eye: light it while the eye looks at the back.
	var ok: bool = await _walk_body_to(Vector3(-5.2, 0.1, cz + 6.4))
	await _until(func() -> bool: return eye_1.get_spot().center.z > cz + 6.0, 600)
	await _until(func() -> bool: return eye_1.get_spot().center.z < cz - 0.2, 600)
	if ok: ok = await _walk_body_to(Vector3(-1.0, 0.1, cz + 4.4))
	await _tap("interact")
	await _frames(5)
	_check(lamp.lit, "E lights the lantern")
	if ok: ok = await _walk_body_to(Vector3(3.0, 0.1, cz + 4.4))
	_check(ok and not game.dying, "Under the first eye while it looks away")
	_check(await _push(tall, "x", 8.2, cz), "The body pushes the tall crate against the right wall")
	# Between two chokes of the lantern: release, climb, lever.
	await _until(func() -> bool: return director._surge_timer > 2.3 and director._surge_timer < 2.6, 60 * 14)
	_check(lamp.lit, "The lantern is back after the giant chokes it")
	_check(await _release_at(8.6, 5.6, cz) and game._wall_at(game.shadow_u) == "RIGHT", "From a spot the eyes never reach, the shadow goes onto the right wall (u %.2f)" % game.shadow_u)
	await _u_run("move_left", 54.0, 54.9)
	_check(_on(54.0, 1.4), "Onto the fixed crate (u %.2f, y %.2f)" % [game.shadow_u, game.shadow_y])
	await _u_run("move_left", 50.8, 53.0)
	_check(_on(51.0, 3.2), "Onto the tall crate (u %.2f, y %.2f)" % [game.shadow_u, game.shadow_y])
	_check(game._lever_in_reach() == lever and not game.dying, "The lever is in reach; the body is safe")
	await _tap("interact")
	await _frames(60)
	_check(door.is_open, "The lever opens the door")
	if not game.physical_mode: await _q()
	# Round the crates to the right wall, then past the second eye while it looks away.
	ok = await _walk_body_to(Vector3(5.0, 0.1, cz + 5.0))
	if ok: ok = await _walk_body_to(Vector3(5.0, 0.1, cz - 0.9))
	if ok: ok = await _walk_body_to(Vector3(9.4, 0.1, cz - 0.9))
	_check(ok and not game.dying, "Round the crates to the right wall, outside the second eye's reach")
	await _until(func() -> bool: return _spot_x(eye_2) > 8.0, 600)
	await _until(func() -> bool: return _spot_x(eye_2) < 2.8, 600)
	ok = await _walk_body_to(Vector3(9.4, 0.1, cz - 6.4))
	_check(ok and not game.dying, "Past the second eye while it looks the other way")
	_check(await _exit_to(2, Vector3(12.0, 0.1, cz - 6.4)), "Through the door into room 2")

# ---------------------------------------------------------------------------------------------
## Seconds into its windows' cycle (window i lights at i * slot for window_time).
func _phase(w: SombraRedLight) -> float:
	return fmod(w._clock, (w.window_time + w.gap_time) * 3.0)

func _bombas() -> void:
	print("Jefe · sala 2: la sala de bombas")
	var room := "02_LaSalaDeBombas"
	var cz := -24.0
	var windows: SombraRedLight = _r(room, "VentanasRojas")
	var left: SombraLantern = _r(room, "Puzzle/LinternaIzquierda")
	var back: SombraLantern = _r(room, "Puzzle/LinternaFondo")
	var crate: SombraMovableBox = _r(room, "Puzzle/Caja")
	var lever_a: SombraLever = _r(room, "Puzzle/PalancaA")
	var lever_b: SombraLever = _r(room, "Puzzle/PalancaB")
	var door: SombraGate = _r(room, "Puerta")
	var slot := windows.window_time + windows.gap_time
	_check(game.body.global_position.x < -7.0 and door.required_inputs == 2, "In on the left; the door needs two levers")
	_check(await _caught_in(windows), "Standing where a red window lights the floor gets the body caught")
	# The crate over the spikes of the back wall.
	_check(await _push(crate, "z", -8.4, cz), "The body pushes the crate up to the spikes")
	# Lever A on the left wall: E lights the lantern; release just after its window went dark.
	var ok: bool = await _walk_body_to(Vector3(-2.5, 0.1, cz + 0.4))
	await _tap("interact")
	await _frames(20)
	_check(ok and left.lit, "E lights the left lantern")
	await _until(func() -> bool: return _phase(windows) > slot - 0.6 and _phase(windows) < slot - 0.3, 60 * 12)
	_check(await _release_at(-6.6, 1.6, cz) and game._wall_at(game.shadow_u) == "LEFT", "Just after its window, the shadow goes onto the left wall (u %.2f)" % game.shadow_u)
	await _u_run("move_right", 10.0, 8.6)
	_check(_on(10.0, 1.4), "Onto the low block (u %.2f, y %.2f)" % [game.shadow_u, game.shadow_y])
	await _u_run("move_right", 12.9, 10.4)
	_check(_on(12.4, 3.2), "Onto the tall block (u %.2f, y %.2f)" % [game.shadow_u, game.shadow_y])
	_check(game._lever_in_reach() == lever_a and not game.dying, "Lever A in reach, the body unseen")
	await _tap("interact")
	await _frames(30)
	_check(lever_a.is_active and not door.is_open, "One lever is not enough")
	if not game.physical_mode: await _q()
	# Lever B: the body holds the plate (its lamp burns) between two of the plate's windows.
	_check(not back.lit, "The back lamp is dark until someone stands on the plate")
	ok = await _walk_body_to(Vector3(-0.6, 0.1, cz - 5.0))
	await _until(func() -> bool: return _phase(windows) > slot * 2.0 - 0.6 and _phase(windows) < slot * 2.0 - 0.3, 60 * 12)
	if ok: ok = await _walk_body_to(Vector3(-0.6, 0.1, cz - 8.4))
	await _frames(10)
	_check(ok and back.lit and not game.dying, "On the plate the back lamp burns")
	_check(await _release_at(-0.6, -8.4, cz) and game._wall_at(game.shadow_u) == "BACK", "From the plate the shadow goes onto the back wall (u %.2f)" % game.shadow_u)
	await _u_run("move_right", 33.0, 31.6)
	_check(_on(33.0, 1.4), "Onto the crate over the spikes (u %.2f, y %.2f)" % [game.shadow_u, game.shadow_y])
	await _u_run("move_right", 35.2, 33.9)
	_check(game.shadow_deployed and game.shadow_u > 34.9, "Off the crate past the spikes (u %.2f)" % game.shadow_u)
	_check(game._lever_in_reach() == lever_b and not game.dying, "Lever B in reach, the body unseen")
	await _tap("interact")
	await _frames(70)
	_check(door.is_open, "Both levers: the door opens")
	if not game.physical_mode: await _q()
	# Out, between two of the way-out window's lights.
	ok = await _walk_body_to(Vector3(-0.6, 0.1, cz - 6.0))
	if ok: ok = await _walk_body_to(Vector3(5.0, 0.1, cz - 6.0))
	await _until(func() -> bool: return _phase(windows) > slot * 3.0 - 0.6, 60 * 12)
	if ok: ok = await _walk_body_to(Vector3(9.6, 0.1, cz - 6.4))
	_check(ok and not game.dying, "Past the way-out window while it is dark")
	_check(await _exit_to(3, Vector3(12.0, 0.1, cz - 6.4)), "Through the door into room 3")

# ---------------------------------------------------------------------------------------------
func _galeria() -> void:
	print("Jefe · sala 3: la galería")
	var room := "03_LaGaleria"
	var cz := -48.0
	var giant: Node3D = game.monsters[0]
	var gaze: SombraRedLight = _r(room, "Mirada")
	var tall: SombraMovableBox = _r(room, "Puzzle/CajaAlta")
	var lever: SombraLever = _r(room, "Puzzle/PalancaHumo")
	var curtain := [_r(room, "Puzzle/Cortina_0"), _r(room, "Puzzle/Cortina_1"), _r(room, "Puzzle/Cortina_2")]
	_check(game.body.global_position.x < -7.0 and not giant.visible and not gaze.active, "In on the left; the gallery is quiet")
	# In the open when it rises: its gaze finds the body.
	var ok: bool = await _walk_body_to(Vector3(-3.0, 0.1, cz + 3.0))
	await _until(func() -> bool: return director.is_appearing(), 120)
	_check(director.is_appearing() and giant.visible, "Past the entrance the giant rises from the pit")
	var caught := false
	for i in range(60 * 12):
		await physics_frame
		if game.dying: caught = true; break
	_check(caught, "In the open, its gaze catches the body")
	await _until(func() -> bool: return not game.dying, 300)
	await _frames(30)
	_check(not giant.visible and not gaze.active and not director.is_appearing(), "The room restarts: it is gone again")
	# This time behind a machine.
	ok = await _walk_body_to(Vector3(-6.4, 0.1, cz + 2.8))
	await _until(func() -> bool: return director.is_appearing(), 120)
	await _until(func() -> bool: return gaze.active, 60 * 5)
	_check(ok and gaze.active, "It looks: its gaze sweeps the gallery")
	var survived := true
	for i in range(60 * 14):
		await physics_frame
		if game.dying: survived = false; break
		if not director.is_appearing(): break
	_check(survived and not director.is_appearing() and not giant.visible, "Behind a machine the body is not seen; the giant sinks back")
	_check(giant.global_position.z < game.rooms[3].get_center_z() + 11.0, "It went back to the core (the same and only giant)")
	# The shadow pauses the curtain; the body runs to the back door.
	_check(await _push(tall, "z", -8.4, cz), "The body pushes the tall crate to the back wall")
	_check(await _release_at(-9.2, -7.0, cz) and game._wall_at(game.shadow_u) == "BACK", "The shadow goes onto the back wall (u %.2f)" % game.shadow_u)
	await _u_run("move_right", 22.6, 21.0)
	_check(_on(22.6, 1.4), "Onto the fixed crate (u %.2f, y %.2f)" % [game.shadow_u, game.shadow_y])
	await _u_run("move_right", 25.4, 23.0)
	_check(_on(25.0, 3.2), "Onto the tall crate (u %.2f, y %.2f)" % [game.shadow_u, game.shadow_y])
	_check(game._lever_in_reach() == lever, "The curtain lever is in reach")
	await _tap("interact")
	await _frames(5)
	_check(curtain.all(func(v: SombraHazard) -> bool: return v.get_state() == "paused"), "The smoke curtain pauses")
	await _q()
	ok = await _walk_body_to(Vector3(-6.4, 0.1, cz - 3.6))
	if ok: ok = await _walk_body_to(Vector3(5.5, 0.1, cz - 3.6))
	if ok: ok = await _walk_body_to(Vector3(5.5, 0.1, cz - 9.6))
	_check(ok and not game.dying, "The body runs through the paused curtain to the back door")
	game.autopilot_target = Vector3(5.5, 0.1, cz - 16.0)
	for i in range(300):
		await physics_frame
		if game.room_index == 4: break
	game.autopilot_target = null
	await _frames(30)
	_check(game.room_index == 4, "Through the back door into the core")

# ---------------------------------------------------------------------------------------------
## The core and the final chase (unchanged rooms 4 and 5).
func _core() -> void:
	print("Jefe · sala 4: el núcleo y la huida")
	if game.room_index != 4:
		game.body.global_position = game.rooms[3].get_spawn_position() + Vector3(0, 0.1, 0)
		game._enter_room(4)
		await _frames(30)
	var r4: SombraRoom = game.rooms[3]
	var core_eyes: SombraRedLight = r4.get_node("RedWindows")
	var m4: SombraMonster = r4.get_node("Extractor_Core")
	_check(not m4.visible, "The giant is not in sight in the core (it sleeps below)")
	var socket: SombraStarSocket = r4.get_node("StarSocket")
	var release := Vector3(-8.6, 0.1, r4.get_center_z() + 7.4)
	await _until(func() -> bool: return core_eyes.get_spot().center.distance_to(Vector3(-8.0, 0, r4.get_center_z() + 7.2)) > 3.0, 900)
	if game.shadow_deployed: game._recall_shadow("")
	game.body.global_position = release
	await _frames(2)
	game.projection_dirty = true
	await _frames(1)
	game._toggle_shadow()
	_check(game.shadow_deployed and game._wall_at(game.shadow_u) == "LEFT", "The shadow goes onto the core lantern's light")
	game.shadow_u = 7.0
	game.shadow_y = 3.5
	await _frames(20)
	_check(game._lever_in_reach() == r4.get_node("Lever_Core") and not game.dying, "The shadow reaches the cage lever")
	await _tap("interact")
	game._recall_shadow("")
	await _frames(80)
	core_eyes.active = false
	game.body.global_position = socket.global_position + Vector3(0, 0.1, 1.6)
	await _frames(2)
	game._interact()
	_check(socket.placed, "The star is placed in the socket")
	var chase: Node = game.get_node("FinalChase")
	var portal: Node = game.rooms[4].get_node("EscapePortal")
	await _until(func() -> bool: return chase.running, 60 * 8)
	_check(chase.running and m4.visible and portal.is_open, "The star wakes the giant: the final chase begins")
	var cz4 := r4.get_center_z()
	# Final iteration: spike rows burst from the floor; the run zigzags: out of the cage, down the
	# right side, left behind the cage, round the end of the spikes, right along the dais, the door.
	await _frames(60)
	var spikes_up := 0
	for h in chase.rising_hazards:
		var hz := chase.get_node(h)
		if hz.visible and hz.enabled: spikes_up += 1
	_check(spikes_up == chase.rising_hazards.size() and spikes_up > 0, "The spike rows burst from the floor (%d)" % spikes_up)
	var path := [Vector3(0.0, 0, cz4 + 4.3), Vector3(3.4, 0, cz4 + 2.6), Vector3(3.4, 0, cz4 - 3.6), Vector3(-1.3, 0, cz4 - 3.6),
		Vector3(-1.3, 0, cz4 - 5.8), Vector3(4.6, 0, cz4 - 5.8), Vector3(5.5, 0, cz4 - 8.8),
		Vector3(5.5, 0, r4.get_back_z() + 1.0), Vector3(5.5, 0, r4.get_back_z() - 6.0)]
	var reached := false
	for target in path:
		for i in range(60 * 10):
			var d: Vector3 = target - game.body.global_position
			d.y = 0.0
			if d.length() < 0.6: break
			for k in ["move_left", "move_right", "move_forward", "move_back"]: Input.action_release(k)
			if d.x > 0.3: Input.action_press("move_right")
			elif d.x < -0.3: Input.action_press("move_left")
			if d.z < -0.3: Input.action_press("move_forward")
			elif d.z > 0.3: Input.action_press("move_back")
			await physics_frame
			if state.transitioning: reached = true; break
			if game.dying: break
		if reached or game.dying: break
	for k in ["move_left", "move_right", "move_forward", "move_back"]: Input.action_release(k)
	_check(not game.dying and game.room_index == 5, "Running the zigzag without stopping, the body reaches the portal room (body %s, room %d, dying %s, giant %s)" % [game.body.global_position, game.room_index, game.dying, m4.global_position])
	await _frames(30)
	_check(chase.escaped and not chase.running and state.chasers == 0, "In the portal room the chase is over (the portal is a place of arrival)")
	_check(not (r4.get_node("ExitDoor") as SombraGate).is_open, "The door closes behind the body; the giant stays in the core")
	var giant_z := m4.global_position.z
	await _frames(120)
	_check(m4.global_position.z >= giant_z - 0.5, "The giant does not follow into the portal room")
	# Walk to the portal calmly.
	for i in range(60 * 12):
		var d: Vector3 = Vector3(0.0, 0, game.rooms[4].get_center_z() - 3.0) - game.body.global_position
		d.y = 0.0
		for k in ["move_left", "move_right", "move_forward", "move_back"]: Input.action_release(k)
		if d.x > 0.3: Input.action_press("move_right")
		elif d.x < -0.3: Input.action_press("move_left")
		if d.z < -0.3: Input.action_press("move_forward")
		elif d.z > 0.3: Input.action_press("move_back")
		await physics_frame
		if state.transitioning: reached = true; break
	for k in ["move_left", "move_right", "move_forward", "move_back"]: Input.action_release(k)
	_check(reached, "The body walks into the portal")
	await _frames(250)
	_check(state.current_sequence == "ending", "The portal ends the story")
