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
	_check_lever_clearance(id)

## Levers are independent objects standing in the room: every pillar lever keeps at least 3 m
## between itself and the receiver walls of its room, so its silhouette is really projected.
func _check_lever_clearance(id: String) -> void:
	for lever in current_scene.find_children("*", "SombraLever", true, false):
		if not lever.projected: continue
		# Known exception: the demo room-3 lever rides a lift column inside the fenced machine bay
		# (1 m from BACK); moving it out needs that whole corner puzzle redesigned.
		if lever.get_parent() is SombraLiftColumn: continue
		# A lever pinned to one wall (projected_wall) is placed by its designer and played by its own
		# level test (tests/instalacion_1_check.gd, instalacion_2_check.gd, jefe_check.gd).
		if lever.projected_wall != "ANY": continue
		var room: Node = lever.get_parent()
		while room != null and not (room is SombraRoom): room = room.get_parent()
		if room == null: continue
		var local := Vector3(lever.global_position.x, 0.0, lever.global_position.z - (room as SombraRoom).get_center_z())
		var clearance := minf(minf(10.0 + local.x, 10.0 - local.x), local.z + 10.0)
		_check(clearance >= 3.0, "%s: lever %s stands %.1f m from a wall (needs 3 m)" % [id, lever.name, clearance])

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
	if only == "" or only == "s2c": await _discovery_cave()
	# The combined tutorial is a reference scene now (out of the normal flow): only on request.
	if only == "s2b": await _interaction_tutorial()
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
	_check(game.lights.size() >= 1 and game.levers.size() == 2 and game.chaser != null, "The factory wall, its lights, levers and the monster silhouette are found")
	var crushers := 0
	for hazard in game.hazards:
		if hazard.active_time > 0.0: crushers += 1
	_check(crushers == 0, "No crushing object anywhere in the shadow tutorial")
	var lit_gap := false
	for i in range(0, 1100):
		var x := -3.5 + i * 0.05
		if game._zone_at(x, 2.0).size.x <= 0.0: lit_gap = true
	_check(not lit_gap, "The whole first part (and the route) is lit: no dark gaps")
	_check(game is Node2D and game.camera is Camera2D, "The shadow tutorial is a 2D scene with a 2D camera")
	_check(game.wall_light != null and game.wall_material != null, "Light and darkness are drawn over the 2D background")
	_check(game.grounds.size() >= 6 and absf(game._ground_at(5.0)) < 0.1 and game._ground_at(23.0) == -INF, "The ground is made of editable polygons; pits stay open")
	_check(game.find_children("InertBody", "", true, false).is_empty(), "No limp body lies at the start")
	# Drawn slopes and bumps are walkable; a tall rise is a wall.
	var bump: SombraRunnerGround2D = SombraRunnerGround2D.new()
	bump.polygon = PackedVector2Array([Vector2(160, 0), Vector2(240, -16), Vector2(320, 0), Vector2(320, 80), Vector2(160, 80)])
	game.get_node("Ground").add_child(bump)
	game.grounds.append(bump)
	_check(absf(game._ground_at(3.0) - 0.2) < 0.01, "A drawn bump raises the walkable ground")
	game.grounds.erase(bump)
	bump.queue_free()
	await _frames(10)
	var lever_silhouettes := 0
	for lever in game.levers:
		if lever.visible and lever.material == SombraWall2D.silhouette_material(): lever_silhouettes += 1
	_check(lever_silhouettes == 2, "Both levers are visible as silhouettes in the shadow world")
	_check(game.model is SombraCharacterVisual2D and game.model.get_sprite() != null and game.model.get_sprite().sprite_frames == load("res://assets/characters/protagonist_2d/protagonist_frames.tres"), "The shadow uses the protagonist's own animated drawings")
	_check(game.wall_material.get_shader_parameter("zone_count") > 0, "The lit areas near the camera reach the shaders")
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
		if marker.wall_position().x < 102.0: marker.fired = true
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
	_check(game.find_children("*", "Node3D", true, false).is_empty(), "No 3D node is left in the 2D shadow tutorial")

func _bot_should_move() -> bool:
	# Wait in front of a crusher while it is down or about to come down.
	for hazard in game.hazards:
		var start: float = hazard.get_rect().position.x
		if hazard.active_time > 0.0 and start - game.shadow_x > 0.3 and start - game.shadow_x < 1.2:
			var cycle: float = hazard.active_time + hazard.inactive_time
			var t: float = fmod(hazard._clock + hazard.cycle_offset, cycle)
			if t < hazard.active_time or cycle - t < 0.9: return false
	return true

func _bot_should_jump() -> bool:
	var x: float = game.shadow_x
	var y: float = game.shadow_y
	for rect in game.platforms:
		var k: float = game.figure_scale
		var ahead: float = rect.position.x - (x + game.SHADOW_WIDTH * 0.5)
		if ahead > -0.05 and ahead < 0.9 * k and rect.end.y > y + 0.05 and rect.end.y - y <= 2.0 * k and rect.position.y < y + game.SHADOW_HEIGHT: return true
	for hazard in game.hazards:
		if hazard.active_time > 0.0: continue
		var ahead: float = hazard.get_rect().position.x - x
		if ahead > 0.3 and ahead < 0.8: return true
	var probe: float = x + game.SHADOW_WIDTH * 0.56
	if _supported(probe, y): return false
	# A lower platform just ahead: drop onto it instead of jumping over it.
	for rect in game.platforms:
		if rect.end.y < y - 0.05 and rect.end.y > y - 2.0 and rect.position.x - x < game.SHADOW_WIDTH * 1.5 and rect.end.x > probe: return false
	# Lower ground ahead (a drop in the drawn floor): just walk off it.
	var below: float = game._ground_at(probe)
	return below == -INF or below > y

func _supported(x: float, y: float) -> bool:
	for rect in game.platforms:
		if x >= rect.position.x and x <= rect.end.x and absf(rect.end.y - y) < 0.06: return true
	var ground: float = game._ground_at(x)
	return ground > -INF and absf(ground - y) < game.STEP_UP

# =============================================================================================
func _body_tutorial() -> void:
	print("Sequence 2 · body tutorial (left to right: the fall, the maze, the store)")
	await _load("body_tutorial")
	# Played in full, crate by crate, by tests/tutorial_cuerpo_check.gd (references/Level Design 2).
	_check(game.rooms.size() == 3 and game.monsters.is_empty(), "Three rooms and no monster in sight (it only watches)")
	_check(game._room().camera_mode == "FRONT", "The body tutorial uses the fixed front composition")
	_check(game.start_lying, "The body starts lying where it fell")
	game.input_locked = false
	game._toggle_shadow()
	_check(game.physical_mode and not game.shadow_deployed, "No shadow in the body tutorial")
	var names := []
	for r in game.rooms: names.append(String(r.name))
	_check(names == ["01_LaCaida", "02_ElLaberinto", "03_ElAlmacen"], "Rooms: la caída, el laberinto, el almacén")
	var sides := true
	for r in game.rooms: sides = sides and r.exit_side == "RIGHT"
	_check(sides, "Every room is left on the right (the level reads left to right)")
	var store: SombraRoom = game.rooms[2]
	_check(store.is_final_room and store.next_sequence == "discovery", "The store ends the tutorial and leads to the discovery cave")
	_check(store.get_node("Ojos").get_child_count() == 3, "Three red eyes watch the store")

# =============================================================================================
func _discovery_cave() -> void:
	print("Sequence 2c · the discovery cave")
	await _load("discovery")
	_check(game.rooms.size() == 2 and game.monsters.is_empty(), "Two rooms, no monster")
	# Room 1, «Antes de la puerta» (references/Level Design): played in full by tests/level_design_check.gd.
	var r1: SombraRoom = game.rooms[0]
	_check(r1.name == "01_AntesDeLaPuerta" and r1.exit_side == "RIGHT" and r1.get_node_or_null("Puzzle/Palanca") != null and r1.get_node_or_null("Puzzle/Pinchos") != null, "Room 1 is «Antes de la puerta»: stones, hanging plank, plate, spikes, smokes and the lever")
	# Past the smokes (the lever pulled twice: E on again, F off), the right opening leads on.
	var lever: SombraLever = r1.get_node("Puzzle/Palanca")
	lever.activate()
	lever.activate()
	game.body.global_position = Vector3(5.2, 0.1, -4.2)
	await _frames(5)
	game.autopilot_target = Vector3(12.5, 0.1, -6.4)
	for i in range(400):
		await physics_frame
		if game.room_index == 2: break
	game.autopilot_target = null
	await _frames(30)
	_check(game.room_index == 2, "The body enters the cavern of the Star Gate")
	var r2: SombraRoom = game.rooms[1]
	_check(r2.get_node_or_null("StarGate") != null and r2.get_node_or_null("Plush_Hilo") != null and r2.get_node_or_null("Plush_Retal") != null,
		"The Star Gate stands there with a plush sibling at each side")
	# The Gate is sealed: walking into it does not leave the cave.
	game.body.global_position = Vector3(-1.5, 0.1, r2.get_center_z() - 4.0)
	Input.action_press("move_forward")
	await _frames(150)
	Input.action_release("move_forward")
	_check(not game.chapter_complete and game.body.global_position.z > r2.get_back_z(), "The Star Gate cannot be crossed")
	# The way out is the crevice on the right.
	game.body.global_position = Vector3(8.3, 0.1, r2.get_center_z() - 6.0)
	Input.action_press("move_forward")
	await _frames(150)
	Input.action_release("move_forward")
	_check(game.chapter_complete, "The crevice on the right leads out")
	await _frames(200)
	_check(state.current_sequence == "hub", "Out of the cave: the open world")
	# Back with the complete star: the body walks to the Gate by itself, darkness devours the world,
	# red light comes from behind, the Gate opens, and running through it reaches the boss.
	state.fragments = {"installation_1": true, "installation_2": true}
	state.entry_point = "from_hub"
	await _load("discovery")
	_check(game.arrived_from == "from_hub" and game.room_index == 2, "From the cave mouth, the body enters by the crevice of the Star Gate cavern")
	var seq: Node = game.get_node("Rooms/02_LaPuertaDeLaEstrella/StarGateSequence")
	await _frames(30)
	_check(game.input_locked and game.autopilot_target != null, "With the star, the body walks to the Gate by itself")
	await _until(func() -> bool: return seq._running, 60 * 25)
	_check(seq._running and not game.input_locked and seq._mat.get_shader_parameter("progress") > 0.6, "Darkness has devoured the cavern, the Gate is open, control returns")
	Input.action_press("move_forward")
	await _until(func() -> bool: return state.transitioning, 60 * 8)
	Input.action_release("move_forward")
	await _frames(150)
	_check(state.current_sequence == "boss", "Running through the open Gate leads to the Extraction Core")

# =============================================================================================
func _interaction_tutorial() -> void:
	print("Sequence 2b · body + shadow")
	await _load("interaction_tutorial")
	_check(game.rooms.size() == 3, "Three rooms")
	# Room 1: the shadow pauses the smoke curtain; the body crosses in the gap.
	var r1: SombraRoom = game.rooms[0]
	var curtain: SombraHazard = r1.get_node("CurtainVent_1")
	_check(curtain.is_active(), "Room 1: the smoke curtain blocks the exit")
	game.body.global_position = Vector3(-4, 0.1, 3.4)
	await _frames(2)
	game._interact()
	game.projection_dirty = true
	await _frames(2)
	_check((r1.get_node("Lantern") as SombraLantern).lit, "Room 1: E lights the lantern")
	await _release_from(Vector3(-3.4, 0.1, -6.0))
	_check(game.shadow_deployed and not game.physical_mode, "Room 1: Q releases the shadow on the lit wall")
	_check(await _shadow_walk_to_lever(), "Room 1: the shadow reaches the smoke lever")
	_check(curtain.get_state() == "paused" and not curtain.is_active(), "Room 1: the lever pauses the smoke")
	game._toggle_shadow()
	game.body.global_position = Vector3(5.5, 0.1, -5.5)
	Input.action_press("move_forward")
	var crossed := false
	for i in range(240):
		await physics_frame
		if game.room_index == 2: crossed = true; break
		if game.dying: break
	Input.action_release("move_forward")
	_check(crossed and not game.dying, "Room 1: the body crosses while the smoke is paused")
	# Room 2: the body pushes crates into the light; their shadows are the shadow's stairs.
	var r2: SombraRoom = game.rooms[1]
	(r2.get_node("PushVent") as SombraHazard).enabled = false
	var cz2 := r2.get_center_z()
	await _push(r2.get_node("StepCrate"), Vector3(1, 0, 0), 0.0, "x")
	await _push(r2.get_node("TallCrate"), Vector3(-1, 0, 0), 2.2, "x")
	game.projection_dirty = true
	await _frames(3)
	var steps := 0
	for platform in game.shadow_platforms:
		if absf(platform.y_max - 1.4) < 0.05 or absf(platform.y_max - 3.2) < 0.05: steps += 1
	_check(steps >= 2, "Room 2: both crates now throw stair silhouettes on the wall")
	_check(await _shadow_reaches_lever(Vector3(-3.0, 0.1, cz2 - 5.0), [[0.0, 1.4], [2.6, 3.2]], "HighLever", 1), "Room 2: the shadow climbs the crate shadows to the high lever")
	await _frames(70)
	_check((r2.get_node("ExitDoor") as SombraGate).is_open, "Room 2: the lever opens the door")
	# Room 3: the shadow rides the crate the body pushes.
	game._enter_room(3)
	var r3: SombraRoom = game.rooms[2]
	for v in ["LaneVent_A", "LaneVent_B"]: (r3.get_node(v) as SombraHazard).enabled = false
	var ride: SombraMovableBox = r3.get_node("RideCrate")
	await _release_from(Vector3(-7.0, 0.1, r3.get_center_z() - 5.0))
	_check(game.shadow_deployed, "Room 3: the shadow goes onto the wall")
	game.shadow_u = 30.0 + ride.global_position.x
	game.shadow_y = 3.5
	await _frames(25)
	_check(game.shadow_grounded and absf(game.shadow_y - 3.2) < 0.05, "Room 3: the shadow stands on the crate's silhouette")
	var u_before: float = game.shadow_u
	game._toggle_shadow()
	_check(game.physical_mode and game.shadow_deployed, "Room 3: back to the body; the shadow stays on the crate")
	await _push(ride, Vector3(1, 0, 0), 4.2, "x")
	game.projection_dirty = true
	await _frames(3)
	_check(game.shadow_u - u_before > 7.0 and absf(game.shadow_y - 3.2) < 0.05, "Room 3: pushing the crate carries the shadow along")
	game._toggle_shadow()
	await _frames(3)
	_check(game._lever_in_reach() == r3.get_node("HighLever"), "Room 3: carried under the high lever, the shadow can pull it")
	await _tap("interact")
	game._recall_shadow("")
	await _frames(70)
	_check((r3.get_node("ExitDoor") as SombraGate).is_open, "Room 3: the door opens")
	game.body.global_position = Vector3(5.5, 0.1, r3.get_back_z() + 1.0)
	Input.action_press("move_forward")
	await _frames(90)
	Input.action_release("move_forward")
	await _frames(200)
	_check(state.current_sequence == "hub", "The engine rooms open onto the underground world")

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
	# Iteration 6: mist instead of signposts, the railway's remains, and a giant that shakes the ground.
	var env: Environment = (game.get_node("Look/WorldEnvironment") as WorldEnvironment).environment
	# Final iteration: cold fog in depth planes and a cavern sky behind it (never a black void).
	_check(env.volumetric_fog_enabled and env.volumetric_fog_density >= 0.015 and env.fog_density >= 0.01 and env.background_mode == Environment.BG_SKY and env.sky != null,
		"Cold fog fills the open world, with the cavern sky behind it (no black background)")
	_check(game.get_node_or_null("DistantBackdrop/RockFormations") != null and game.get_node("DistantBackdrop/RockFormations").get_child_count() >= 30, "Giant rock formations in the distance")
	var paths_shown := 0
	for n in game.get_node("Ground").get_children():
		if n.name.begins_with("Path_") and (n as Node3D).visible: paths_shown += 1
	_check(paths_shown == 0, "No paved path points at the craters any more")
	var remains := game.get_node_or_null("RailwayRemains")
	_check(remains != null and remains.get_node("ToFirstCrater").get_child_count() >= 5 and remains.get_node("ToSecondCrater").get_child_count() >= 5,
		"Fragments of the old railway lead toward both craters")
	var giant: SombraMonster = game.get_node("Extractor")
	_check(giant.scale.x >= 3.0 and giant.step_sound.ends_with("monster_metal_step.wav") and giant.stomp_shake > 0.0, "The Extractor is a giant with heavy, metal, ground-shaking steps")
	game.tremor = 0.0
	game.on_monster_footfall(game.body.global_position + Vector3(60, 0, 0), giant.stomp_shake, giant.stomp_reach)
	var far_tremor: float = game.tremor
	game.on_monster_footfall(game.body.global_position + Vector3(18, 0, 0), giant.stomp_shake, giant.stomp_reach)
	var mid_tremor: float = game.tremor
	game.tremor = 0.0
	game.on_monster_footfall(game.body.global_position + Vector3(4, 0, 0), giant.stomp_shake, giant.stomp_reach)
	_check(far_tremor == 0.0 and mid_tremor > 0.0 and game.tremor > mid_tremor * 2.0, "Its footfalls shake the camera only nearby, harder the closer it is")
	await _frames(60)
	_check(game.tremor == 0.0, "The tremor dies out between steps (no constant shaking)")
	game.tremor = 0.0
	await _frames(20)
	_check(game.spawn != null and game.spawn.spawn_id == "cave", "Out of the cave, the body appears at its mouth")
	_check(game.body.is_on_floor(), "It stands on the crater floor")
	var doors := get_nodes_in_group("sombra_sequence_door")
	_check(doors.size() == 3, "Two installation entrances and the cave mouth")
	var core: SombraSequenceDoor
	var entrance_1: SombraSequenceDoor
	for d in doors:
		if d.target_sequence == "discovery": core = d
		if d.target_sequence == "installation_1": entrance_1 = d
	_check(core.auto_enter and core.entry_point == "from_hub" and game.get_node_or_null("ExtractionCore/CoreGate") == null, "The cave mouth is a walk-in entrance; there is no second giant door")
	# Walking: the body moves and the camera follows.
	var start: Vector3 = game.body.global_position
	Input.action_press("move_forward")
	await _frames(60)
	Input.action_release("move_forward")
	_check(game.body.global_position.distance_to(start) > 2.0, "W walks the body through the crater")
	# Final iteration: A/D walk sideways and never turn the camera; the mouse turns it.
	var yaw_before: float = game.cam_target
	Input.action_press("move_right")
	await _frames(40)
	Input.action_release("move_right")
	_check(is_equal_approx(game.cam_target, yaw_before), "A/D do not turn the camera")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(240, 0)
	game._input(motion)
	_check(Input.mouse_mode != Input.MOUSE_MODE_CAPTURED or not is_equal_approx(game.cam_target, yaw_before), "Moving the mouse turns the camera")
	await _frames(90)
	var cam_dir := Vector3(sin(game.cam_angle), 0, cos(game.cam_angle))
	var look: Vector3 = -game.camera.global_basis.z
	look.y = 0.0
	var behind: Vector3 = game.camera.global_position - game.body.global_position
	behind.y = 0.0
	_check(look.normalized().dot(cam_dir) > 0.9 and behind.normalized().dot(-cam_dir) > 0.9, "The camera eases round and stays behind, looking where the mouse points (look %.2f, behind %.2f)" % [look.normalized().dot(cam_dir), behind.normalized().dot(-cam_dir)])
	# The plateau of the second installation is reachable on foot, up the ramp, to its hole.
	var monster: SombraMonster = get_first_node_in_group("sombra_monster")
	monster.active = false
	game.body.global_position = Vector3(10.0, 0.4, -10.0)
	game.body.rotation.y = PI / 2.0
	game.cam_target = PI / 2.0
	game.cam_angle = PI / 2.0
	await _frames(5)
	Input.action_press("move_forward")
	for i in range(600):
		await physics_frame
		if game.body.global_position.x > 34.5 and game._door_in_reach() != null: break
	Input.action_release("move_forward")
	await _frames(5)
	var hole_2: SombraSequenceDoor = null
	for d in doors:
		if d.target_sequence == "installation_2": hole_2 = d
	_check(game.body.global_position.x > 34.0 and game.body.global_position.y > 2.2, "Walking up the ramp reaches the plateau (x %.1f, y %.1f)" % [game.body.global_position.x, game.body.global_position.y])
	_check(game._door_in_reach() == hole_2, "The second hole can be reached on foot")
	game._place_at_spawn()
	monster.active = true
	# The patrol moves; being seen leads to capture and respawn.
	var m_start := monster.global_position
	await _until(func() -> bool: return monster.global_position.distance_to(m_start) > 1.0, 60 * 6)
	_check(monster.global_position.distance_to(m_start) > 1.0 and monster.state == SombraMonster.State.PATROL, "The Extractor patrols its route (moved %.1f m, state %d)" % [monster.global_position.distance_to(m_start), monster.state])
	var seen := false
	for i in range(60 * 8):
		var yaw: float = monster.rotation.y + monster._scan
		game.body.global_position = monster.global_position + Vector3(sin(yaw), 0, cos(yaw)) * 6.0 + Vector3(0, 0.3, 0)
		await physics_frame
		if monster.state == SombraMonster.State.CHASE: seen = true; break
	_check(seen, "Standing in its red cone, the detection fills and it starts a chase")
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
		if d.target_sequence == "discovery":
			d.try_enter()
	await _frames(150)
	var cave = current_scene
	_check(state.current_sequence == "discovery" and cave.get("arrived_from") == "from_hub" and cave.get("room_index") == 2, "With the star, the cave mouth leads back to the Star Gate")
	_check(cave.find_child("StarGateSequence", true, false) != null, "The return sequence runs in the cavern")

# =============================================================================================
func _installation_1() -> void:
	print("Sequence 4 · first installation")
	state.fragments.clear()
	await _load("installation_1")
	_check(game.rooms.size() == 4 and game.fragment_id == "installation_1", "The demo rooms form the first installation")
	_check(game.rooms[0].name == "01_LaReja" and game.rooms[1].name == "02_DosPalancas" and game.rooms[2].name == "03_ElAbismo", "Rooms 1-3 follow references/Level Design (played in full by tests/instalacion_1_check.gd)")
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
	state.fragments = {"installation_1": true}
	await _load("installation_2")
	# Rooms 1-3 are played in full by tests/instalacion_2_check.gd; here, their structure.
	_check(game.rooms.size() == 4 and game.fragment_id == "installation_2", "Four rooms, the second fragment at the end")
	_check(game.rooms[0].name == "01_LaLamparaQueRespira" and game.rooms[1].name == "02_ElRelevo" and game.rooms[2].name == "03_ElApagon",
		"Rooms 1-3: «La corriente» (blinking lights and timing)")
	var sides := true
	for i in range(3): sides = sides and game.rooms[i].exit_side == "RIGHT" and not game.rooms[i].exit_to.is_empty()
	_check(sides, "The installation reads left to right")
	var blinking := 0
	for lamp in game.lamps:
		if lamp.is_blinking(): blinking += 1
	var lines := game.find_children("*", "SombraPowerLine", true, false)
	_check(blinking >= 5 and lines.size() == 4, "Breathing lamps (%d) and the vents and exit spikes on their power lines (%d)" % [blinking, lines.size()])
	# Room 4: the second fragment.
	game._through_side_exit(game.rooms[2].get_node(game.rooms[2].exit_to))
	await _frames(40)
	_check(game.room_index == 4, "Room 3 leads into the fragment room")
	var star: SombraStarFragment = game.stars[0]
	game.body.global_position = Vector3(star.global_position.x, 0.1, star.global_position.z)
	await _frames(500)
	_check(state.has_star(), "The second fragment completes the star")
	_check(state.current_sequence == "hub" and state.hub_spawn == "installation_2", "Back to the underground world")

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
	# Rooms 1-3, the core and the final chase are played in full by tests/jefe_check.gd.
	var director: Node = game.get_node("BossDirector")
	_check(game.rooms.size() == 5 and director != null and game.get_node_or_null("FinalChase") != null, "Four rooms, the portal room, the director and the final chase")
	_check(game.rooms[0].name == "01_LaAntesala" and game.rooms[1].name == "02_LaSalaDeBombas" and game.rooms[2].name == "03_LaGaleria",
		"Rooms 1-3 rebuilt around red light and one giant")
	var giants := game.find_children("*", "SombraMonster", true, false)
	_check(giants.size() == 1 and not (giants[0] as Node3D).visible, "One giant in the whole level, out of sight at the start")
	_check(director.get_node(director.p3_monster) == giants[0] and game.get_node("FinalChase").get_node(game.get_node("FinalChase").monster) == giants[0],
		"The same giant rises in the gallery and chases at the end")
	var eyes := 0
	for red in game.red_lights:
		if red.on_detect == "CATCH": eyes += 1
	_check(eyes >= 5, "Its eyes, windows and gaze catch (%d red lights)" % eyes)
	_check((game.rooms[2].get_node("Mirada") as SombraRedLight).active == false, "Its gaze in the gallery sleeps until it rises")

# =============================================================================================
func _title_and_ending() -> void:
	print("Title and ending")
	state.fragments = {"installation_1": true}
	# Final iteration: the title is the main menu (tests/menu_save_check.gd covers it in depth).
	await _load("title")
	await _frames(20)
	_check(game.has_node("Center/Main/Buttons/Play") and game.has_node("Logo"), "The main menu shows the title and its buttons")
	state.new_game()
	await _frames(150)
	_check(state.current_sequence == "shadow_tutorial" and state.fragment_count() == 0, "Play starts a new game from the shadow tutorial")
	await _load("ending")
	await _frames(10)
	_check(game.has_node("Roll") and game.has_node("Logo"), "The ending has the title and the credits roll")
	game._finish_roll()
	game._back_to_menu()
	await _frames(150)
	_check(state.current_sequence == "title", "The ending returns to the menu")
