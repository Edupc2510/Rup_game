extends SceneTree
## Plays every sequence of the full game through the real scenes and scripts:
##   1 shadow tutorial (a simple bot runs, jumps, pulls levers and escapes the chase),
##   2 body tutorial (crates, plates, steam, noise, the monster, hiding, exit),
##   3 underground world (spawns, doors, fragments gate, patrol, capture),
##   4/5 installations (lever reachability, blinking lights, fragments),
##   6 the Extraction Core (phases, chase, socket, portal, ending).
## Run:  Godot --headless --path . --script res://tests/sequences_check.gd  [-- --only=s1]

var failures := 0
var game: Node
var state: Node
var only := ""

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="): only = arg.trim_prefix("--only=")
	call_deferred("_run")

func _check(condition: bool, label: String) -> void:
	if condition: print("  ok  ", label)
	else:
		failures += 1
		printerr("  FAIL ", label)

func _frames(n: int) -> void:
	for i in range(n): await physics_frame

func _tap(action: String) -> void:
	Input.action_press(action)
	await physics_frame
	await process_frame
	Input.action_release(action)
	await physics_frame

func _load(id: String) -> void:
	state.transitioning = false
	change_scene_to_file(state.SEQUENCES[id])
	await process_frame
	await process_frame
	await physics_frame
	game = current_scene
	state.current_sequence = id

func _run() -> void:
	state = root.get_node_or_null("GameState")
	if state == null:
		state = load("res://scripts/game/game_state.gd").new()
		state.name = "GameState"
		root.add_child(state)
		await process_frame
	if only == "" or only == "title": await _title_and_ending()
	if only == "" or only == "s1": await _shadow_tutorial()
	if only == "" or only == "s2": await _body_tutorial()
	if only == "" or only == "s3": await _hub()
	if only == "" or only == "s4": await _installation_1()
	if only == "" or only == "s5": await _installation_2()
	if only == "" or only == "s6": await _boss()
	print("Sequences check: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)

# =============================================================================================
func _shadow_tutorial() -> void:
	print("Sequence 1 · shadow tutorial")
	await _load("shadow_tutorial")
	_check(game.lights.size() == 11 and game.levers.size() == 2 and game.chaser != null, "The factory wall, its lights, levers and the monster silhouette are found")
	await _frames(10)
	_check(not game.dead and absf(game.shadow_y) < 0.05, "The shadow starts standing in the first light")
	var deaths := 0
	var was_dead := false
	var right := true
	var frames := 0
	var max_x := 0.0
	while frames < 60 * 150 and not game.finished:
		frames += 1
		if game.dead and not was_dead:
			deaths += 1
			if deaths <= 4: print("    death at x=%.2f y=%.2f msg=%s" % [game.shadow_x, game.shadow_y, game.message.text])
		was_dead = game.dead
		if game.dead:
			await physics_frame
			continue
		max_x = maxf(max_x, game.shadow_x)
		var go := _bot_should_move()
		if go != right:
			right = go
		if right: Input.action_press("move_right")
		else: Input.action_release("move_right")
		if game._lever_in_reach():
			Input.action_press("interact")
			await process_frame
			Input.action_release("interact")
		if game.grounded and _bot_should_jump():
			Input.action_press("jump")
			await physics_frame
			await physics_frame
			Input.action_release("jump")
			continue
		await physics_frame
	Input.action_release("move_right")
	print("    bot reached x = %.1f in %.1f s with %d death(s)" % [max_x, frames / 60.0, deaths])
	_check(game.levers[0].is_active and game.levers[1].is_active, "Both levers were pulled and their shutters rose")
	_check(game.chase_active or game.finished, "The monster's chase started")
	_check(game.finished, "The shadow reaches the hole and falls into it")
	_check(deaths <= 3, "The tutorial is fair: the bot needed %d retries" % deaths)
	await _frames(240)
	_check(state.current_sequence == "body_tutorial", "Falling through the hole leads to the body tutorial")
	# Dying in the chase replays it from where the monster appeared, with everything reset.
	await _load("shadow_tutorial")
	await _frames(5)
	for marker in game.markers:
		if marker.global_position.x < 102.0: marker.fired = true
	game.respawn = Vector2(101.0, 0.0)
	game._spawn(Vector2(104.6, 0.0))
	await _frames(30)
	_check(game.chase_active, "Chase test: the monster appears")
	game.levers[1].activate()
	game.shadow_x = 132.0
	game._die("test", true)
	await _frames(70)
	_check(not game.chase_active and absf(game.shadow_x - 101.0) < 0.5, "Death in the chase: back to where the monster appeared, monster gone")
	_check(not game.levers[1].is_active, "Death in the chase: the levers after that point are reset")
	Input.action_press("move_right")
	await _frames(60)
	Input.action_release("move_right")
	_check(game.chase_active, "Walking on replays the monster's entrance")
	var cam_mask: int = game.camera.cull_mask
	var physical_visible := false
	for caster in game.casters:
		for mesh in caster.find_children("*", "GeometryInstance3D", true, false):
			if (mesh as GeometryInstance3D).layers & cam_mask: physical_visible = true
	_check(not physical_visible, "The shadow tutorial camera never shows physical crates or girders")

func _bot_should_move() -> bool:
	# Wait in front of a crusher while it is down or about to come down.
	for hazard in game.hazards:
		var start: float = hazard.global_position.x - hazard.size.x * 0.5
		if hazard.active_time > 0.0 and start - game.shadow_x > 0.3 and start - game.shadow_x < 1.2:
			var cycle: float = hazard.active_time + hazard.inactive_time
			var t: float = fmod(hazard._clock + hazard.cycle_offset, cycle)
			if t < hazard.active_time or cycle - t < 0.9: return false
	return true

func _bot_should_jump() -> bool:
	var x: float = game.shadow_x
	var y: float = game.shadow_y
	for rect in game.platforms:
		var ahead: float = rect.position.x - (x + 0.4)
		if ahead > -0.05 and ahead < 0.9 and rect.end.y > y + 0.05 and rect.end.y - y <= 2.0 and rect.position.y < y + 1.5: return true
	for hazard in game.hazards:
		if hazard.active_time > 0.0: continue
		var ahead: float = hazard.global_position.x - hazard.size.x * 0.5 - x
		if ahead > 0.3 and ahead < 0.8: return true
	return not _supported(x + 0.45, y)

func _supported(x: float, y: float) -> bool:
	for rect in game.platforms:
		if x >= rect.position.x and x <= rect.end.x and absf(rect.end.y - y) < 0.06: return true
	for light in game.lights:
		var r: Rect2 = light.get_rect()
		if light.lit and light.has_floor and x >= r.position.x and x <= r.end.x and absf(r.position.y - y) < 0.06: return true
	return false

# =============================================================================================
func _body_tutorial() -> void:
	print("Sequence 2 · body tutorial")
	await _load("body_tutorial")
	_check(game.rooms.size() == 3 and game.monsters.size() == 1, "Three rooms and one Extractor")
	game._toggle_shadow()
	_check(game.physical_mode and not game.shadow_deployed, "The lit cave does not let the shadow go (too much light)")
	# Room A: crate onto the plate opens the door.
	var room_a: SombraRoom = game.rooms[0]
	var crate_a: SombraMovableBox = room_a.get_node("Crate")
	var door_a: SombraGate = room_a.get_node("ExitDoor")
	await _push(crate_a, Vector3(0, 0, -1), -4.0, "z")
	await _frames(10)
	_check(door_a.is_open, "Room A: the crate on the plate opens the door")
	await _walk_to_room(2)
	_check(game.room_index == 2, "The body walks into the boiler room")
	# Room B: steam kills while active.
	var vent: SombraHazard = game.rooms[1].get_node("SteamVent_A")
	vent._clock = 0.1
	game.body.global_position = vent.global_position + Vector3(0, 0.1, 0)
	await _frames(3)
	_check(game.dying, "Stepping into active steam restarts the room")
	await _frames(70)
	_check(not game.dying and game.body.global_position.distance_to(game.rooms[1].get_spawn_position()) < 0.6, "After the steam the body is back at the room entrance")
	var crate_b: SombraMovableBox = game.rooms[1].get_node("Crate")
	await _push(crate_b, Vector3(1, 0, 0), 3.5, "x")
	await _frames(10)
	_check((game.rooms[1].get_node("ExitDoor") as SombraGate).is_open, "Room B: the crate reaches the plate behind the boilers")
	await _walk_to_room(3)
	# Room C: noise brings the monster; hiding saves the body.
	var monster: SombraMonster = game.monsters[0]
	_check(monster.state == SombraMonster.State.DORMANT and monster.active, "The Extractor sleeps in its lair")
	var crate_c: SombraMovableBox = game.rooms[2].get_node("Crate")
	await _push(crate_c, Vector3(1, 0, 0), 3.0, "x")
	_check(monster.state != SombraMonster.State.DORMANT, "Scraping crates wakes it (noise meter full)")
	var locker: SombraHideSpot = game.rooms[2].get_node("Locker_A")
	game.body.global_position = locker.get_exit_position() + Vector3(0, 0.1, 0)
	await _frames(2)
	game._interact()
	_check(game.hiding_in == locker and game.body.get_meta("hidden"), "E hides the body in the locker")
	var seen_chase := false
	for i in range(60 * 45):
		await physics_frame
		if monster.state == SombraMonster.State.CHASE: seen_chase = true
		if monster.state == SombraMonster.State.DORMANT: break
	_check(not seen_chase and not game.dying, "Hidden, the monster never sees the body")
	_check(monster.state == SombraMonster.State.DORMANT, "It searches, gives up and returns to its lair (state %s)" % monster.get_state_name())
	game._interact()
	_check(game.hiding_in == null and not game.body.get_meta("hidden"), "E leaves the locker")
	# Being seen in the open means a chase and a capture.
	monster.wake(game.body.global_position)
	game.body.global_position = Vector3(-3, 0.1, game.rooms[2].get_center_z() - 4)
	var caught := false
	for i in range(60 * 20):
		await physics_frame
		if game.dying: caught = true; break
	_check(caught, "Seen in the open, the Extractor chases and catches the body")
	await _frames(80)
	_check(monster.state == SombraMonster.State.DORMANT and not game.dying, "After a capture the room and the monster reset")
	await _push(crate_c, Vector3(1, 0, 0), 4.0, "x")
	await _push(crate_c, Vector3(0, 0, -1), game.rooms[2].get_center_z() - 6.0, "z")
	await _frames(10)
	_check((game.rooms[2].get_node("ExitDoor") as SombraGate).is_open, "Room C: the crate opens the exit")
	monster.active = false
	game.body.global_position = Vector3(5.5, 0.1, game.rooms[2].get_back_z() + 1.0)
	Input.action_press("move_forward")
	await _frames(90)
	Input.action_release("move_forward")
	await _frames(200)
	_check(state.current_sequence == "hub", "Leaving the storeroom opens the underground world")

## Pushes `crate` along `direction` until its `axis` reaches `target` (teleporting the body
## behind it every frame, like library_check).
func _push(crate: SombraMovableBox, direction: Vector3, target: float, axis: String) -> void:
	for i in range(1200):
		var value: float = crate.global_position.x if axis == "x" else crate.global_position.z
		if (direction.x + direction.z > 0.0 and value >= target) or (direction.x + direction.z < 0.0 and value <= target): break
		var bounds: AABB = crate.get_collision_aabb()
		game.body.global_position = bounds.get_center() - direction * (bounds.size.x * 0.5 + 0.45) + Vector3(0, -bounds.size.y * 0.5 + 0.08, 0)
		game._try_push(direction, 1.0 / 60.0)
		await physics_frame
		if game.dying: return

func _walk_to_room(index: int) -> void:
	var room: SombraRoom = game.rooms[index - 2]
	game.body.global_position = Vector3(5.5, 0.1, room.get_back_z() + 1.0)
	Input.action_press("move_forward")
	for i in range(200):
		await physics_frame
		if game.room_index == index: break
	Input.action_release("move_forward")
	await _frames(5)

# =============================================================================================
func _hub() -> void:
	print("Sequence 3 · underground world")
	state.fragments.clear()
	state.hub_spawn = ""
	await _load("hub")
	await _frames(20)
	_check(game.spawn != null and game.spawn.spawn_id == "arrival", "The body appears in the arrival crater")
	_check(game.body.is_on_floor(), "It stands on the crater floor")
	var doors := get_nodes_in_group("sombra_sequence_door")
	_check(doors.size() == 3, "Two installation entrances and the core gate")
	var core: SombraSequenceDoor
	var entrance_1: SombraSequenceDoor
	for d in doors:
		if d.target_sequence == "boss": core = d
		if d.target_sequence == "installation_1": entrance_1 = d
	_check(core.try_enter() == core.locked_message, "Without the star the core stays shut")
	# Walking: the body moves and the camera follows.
	var start: Vector3 = game.body.global_position
	Input.action_press("move_right")
	await _frames(60)
	Input.action_release("move_right")
	_check(game.body.global_position.distance_to(start) > 2.0, "WASD walks the body through the crater")
	# The patrol moves; being seen leads to capture and respawn.
	var monster: SombraMonster = get_first_node_in_group("sombra_monster")
	var m_start := monster.global_position
	await _frames(120)
	_check(monster.global_position.distance_to(m_start) > 1.0 and monster.state == SombraMonster.State.PATROL, "The Extractor patrols its route")
	var forward := Vector3(sin(monster.rotation.y), 0, cos(monster.rotation.y))
	game.body.global_position = monster.global_position + forward * 6.0 + Vector3(0, 0.3, 0)
	var caught := false
	for i in range(60 * 12):
		await physics_frame
		if game.dying: caught = true; break
	_check(caught, "Seen on the road, the body is chased and caught")
	await _frames(80)
	_check(game.body.global_position.distance_to(game.spawn.global_position) < 1.0, "The body wakes again at its spawn point")
	# Entrances.
	game.body.global_position = entrance_1.global_position + Vector3(0, 0.2, 0)
	await _frames(2)
	game._use_door(entrance_1)
	await _frames(150)
	_check(state.current_sequence == "installation_1" and state.hub_spawn == "installation_1", "The first entrance leads into the first installation")
	state.fragments = {"installation_1": true, "installation_2": true}
	state.hub_spawn = "installation_2"
	await _load("hub")
	await _frames(10)
	_check(game.spawn.spawn_id == "installation_2", "Coming back, the body appears at the installation it left")
	for d in get_nodes_in_group("sombra_sequence_door"):
		if d.guarded_fragment != "": _check(d.try_enter() == d.done_message, "A finished installation stays closed (%s)" % d.target_sequence)
	for d in get_nodes_in_group("sombra_sequence_door"):
		if d.target_sequence == "boss":
			d.try_enter()
	await _frames(150)
	_check(state.current_sequence == "boss", "With the complete star the core opens")

# =============================================================================================
func _installation_1() -> void:
	print("Sequence 4 · first installation")
	state.fragments.clear()
	await _load("installation_1")
	_check(game.rooms.size() == 4 and game.fragment_id == "installation_1", "The demo rooms form the first installation")
	_check(not game.rooms[2].release_on_back and game.rooms[2].release_on_left, "Room three forces the LEFT -> BACK projection route")
	var star: SombraStarFragment = game.stars[0]
	game.room_index = 4
	game._enter_room(4)
	game.body.global_position = Vector3(star.global_position.x, game.rooms[3].global_position.y + 0.1, star.global_position.z)
	await _frames(240)
	_check(state.has_fragment("installation_1"), "The star fragment is stored")
	await _frames(300)
	_check(state.current_sequence == "hub" and state.hub_spawn == "installation_1", "After the fragment card, back to the underground world")

# =============================================================================================
func _installation_2() -> void:
	print("Sequence 5 · second installation")
	await _load("installation_2")
	_check(game.rooms.size() == 4, "Four rooms")
	# Room 1: release while lit, climb the crate shadows, pull the lever before the light dies.
	var lamp: SombraLantern = game.rooms[0].get_node("BreathingLantern")
	_check(lamp.is_blinking(), "The breathing lantern blinks by itself")
	await _until(func() -> bool: return lamp.lit and lamp.time_until_dark() > 3.5, 600)
	game.body.global_position = Vector3(-3, 0.1, -6)
	await _frames(2)
	game._toggle_shadow()
	_check(game.shadow_deployed and game._wall_at(game.shadow_u) == "BACK", "Room 1: the shadow is released on the blinking light")
	await _until(func() -> bool: return not lamp.lit, 400)
	await _frames(3)
	_check(not game.shadow_deployed and game.physical_mode, "When the light dies the shadow returns to the body")
	await _until(func() -> bool: return lamp.lit and lamp.time_until_dark() > 3.5, 600)
	_check(await _shadow_reaches_lever(Vector3(-3, 0.1, -6), [[2.7, 3.2]], "Lever_1", 0), "Room 1: the tall crate's shadow reaches the lever")
	await _frames(70)
	_check((game.rooms[0].get_node("ExitDoor") as SombraGate).is_open, "Room 1: the lever opens the door")
	# Room 2: the plate fixes the left lantern; the shadow crosses the corner.
	game._enter_room(2)
	var r2: SombraRoom = game.rooms[1]
	var left: SombraLantern = r2.get_node("LeftLantern")
	var back: SombraLantern = r2.get_node("BackLantern")
	left.set_mechanism_active(true)
	_check(not left.is_blinking() and left.lit, "Room 2: the power plate keeps the left lantern lit")
	await _until(func() -> bool: return back.lit and back.time_until_dark() > 2.6, 600)
	var cz: float = r2.get_center_z()
	game.body.global_position = Vector3(-8.6, 0.1, cz - 7.5)
	await _frames(2)
	game._toggle_shadow()
	_check(game.shadow_deployed and game._wall_at(game.shadow_u) == "LEFT", "Room 2: the shadow starts on the left wall")
	Input.action_press("move_right")
	var crossed := false
	for i in range(180):
		await physics_frame
		if game._lever_in_reach(): crossed = true; break
	Input.action_release("move_right")
	_check(crossed and game._wall_at(game.shadow_u) == "BACK", "Room 2: it crosses the corner and reaches the lever while both lights are on")
	if crossed: await _tap("interact")
	await _frames(70)
	_check((r2.get_node("ExitDoor") as SombraGate).is_open, "Room 2: the lever opens the door")
	game._toggle_shadow()
	# Room 3: the body brakes the saw; two levers.
	game._enter_room(3)
	var r3: SombraRoom = game.rooms[2]
	var saw: SombraHazard = r3.get_node("WallSaw")
	game.body.global_position = r3.get_node("SawBrake").global_position + Vector3(0, 0.1, 0)
	await _frames(5)
	_check(not saw.enabled, "Room 3: standing on the plate stops the saw")
	_check(await _shadow_reaches_lever(game.body.global_position, [[3.6, 3.2]], "Lever_3A", 2), "Room 3: the tall crate's shadow reaches the first lever")
	var cart: SombraLantern = r3.get_node("CartLantern")
	await _until(func() -> bool: return cart.lit and cart.time_until_dark() > 2.0, 600)
	await _release_from(Vector3(8.6, 0.1, r3.get_center_z() + 1.0))
	_check(game.shadow_deployed and game._wall_at(game.shadow_u) == "RIGHT", "Room 3: the shadow goes onto the cart lamp's light")
	_check(await _shadow_walk_to_lever(), "Room 3: it reaches the second lever before the cart lamp dies")
	await _frames(70)
	_check((r3.get_node("ExitDoor") as SombraGate).is_open, "Room 3: both levers open the door")
	game._recall_shadow("")
	# Room 4: the second fragment.
	state.fragments = {"installation_1": true}
	game._enter_room(4)
	var star: SombraStarFragment = game.stars[0]
	game.body.global_position = Vector3(star.global_position.x, 0.1, star.global_position.z)
	await _frames(500)
	_check(state.has_star(), "The second fragment completes the star")
	_check(state.current_sequence == "hub" and state.hub_spawn == "installation_2", "Back to the underground world")

## Puts the deployed shadow standing at (u-offset x on its wall, y) positions in order and checks
## the named lever becomes reachable, then pulls it. `room` is 0-based.
func _shadow_reaches_lever(body_pos: Vector3, stands: Array, lever_name: String, room: int) -> bool:
	if not game.shadow_deployed:
		game.body.global_position = body_pos
		await _frames(2)
		game._toggle_shadow()
	if not game.shadow_deployed: return false
	var lever: SombraLever = game.rooms[room].get_node(lever_name)
	for stand in stands:
		game.shadow_u = 30.0 + float(stand[0]) if game._wall_at(game.shadow_u) == "BACK" else game.shadow_u
		game.shadow_y = float(stand[1]) + 0.3
		game.shadow_vy = 0.0
		await _frames(20)
	var ok: bool = game._lever_in_reach() == lever
	if ok:
		await _tap("interact")
		ok = lever.is_active
	game._recall_shadow("")
	return ok

## Releases the shadow from `body_pos` (recalling any shadow left on a wall first).
func _release_from(body_pos: Vector3) -> void:
	if game.shadow_deployed: game._recall_shadow("")
	game.body.global_position = body_pos
	await _frames(2)
	game.projection_dirty = true
	await _frames(1)
	game._toggle_shadow()

## Walks the controlled shadow toward the nearest projected/wall lever; pulls it when in reach.
func _shadow_walk_to_lever(max_frames: int = 150) -> bool:
	if not game.shadow_deployed or game.physical_mode: return false
	var target := INF
	for entry in game.lever_shadows:
		if absf(float(entry.u) - game.shadow_u) < absf(target - game.shadow_u): target = float(entry.u)
	if target == INF: return false
	var action := "move_right" if target > game.shadow_u else "move_left"
	Input.action_press(action)
	var reached := false
	for i in range(max_frames):
		await physics_frame
		if game._lever_in_reach(): reached = true; break
		if not game.shadow_deployed: break
	Input.action_release(action)
	if reached: await _tap("interact")
	return reached

func _until(condition: Callable, max_frames: int) -> void:
	for i in range(max_frames):
		if condition.call(): return
		await physics_frame

# =============================================================================================
func _boss() -> void:
	print("Sequence 6 · the Extraction Core")
	state.fragments = {"installation_1": true, "installation_2": true}
	await _load("boss")
	await _frames(10)
	var director: Node = game.get_node("BossDirector")
	_check(game.rooms.size() == 4 and director != null, "Four phases and the boss director")
	var m1: SombraMonster = game.rooms[0].get_node("Extractor_Phase1")
	_check(m1.active and m1.ranged_catch, "Phase 1: the machine watches from behind the grate")
	var m3: SombraMonster = game.rooms[2].get_node("Extractor_Phase3")
	_check(not m3.active, "Monsters of other rooms stay still")
	# Phase 1: its sight through the breach kills; cover protects.
	game.body.global_position = Vector3(-5, 0.1, -3)
	m1.rotation.y = 0.0
	var caught := false
	for i in range(240):
		await physics_frame
		if game.dying: caught = true; break
	_check(caught, "Phase 1: standing in its searchlight is deadly")
	await _frames(80)
	var lamp: SombraLantern = game.rooms[0].get_node("Lantern")
	director._surge_timer = director.p1_surge_interval - 0.05
	lamp.lit = true
	await _frames(5)
	_check(not lamp.lit, "Phase 1: the machine chokes the lanterns periodically")
	# Phase 1 puzzle with the crates in place.
	game.rooms[0].get_node("SmallCrate").global_position = Vector3(8.2, 0, -3.5)
	game.rooms[0].get_node("TallCrate").global_position = Vector3(8.2, 0, -0.6)
	m1.active = false
	await _until(func() -> bool: return lamp.lit, 400)
	game.projection_dirty = true
	await _frames(2)
	await _release_from(Vector3(8.6, 0.1, -5.6))
	_check(game.shadow_deployed and game._wall_at(game.shadow_u) == "RIGHT", "Phase 1: the shadow goes onto the right wall")
	game.shadow_u = 49.6
	game.shadow_y = 3.5
	await _frames(20)
	_check(game._lever_in_reach() == game.rooms[0].get_node("Lever_1"), "Phase 1: the stacked crate shadows reach the lever")
	await _tap("interact")
	game._recall_shadow("")
	await _frames(70)
	_check((game.rooms[0].get_node("ExitDoor") as SombraGate).is_open, "Phase 1: the antechamber door opens")
	# Phase 2: two levers, one powered by the plate.
	game._enter_room(2)
	var r2: SombraRoom = game.rooms[1]
	var m2: SombraMonster = r2.get_node("Extractor_Phase2")
	_check(m2.active and not m1.active, "Phase 2: the machine now walks the pump hall")
	m2.active = false
	(r2.get_node("RightLantern") as SombraLantern).set_mechanism_active(true)
	var left2: SombraLantern = r2.get_node("LeftLantern")
	for item in [[Vector3(-8.6, 0.1, r2.get_center_z() - 1.5), "Lever_2A"], [Vector3(8.6, 0.1, r2.get_center_z() + 0.5), "Lever_2B"]]:
		await _until(func() -> bool: return left2.lit and left2.time_until_dark() > 2.5, 600)
		await _release_from(item[0])
		_check(await _shadow_walk_to_lever(), "Phase 2: %s is reachable" % item[1])
		game._recall_shadow("")
	await _frames(70)
	_check((r2.get_node("ExitDoor") as SombraGate).is_open, "Phase 2: both levers open the door")
	# Phase 3: the chase starts by itself.
	game._enter_room(3)
	game.body.global_position = game.rooms[2].get_spawn_position() + Vector3(0, 0.1, 0)
	await _frames(int(director.p3_delay * 60) + 20)
	_check(m3.active and m3.state == SombraMonster.State.CHASE, "Phase 3: the machine hunts the body")
	m3.active = false
	await _release_from(Vector3(1.5, 0.1, game.rooms[2].get_center_z() - 7.5))
	_check(await _shadow_walk_to_lever(), "Phase 3: the exit lever is a few steps from the release point")
	game._recall_shadow("")
	await _frames(70)
	_check((game.rooms[2].get_node("ExitDoor") as SombraGate).is_open, "Phase 3: the corridor door opens")
	# Phase 4: open the cage with the shadow, place the star, the portal opens.
	game._enter_room(4)
	var r4: SombraRoom = game.rooms[3]
	(r4.get_node("Extractor_Core") as SombraMonster).active = false
	var socket: SombraStarSocket = r4.get_node("StarSocket")
	_check(not socket.can_interact(socket.global_position + Vector3(0, 0, 2.0)), "Phase 4: the socket is caged")
	await _release_from(Vector3(-8.6, 0.1, r4.get_center_z() + 7.4))
	_check(game.shadow_deployed and game._wall_at(game.shadow_u) == "LEFT", "Phase 4: the shadow goes onto the core lantern's light")
	game.shadow_u = 7.0
	game.shadow_y = 3.5
	await _frames(20)
	_check(game._lever_in_reach() == r4.get_node("Lever_Core"), "Phase 4: the crate shadows reach the cage lever")
	await _tap("interact")
	game._recall_shadow("")
	await _frames(80)
	game.body.global_position = socket.global_position + Vector3(0, 0.1, 1.6)
	await _frames(2)
	_check(socket.can_interact(game.body.global_position), "Phase 4: the cage opened")
	game._interact()
	_check(socket.placed, "Phase 4: the star is placed in the socket")
	await _frames(300)
	_check((r4.get_node("Portal") as Node3D).visible and (r4.get_node("ExitDoor") as SombraGate).is_open, "The machine dies and the portal opens")
	game.body.global_position = Vector3(5.5, 0.1, r4.get_back_z() + 1.0)
	Input.action_press("move_forward")
	await _frames(80)
	Input.action_release("move_forward")
	await _frames(250)
	_check(state.current_sequence == "ending", "Walking into the portal ends the story")

# =============================================================================================
func _title_and_ending() -> void:
	print("Title and ending")
	state.fragments = {"installation_1": true}
	await _load("title")
	await _until(func() -> bool: return game._ready_for_input, 60 * 10)
	_check(game._ready_for_input, "The title fades in and waits for Space")
	game._continue()
	await _frames(150)
	_check(state.current_sequence == "shadow_tutorial" and state.fragment_count() == 0, "Space starts a new game from the shadow tutorial")
	await _load("ending")
	await _until(func() -> bool: return game._ready_for_input, 60 * 15)
	game._continue()
	await _frames(150)
	_check(state.current_sequence == "title", "The ending returns to the title")
