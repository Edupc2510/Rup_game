extends "res://tests/instalacion_1_check.gd"
## Iteration 9: plays Installation 2, «La corriente» (rooms 1-3 rebuilt around blinking lights),
## with simulated input: the body pushes every crate and lamp it needs, the shadow climbs and runs
## with keys, each in the lit or dark moment the room asks for.
##   Godot --headless --path . --script res://tests/instalacion_2_check.gd [-- --only=room2]

func _run() -> void:
	state = root.get_node("GameState")
	state.transitioning = false
	state.entry_point = ""
	state.fragments = {"installation_1": true}
	change_scene_to_file(state.SEQUENCES["installation_2"])
	await process_frame
	await process_frame
	await physics_frame
	game = current_scene
	state.current_sequence = "installation_2"
	rooms_node = game.get_node("Rooms")
	await _frames(20)
	var only := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="): only = arg.trim_prefix("--only=")
	if only == "" or only == "room1": await _respira()
	if only == "room2" or only == "room3": await _enter_i2(only)
	if only == "" or only == "room2": await _relevo()
	if only == "" or only == "room3": await _apagon()
	if only == "": await _fragment()
	print("Installation 2 check: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)

func _enter_i2(which: String) -> void:
	var names := {"room2": "02_ElRelevo", "room3": "03_ElApagon"}
	game._through_side_exit(rooms_node.get_node(names[which] + "/Entrada/Entry"))
	await _frames(40)

func _until(condition: Callable, max_frames: int) -> void:
	for i in range(max_frames):
		if condition.call(): return
		await physics_frame

## Like _push, for a pushable lantern: the body stands behind it and holds the key.
func _push_lamp(lamp: SombraLantern, axis: String, target: float, cz: float) -> bool:
	var pos := lamp.global_position
	var cur := pos.x if axis == "x" else pos.z - cz
	var dir := signf(target - cur)
	var half := (lamp.get_collision_aabb().size.x if axis == "x" else lamp.get_collision_aabb().size.z) * 0.5 + 0.55
	game.body.global_position = Vector3(pos.x - dir * half, 0.1, pos.z) if axis == "x" else Vector3(pos.x, 0.1, pos.z - dir * half)
	await _frames(5)
	var key := ("move_right" if dir > 0 else "move_left") if axis == "x" else ("move_back" if dir > 0 else "move_forward")
	Input.action_press(key)
	var last := cur
	var still := 0
	for i in range(900):
		await physics_frame
		cur = lamp.global_position.x if axis == "x" else lamp.global_position.z - cz
		if (target - cur) * dir <= 0.03 or game.dying: break
		still = still + 1 if absf(cur - last) < 0.0005 else 0
		last = cur
		if still > 40: break
	Input.action_release(key)
	await _frames(10)
	return not game.dying

## Waits until `lamp` is lit and stays lit for at least `margin` more seconds.
func _until_lit(lamp: SombraLantern, margin: float, max_frames: int = 900) -> bool:
	for i in range(max_frames):
		if lamp.lit and lamp.time_until_dark() > margin: return true
		await physics_frame
	return false

func _until_dark(lamp: SombraLantern, max_frames: int = 900) -> bool:
	for i in range(max_frames):
		if not lamp.lit: return true
		await physics_frame
	return false

## Waits until the vents are safe and will stay so for `margin` seconds.
func _until_safe(vents: Array, margin: float, max_frames: int = 900) -> bool:
	for i in range(max_frames):
		if vents.all(func(v: SombraHazard) -> bool: return v.get_state() == "safe" and v._until_active() > margin): return true
		await physics_frame
	return false

func _vents(room: String) -> Array:
	var result := []
	for n in _r(room, "Puzzle").get_children():
		if n is SombraHazard and String(n.name).begins_with("Humo"): result.append(n)
	return result

## Walks into the vents while they blow: the body must die (then the room restarts).
func _burns_in(vents: Array, from: Vector3, to: Vector3) -> bool:
	for i in range(900):
		if vents.all(func(v: SombraHazard) -> bool: return v.is_active()): break
		await physics_frame
	game.body.global_position = from
	await _frames(3)
	var died := not await _walk_body_to(to, 200)
	game.autopilot_target = null
	await _until(func() -> bool: return not game.dying, 300)
	await _frames(30)
	return died

func _exit_to(index: int, target: Vector3) -> bool:
	# Final iteration: exit spikes on an inverted power line (room 1): wait in the safe pocket
	# between the vents and the spikes until they are down and stay down a while, then go.
	var spikes: Array[SombraHazard] = []
	for h in game._room().find_children("GasSalida_*", "", true, false):
		if h is SombraHazard: spikes.append(h)
	if not spikes.is_empty():
		var pocket := Vector3(target.x - 5.0, target.y, target.z)
		game.autopilot_target = pocket
		for i in range(400):
			await physics_frame
			var d: Vector3 = pocket - game.body.global_position
			d.y = 0.0
			if d.length() < 0.3: break
		var safe := false
		for i in range(60 * 12):
			await physics_frame
			safe = true
			for s in spikes:
				if s.is_active() or s._until_active() < 1.4: safe = false
			if safe: break
		_check(safe and not game.dying, "Waits in the pocket for the exit spikes to sink (lamp lit)")
	game.autopilot_target = target
	for i in range(300):
		await physics_frame
		if game.room_index == index: break
	await _frames(30)
	game.autopilot_target = null
	return game.room_index == index

# ---------------------------------------------------------------------------------------------
func _respira() -> void:
	print("Instalación 2 · sala 1: la lámpara que respira")
	var room := "01_LaLamparaQueRespira"
	var cz := 0.0
	_check(game.rooms.size() == 4 and game.rooms[0].name == room and game.rooms[1].name == "02_ElRelevo" and game.rooms[2].name == "03_ElApagon",
		"Rooms 1-3 rebuilt, room 4 (the fragment) kept")
	var lamp: SombraLantern = _r(room, "Puzzle/Linterna")
	var fixed: SombraMovableBox = _r(room, "Puzzle/CajaFija")
	var tall: SombraMovableBox = _r(room, "Puzzle/CajaAlta")
	var lever: SombraLever = _r(room, "Puzzle/Palanca")
	var door: SombraGate = _r(room, "Puerta")
	var vents := _vents(room)
	_check(lamp.is_blinking() and not fixed.pushable and tall.pushable, "The lamp breathes by itself; one crate is fixed, the tall one moves")
	_check(game.rooms[0].exit_side == "RIGHT" and game.body.global_position.x < -6.0, "The room reads left to right")
	# The floor has caved in at the front right: the body stops at the broken edge.
	game.body.global_position = Vector3(-4.0, 0.1, cz + 4.0)
	await _frames(3)
	await _walk_body_to(Vector3(4.0, 0.1, cz + 4.0), 150)
	_check(game.body.global_position.x < 0.6 and game.body.global_position.y > -0.2, "The broken edge stops the body (x %.2f)" % game.body.global_position.x)
	game.autopilot_target = null
	# The current: the vents blow while the lamp is lit and rest while it is dark.
	await _until_lit(lamp, 1.0)
	var blow_lit: bool = vents.all(func(v: SombraHazard) -> bool: return v.is_active())
	await _until_dark(lamp)
	await _frames(2)
	var rest_dark: bool = vents.all(func(v: SombraHazard) -> bool: return not v.is_active())
	_check(vents.size() == 3 and blow_lit and rest_dark, "The vents blow while the lamp is lit and rest while it is dark")
	_check(await _burns_in(vents, Vector3(3.4, 0.1, cz - 6.4), Vector3(7.0, 0.1, cz - 6.4)), "Walking into the vents while the lamp is lit burns the body")
	# The body pushes the tall crate next to the fixed one.
	_check(await _push(tall, "z", -7.6, cz), "The body pushes the tall crate to the back, beside the fixed one")
	# A breath too short: released as the light is about to die, the shadow falls back.
	await _until_lit(lamp, 0.3)
	for i in range(600):
		if lamp.time_until_dark() < 1.0: break
		await physics_frame
	await _release_at(-6.4, -8.5, cz)
	await _until_dark(lamp)
	await _frames(20)
	_check(not game.shadow_deployed and game.physical_mode, "When the light dies the shadow falls back into the body")
	# One breath: release, climb both crates, pull the lever.
	await _until_lit(lamp, 3.7)
	_check(await _release_at(-6.4, -8.5, cz), "In a fresh breath the shadow is released (u %.2f)" % game.shadow_u)
	await _u_run("move_right", 25.4, 24.0)
	_check(_on(25.4, 1.4), "Onto the fixed crate (u %.2f, y %.2f)" % [game.shadow_u, game.shadow_y])
	await _u_run("move_right", 27.9, 25.9)
	_check(_on(27.9, 3.2), "Onto the tall crate (u %.2f, y %.2f)" % [game.shadow_u, game.shadow_y])
	# The lever tower casts a solid shadow (final iteration 2): one more jump, onto its top.
	await _u_run("move_right", 29.5, 28.2)
	_check(_on(29.5, 3.88, 0.1), "Onto the lever tower (u %.2f, y %.2f)" % [game.shadow_u, game.shadow_y])
	_check(game._lever_in_reach() == lever, "The lever is in reach before the light dies")
	await _tap("interact")
	await _frames(60)
	_check(door.is_open, "The lever opens the barred door")
	await _until_dark(lamp)
	await _frames(20)
	_check(not game.shadow_deployed, "The light dies: the shadow is back in the body")
	# In the dark, through the resting vents (round the fixed crate, in front of the tall one).
	var ok: bool = await _walk_body_to(Vector3(-6.4, 0.1, cz - 5.2))
	if ok: ok = await _walk_body_to(Vector3(3.4, 0.1, cz - 6.0))
	await _until_safe(vents, 1.4)
	# Final iteration: past the vents, the exit spikes rise in the dark (inverted power line):
	# wait in the pocket between vents and spikes until the lamp lights again, then cross.
	if ok: ok = await _walk_body_to(Vector3(7.0, 0.1, cz - 6.4))
	_check(ok and not game.dying, "In the dark the body crosses the resting vents into the pocket")
	var spikes: Array = [_r(room, "Puzzle/GasSalida_0"), _r(room, "Puzzle/GasSalida_1")]
	await _until_safe(spikes, 1.2)
	_check(not game.dying and lamp.lit, "In the pocket, the body waits for the light: the spikes sink")
	if ok: ok = await _walk_body_to(Vector3(9.4, 0.1, cz - 6.4))
	_check(ok and not game.dying, "With the lamp lit the body crosses the sunken spikes to the door")
	_check(await _exit_to(2, Vector3(12.0, 0.1, cz - 6.4)), "Through the door into room 2")

# ---------------------------------------------------------------------------------------------
func _relevo() -> void:
	print("Instalación 2 · sala 2: el relevo")
	var room := "02_ElRelevo"
	var cz := -24.0
	var l1: SombraLantern = _r(room, "Puzzle/Linterna1")
	var l2: SombraLantern = _r(room, "Puzzle/Linterna2")
	var l3: SombraLantern = _r(room, "Puzzle/Linterna3")
	var crate: SombraMovableBox = _r(room, "Puzzle/Caja")
	var lever: SombraLever = _r(room, "Puzzle/Palanca")
	var door: SombraGate = _r(room, "Puerta")
	var vents := _vents(room)
	_check(game.body.global_position.x < -7.0 and game.body.global_position.z > cz + 4.0, "In on the left (out on the right of room 1)")
	_check(l1.is_blinking() and l2.is_blinking() and l3.is_blinking() and l2.pushable and l2.facing == "BACK", "Three breathing lamps on the back wall; the middle one can be pushed")
	# The wave: lamp 2 lights while lamp 1 is still lit, lamp 3 while lamp 2 is.
	await _until_lit(l1, 2.9)
	var wave := true
	for i in range(int(6.0 * 60)):
		await physics_frame
		if l2.lit and not l1.lit and not l3.lit: pass
		if l2.lit and l1.lit and l3.lit: wave = false
	_check(wave, "The lamps light in turn: never all three at once")
	_check(await _burns_in(vents, Vector3(6.4, 0.1, cz - 6.4), Vector3(9.6, 0.1, cz - 6.4)), "Into the door vents while the third lamp is lit: burnt")
	# Out of place, the middle lamp's light leaves a gap; pushed to its stop, it closes both.
	_check(absf(l2.global_position.x - 2.6) < 0.1, "The middle lamp starts out of place")
	_check(await _push_lamp(l2, "x", -2.0, cz), "The body pushes the middle lamp against its stop")
	_check(absf(l2.global_position.x) < 0.1, "It stopped at the bollard (x %.2f)" % l2.global_position.x)
	# The crate over the spikes.
	var pushed: bool = await _push(crate, "x", 0.0, cz) and await _push(crate, "z", -8.4, cz)
	_check(pushed, "The body pushes the crate in front of the spikes")
	# The shadow runs with the wave.
	await _until_lit(l1, 2.8)
	_check(await _release_at(-8.0, -8.6, cz), "With the first lamp just lit, the shadow is released (u %.2f)" % game.shadow_u)
	await _u_run("move_right", 26.5)
	_check(game.shadow_deployed and game.shadow_u > 25.8 and game.shadow_u < 26.7, "It waits at the edge of the first light (u %.2f)" % game.shadow_u)
	await _until(func() -> bool: return l2.lit, 240)
	await _u_run("move_right", 29.9, 27.6)
	_check(_on(29.9, 1.4), "With the second lamp lit it jumps onto the crate over the spikes (u %.2f, y %.2f)" % [game.shadow_u, game.shadow_y])
	await _u_run("move_right", 32.6, 30.2)
	_check(game.shadow_deployed and game.shadow_u > 31.9, "Off the crate, past the spikes (u %.2f)" % game.shadow_u)
	await _until(func() -> bool: return l3.lit, 240)
	# The machine stand casts a solid shadow (final iteration 2): a small hop onto it.
	await _u_run("move_right", 36.4, 35.4)
	_check(game._lever_in_reach() == lever, "With the third lamp lit the lever is in reach (u %.2f)" % game.shadow_u)
	await _tap("interact")
	await _frames(60)
	_check(door.is_open, "The lever opens the door")
	await _until_dark(l3)
	await _frames(20)
	_check(not game.shadow_deployed, "The last light dies: the shadow is back in the body")
	# The door vents share the third lamp's current: in its dark, out (in front of the crate).
	var ok: bool = await _walk_body_to(Vector3(-8.0, 0.1, cz - 5.0))
	if ok: ok = await _walk_body_to(Vector3(6.2, 0.1, cz - 6.0))
	await _until_safe(vents, 1.4)
	if ok: ok = await _walk_body_to(Vector3(9.6, 0.1, cz - 6.4))
	_check(ok and not game.dying, "In the third lamp's dark the body crosses the vents")
	_check(await _exit_to(3, Vector3(12.0, 0.1, cz - 6.4)), "Through the door into room 3")

# ---------------------------------------------------------------------------------------------
func _apagon() -> void:
	print("Instalación 2 · sala 3: el apagón")
	var room := "03_ElApagon"
	var cz := -48.0
	var left: SombraLantern = _r(room, "Puzzle/LinternaIzquierda")
	var back: SombraLantern = _r(room, "Puzzle/LinternaFondo")
	var a: SombraMovableBox = _r(room, "Puzzle/CajaA")
	var b: SombraMovableBox = _r(room, "Puzzle/CajaB")
	var lever: SombraLever = _r(room, "Puzzle/Palanca")
	var door: SombraGate = _r(room, "Puerta")
	var vents := _vents(room)
	_check(game.body.global_position.x < -7.0, "In on the left")
	_check(left.is_blinking() and back.is_blinking(), "Both lamps breathe")
	# The pit in the middle.
	game.body.global_position = Vector3(-6.0, 0.1, cz + 0.5)
	await _frames(3)
	await _walk_body_to(Vector3(2.0, 0.1, cz + 0.5), 150)
	_check(game.body.global_position.x < -3.0 and game.body.global_position.y > -0.2, "The pit in the middle stops the body (x %.2f)" % game.body.global_position.x)
	game.autopilot_target = null
	# Reversed current: the door vents blow while the back lamp is dark.
	await _until_lit(back, 1.0)
	var rest_lit: bool = vents.all(func(v: SombraHazard) -> bool: return not v.is_active())
	await _until_dark(back)
	await _frames(2)
	var blow_dark: bool = vents.all(func(v: SombraHazard) -> bool: return v.is_active())
	_check(rest_lit and blow_dark, "The door vents are wired the other way round: they blow while the back lamp is dark")
	# Crates against the left wall: tall b at the back, a in front of it.
	var pushed: bool = await _push(b, "z", -6.4, cz) and await _push(b, "x", -9.1, cz) and await _push(a, "z", -4.6, cz) and await _push(a, "x", -9.1, cz)
	_check(pushed, "The body pushes both crates against the left wall")
	# On the plate the left lamp stops breathing.
	var on_plate: bool = await _walk_body_to(Vector3(-8.4, 0.1, cz - 1.6))
	await _frames(20)
	_check(on_plate and left.lit and not left.is_blinking(), "Standing on the plate keeps the left lamp lit")
	_check(await _release_at(-8.4, -1.6, cz) and game._wall_at(game.shadow_u) == "LEFT", "From the plate the shadow goes onto the left wall (u %.2f)" % game.shadow_u)
	await _u_run("move_right", 14.4, 13.0)
	_check(_on(14.4, 1.4), "Onto crate a (u %.2f, y %.2f)" % [game.shadow_u, game.shadow_y])
	await _u_run("move_right", 16.4, 15.0)
	_check(_on(16.4, 3.2), "Onto crate b (u %.2f, y %.2f)" % [game.shadow_u, game.shadow_y])
	# It goes up just as the back lamp dies, so it has to wait at the corner.
	await _until_lit(back, 0.1)
	await _until_dark(back)
	await _u_run("move_right", 19.6, 17.0)
	_check(_on(19.6, 4.4) and game._wall_at(game.shadow_u) == "LEFT", "Onto the corner plank; with the back lamp dark it can go no further (u %.2f, y %.2f)" % [game.shadow_u, game.shadow_y])
	await _u_run("move_right", 21.0, NAN, 60)
	_check(game.shadow_u < 19.7, "The dark back wall stops it at the corner (u %.2f)" % game.shadow_u)
	await _until(func() -> bool: return back.lit, 400)
	await _frames(3)
	await _u_run("move_right", 21.0)
	await _frames(30)
	_check(_on(21.0, 4.4) and game._wall_at(game.shadow_u) == "BACK", "The back lamp lights: round the corner along the plank (u %.2f)" % game.shadow_u)
	await _u_run("move_right", 23.6, 21.3)
	_check(_on(23.6, 4.4), "Onto the hanging plank (u %.2f, y %.2f)" % [game.shadow_u, game.shadow_y])
	_check(game._lever_in_reach() == lever, "The lever on the hanging plank is in reach")
	await _tap("interact")
	await _frames(60)
	_check(door.is_open, "The lever opens the door")
	# Back to the body (unless the dying light already sent the shadow home).
	if not game.physical_mode: await _q()
	# Off the plate the left lamp breathes again; the door vents rest while the back lamp is lit.
	var ok: bool = await _walk_body_to(Vector3(-6.0, 0.1, cz - 1.6))
	if ok: ok = await _walk_body_to(Vector3(-6.0, 0.1, cz - 6.4))
	if ok: ok = await _walk_body_to(Vector3(6.4, 0.1, cz - 6.4))
	_check(ok and not game.dying, "Along the back of the pit to the door vents (body %s)" % game.body.global_position)
	_check(left.is_blinking(), "Off the plate the left lamp breathes again")
	for i in range(900):
		if back.lit and back.time_until_dark() > 1.5: break
		await physics_frame
	ok = await _walk_body_to(Vector3(9.6, 0.1, cz - 6.4))
	_check(ok and not game.dying, "While the back lamp is lit, the body crosses the resting vents")
	_check(await _exit_to(4, Vector3(12.0, 0.1, cz - 6.4)), "Through the door into the fragment room")
	_check(game.body.global_position.x < -7.0, "In on the left of the fragment room")

func _fragment() -> void:
	print("Instalación 2 · sala 4: el fragmento")
	var star: SombraStarFragment = game.stars[0]
	game.body.global_position = Vector3(star.global_position.x, 0.1, star.global_position.z)
	await _frames(240)
	_check(state.has_star(), "The second fragment completes the star")
	await _until(func() -> bool: return state.current_sequence == "hub", 900)
	_check(state.current_sequence == "hub" and state.hub_spawn == "installation_2", "Back to the underground world (%s, %s)" % [state.current_sequence, state.hub_spawn])
