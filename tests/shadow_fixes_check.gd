extends SceneTree
## Iteration 8 regression checks for the shadow systems (run headless):
##   Godot --headless --path . --script res://tests/shadow_fixes_check.gd  [-- --only=jumps]
## jumps: the 2D tutorial shadow never sinks into / falls through drawn ground while jumping.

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
	if only == "" or only == "jumps": await _jumps_2d()
	if only == "" or only == "lights": await _contiguous_lights()
	if only == "" or only == "walls": await _wall_limits()
	if only == "" or only == "crates": await _crate_push()
	if only == "" or only == "facing": await _orientation()
	if only == "" or only == "chase2d": await _chase_2d()
	print("Shadow fixes check: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)

# ---------------------------------------------------------------------------------------------
## Prepares a room with a LEFT and a BACK lantern meeting at the corner, both lights steady: room 3
## of the second installation («El apagón», iteration 9), its lanterns set where the old test room
## had them (LEFT at (-6, -6), BACK at (-6, -3), 8 m squares). Crates a and b are the test crates.
## Returns the room.
func _two_lights_room() -> SombraRoom:
	await _load("installation_2")
	var r2: SombraRoom = game.rooms[2]
	game.body.global_position = r2.get_spawn_position() + Vector3(0, 0.1, 0)
	game._enter_room(3)
	var cz := r2.get_center_z()
	for item in [["Puzzle/LinternaIzquierda", Vector3(-6.0, 0.05, cz - 6.0)], ["Puzzle/LinternaFondo", Vector3(-6.0, 0.05, cz - 3.0)]]:
		var lamp: SombraLantern = r2.get_node(item[0])
		lamp.blink_on_time = 0.0
		lamp.blink_off_time = 0.0
		lamp.light_size = 8.0
		lamp.global_position = item[1]
		lamp.lit = true
	# Out of the way: the crates (the scenarios put them where they need them) and the planks.
	(r2.get_node("Puzzle/CajaA") as Node3D).global_position = Vector3(6.5, 0, cz + 7.5)
	(r2.get_node("Puzzle/CajaB") as Node3D).global_position = Vector3(8.5, 0, cz + 7.5)
	for n in ["Puzzle/TablaEsquina", "Puzzle/TablaColgante", "Puzzle/Palanca"]:
		(r2.get_node(n) as Node3D).global_position.y += 30.0
	game.projection_dirty = true
	await _frames(40)
	return r2

## Holds `action` for up to `frames` frames (jumping every `jump_every` frames if > 0) and returns
## the largest per-frame changes of the shadow, its figure and the camera.
func _walk_measure(action: String, frames: int, jump_every: int = 0) -> Dictionary:
	var m := {"du": 0.0, "dy": 0.0, "figure": 0.0, "cam_pos": 0.0, "cam_turn": 0.0, "walls": [], "recalled": false}
	var last_u: float = game.shadow_u
	var last_y: float = game.shadow_y
	var last_fig: Vector3 = game.shadow_visual.global_position
	var last_cam: Vector3 = game.shadow_camera_goal.origin
	var last_fwd: Vector3 = -game.shadow_camera_goal.basis.z
	Input.action_press(action)
	for i in range(frames):
		if jump_every > 0 and i % jump_every == 0: Input.action_press("jump")
		elif jump_every > 0 and i % jump_every == 2: Input.action_release("jump")
		var ticks_before := Engine.get_physics_frames()
		await process_frame
		var ticks := maxi(1, Engine.get_physics_frames() - ticks_before)
		if not game.shadow_deployed:
			m.recalled = true
			break
		var wall: String = game._wall_at(game.shadow_u)
		if m.walls.is_empty() or m.walls[-1] != wall: m.walls.append(wall)
		var step_u: float = absf(game.shadow_u - last_u) / ticks
		var step_y: float = absf(game.shadow_y - last_y) / ticks
		m.du = maxf(m.du, step_u)
		m.dy = maxf(m.dy, step_y)
		# The figure moves exactly as the shadow does (no extra jump); at the corner itself the
		# fold copy is what keeps it continuous (checked apart).
		if wall == game._wall_at(last_u):
			var step_fig: float = game.shadow_visual.global_position.distance_to(last_fig) / ticks
			m.figure = maxf(m.figure, step_fig - Vector2(step_u, step_y).length())
		elif not game.shadow_twin.visible:
			m.figure = 99.0
		if absf(game.shadow_u - 20.0) < 0.5 or absf(game.shadow_u - 40.0) < 0.5:
			m["fold"] = m.get("fold", true) and game.shadow_twin.visible
		# The camera eases toward a goal pose: a snap is a jump of that goal (per physics tick).
		var goal: Transform3D = game.shadow_camera_goal
		m.cam_pos = maxf(m.cam_pos, goal.origin.distance_to(last_cam) / ticks)
		var fwd: Vector3 = -goal.basis.z
		m.cam_turn = maxf(m.cam_turn, rad_to_deg(fwd.angle_to(last_fwd)) / ticks)
		last_u = game.shadow_u
		last_y = game.shadow_y
		last_fig = game.shadow_visual.global_position
		last_cam = goal.origin
		last_fwd = fwd
	Input.action_release(action)
	Input.action_release("jump")
	return m

func _contiguous_lights() -> void:
	print("Contiguous lights · LEFT -> BACK corner and two squares on one wall")
	var r2 := await _two_lights_room()
	var cz: float = r2.get_center_z()
	game.body.global_position = Vector3(-8.6, 0.1, cz - 7.5)
	await _frames(3)
	game._toggle_shadow()
	await _frames(30)
	print("    zones: ", game.shadow_zones.map(func(z: Dictionary) -> String: return "[%s %.2f-%.2f y %.2f-%.2f]" % [z.wall, z.u_min, z.u_max, z.y_min, z.y_max]))
	_check(game.shadow_deployed and game._wall_at(game.shadow_u) == "LEFT", "The shadow starts on the LEFT wall (u=%.2f)" % game.shadow_u)
	for jump in [0, 37]:
		var there := await _walk_measure("move_right", 200, jump)
		print("    -> right (jump %d): u=%.2f walls=%s du=%.3f dy=%.3f figure=%.3f cam=%.3fm turn=%.2f°" % [jump, game.shadow_u, there.walls, there.du, there.dy, there.figure, there.cam_pos, there.cam_turn])
		_check(not there.recalled and "BACK" in there.walls, "Crosses LEFT -> BACK with both lights on (jump %d)" % jump)
		_check(there.du < 0.1 and there.figure < 0.02 and there.get("fold", false), "No jump of the shadow across the corner: it folds around it (du %.3f, figure %.3f, fold %s)" % [there.du, there.figure, there.get("fold", false)])
		_check(there.cam_pos < 0.6 and there.cam_turn < 4.0, "The camera follows without snapping (%.3f m, %.2f° per frame)" % [there.cam_pos, there.cam_turn])
		var back := await _walk_measure("move_left", 200, jump)
		print("    <- left (jump %d): u=%.2f walls=%s du=%.3f dy=%.3f figure=%.3f cam=%.3fm turn=%.2f°" % [jump, game.shadow_u, back.walls, back.du, back.dy, back.figure, back.cam_pos, back.cam_turn])
		_check(not back.recalled and "LEFT" in back.walls, "Crosses BACK -> LEFT (jump %d)" % jump)
		_check(back.du < 0.1 and back.figure < 0.02 and back.get("fold", false), "No jump of the shadow back across the corner: it folds around it (du %.3f, figure %.3f, fold %s)" % [back.du, back.figure, back.get("fold", false)])
		_check(back.cam_pos < 0.6 and back.cam_turn < 4.0, "The camera follows back without snapping (%.3f m, %.2f° per frame)" % [back.cam_pos, back.cam_turn])
	# The camera goal as a function of the camera position along the walls, sampled every cm
	# across the corner: no step anywhere (before, it flipped 90 degrees at u = 20).
	game.shadow_u = 20.0
	game.shadow_y = 0.0
	var worst_turn := 0.0
	var worst_move := 0.0
	var prev_in: Vector3 = game._shadow_camera_inward(17.0)
	var prev_at: Vector3 = game._u_to_world(17.0) + prev_in * 8.0
	for k in range(1, 601):
		var u := 17.0 + k * 0.01
		var inward: Vector3 = game._shadow_camera_inward(u)
		var at: Vector3 = game._u_to_world(u) + inward * 8.0
		worst_turn = maxf(worst_turn, rad_to_deg(inward.angle_to(prev_in)))
		worst_move = maxf(worst_move, at.distance_to(prev_at))
		prev_in = inward
		prev_at = at
	print("    camera goal across the corner: worst step %.3f m, %.2f° per cm" % [worst_move, worst_turn])
	_check(worst_turn < 0.6 and worst_move < 0.2, "The shadow camera turns around the corner continuously (%.3f m, %.2f° per cm)" % [worst_move, worst_turn])
	# Two squares on the same wall, of different sizes, touching.
	game._recall_shadow("")
	var left: SombraLantern = r2.get_node("Puzzle/LinternaIzquierda")
	var back_lamp: SombraLantern = r2.get_node("Puzzle/LinternaFondo")
	left.facing = "BACK"
	left.light_size = 5.0
	var back_center: float = game._lamp_zone(back_lamp).u_max
	left.global_position.x = back_center + 2.5 - 30.0
	left.global_position.z = back_lamp.global_position.z
	game.projection_dirty = true
	await _frames(30)
	print("    zones: ", game.shadow_zones.map(func(z: Dictionary) -> String: return "[%s %.2f-%.2f y %.2f-%.2f]" % [z.wall, z.u_min, z.u_max, z.y_min, z.y_max]))
	game.body.global_position = Vector3(back_lamp.global_position.x, 0.1, back_lamp.global_position.z - 2.0)
	await _frames(3)
	game._toggle_shadow()
	await _frames(20)
	_check(game.shadow_deployed, "Released on the big BACK square")
	for jump in [0, 37]:
		var there := await _walk_measure("move_right", 150, jump)
		print("    -> right (jump %d): u=%.2f du=%.3f dy=%.3f figure=%.3f cam=%.3fm turn=%.2f°" % [jump, game.shadow_u, there.du, there.dy, there.figure, there.cam_pos, there.cam_turn])
		_check(not there.recalled and there.du < 0.1 and there.dy < 0.3 and there.figure < 0.02, "Big -> small square: continuous (du %.3f dy %.3f)" % [there.du, there.dy])
		_check(there.cam_pos < 0.6 and there.cam_turn < 4.0, "Big -> small square: the camera does not snap (%.3f m, %.2f° per frame)" % [there.cam_pos, there.cam_turn])
		var back := await _walk_measure("move_left", 150, jump)
		print("    <- left (jump %d): u=%.2f du=%.3f dy=%.3f figure=%.3f cam=%.3fm turn=%.2f°" % [jump, game.shadow_u, back.du, back.dy, back.figure, back.cam_pos, back.cam_turn])
		_check(not back.recalled and back.du < 0.1 and back.dy < 0.3 and back.figure < 0.02, "Small -> big square: continuous (du %.3f dy %.3f)" % [back.du, back.dy])
		_check(back.cam_pos < 0.6 and back.cam_turn < 4.0, "Small -> big square: the camera does not snap (%.3f m, %.2f° per frame)" % [back.cam_pos, back.cam_turn])

# ---------------------------------------------------------------------------------------------
## Runs the shadow over every stretch of drawn ground, both ways, jumping as soon as it lands
## (and with random jump timing). A fall is wrong when the shadow ends below the drawn ground
## (inside it) at an x where the ground exists.
func _jumps_2d() -> void:
	print("2D tutorial · repeated jumps over the whole level")
	await _load("shadow_tutorial")
	await _frames(5)
	game.wake_left = 0.0
	game.hazards.clear()
	for marker in game.markers: marker.fired = true
	game.chase_active = false
	game.chaser = null
	var sunk := 0
	var fell := 0
	var samples := 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	for g in game.grounds:
		var lo := INF
		var hi := -INF
		for p in g._points_m:
			lo = minf(lo, p.x)
			hi = maxf(hi, p.x)
		for dir in [1, -1]:
			for pattern in [0, 1]:
				var start_x: float = lo + 0.6 if dir == 1 else hi - 0.6
				var gy: float = game._ground_at(start_x)
				if gy == -INF: continue
				game.dead = false
				game._spawn(Vector2(start_x, gy))
				game.wake_left = 0.0
				await _frames(3)
				var action := "move_right" if dir == 1 else "move_left"
				Input.action_press(action)
				var t := 0
				var limit := int((hi - lo) / 4.0 * 60.0) + 120
				var jump_held := 0
				while t < limit:
					t += 1
					if game.dead:
						break
					var wants: bool = game.grounded and (pattern == 0 or rng.randf() < 0.15)
					if jump_held > 0:
						jump_held -= 1
						if jump_held == 0: Input.action_release("jump")
					elif wants:
						Input.action_press("jump")
						jump_held = 2
					await physics_frame
					samples += 1
					var ground: float = game._ground_at(game.shadow_x)
					if ground > -INF and game.shadow_y < ground - 0.12 and not game.dead:
						sunk += 1
						if sunk <= 6: print("    sunk at x=%.2f y=%.2f ground=%.2f vy=%.2f grounded=%s" % [game.shadow_x, game.shadow_y, ground, game.vy, game.grounded])
					if (dir == 1 and game.shadow_x > hi - 0.8) or (dir == -1 and game.shadow_x < lo + 0.8): break
				Input.action_release(action)
				Input.action_release("jump")
				if game.dead:
					var ground_here: float = game._ground_at(game.shadow_x)
					if ground_here > -INF:
						fell += 1
						print("    died over ground at x=%.2f y=%.2f ground=%.2f: %s" % [game.shadow_x, game.shadow_y, ground_here, game.message.text])
					await _frames(80)
	print("    %d frames simulated" % samples)
	_check(sunk == 0, "Jumping never leaves the shadow inside the drawn ground (%d frames sunk)" % sunk)
	_check(game.recoveries == 0, "The safety net never had to act (%d recoveries)" % game.recoveries)
	_check(fell == 0, "Jumping never drops the shadow through the ground (%d falls)" % fell)
	# In the 2D tutorial W is also jump: the side the figure faces is kept through it.
	for side in [["move_left", "left"], ["move_right", "right"]]:
		game.dead = false
		game._spawn(Vector2(5.0, game._ground_at(5.0)))
		await _frames(20)
		Input.action_press(side[0])
		await _frames(8)
		Input.action_release(side[0])
		await _frames(5)
		var ev := InputEventKey.new()
		ev.physical_keycode = KEY_W
		ev.pressed = true
		Input.parse_input_event(ev)
		await _frames(2)
		ev = ev.duplicate()
		ev.pressed = false
		Input.parse_input_event(ev)
		await _frames(6)
		var air := String(game.model.get_sprite().animation)
		await _frames(60)
		var landed := String(game.model.get_sprite().animation)
		_check(air.ends_with(side[1]) and landed.ends_with(side[1]), "2D: after %s, W (jump) keeps facing %s (air %s, landed %s)" % [side[0], side[1], air, landed])

func _zones_text() -> String:
	return str(game.shadow_zones.map(func(z: Dictionary) -> String: return "[%s %.2f-%.2f y %.2f-%.2f]" % [z.wall, z.u_min, z.u_max, z.y_min, z.y_max]))

func _lit_at(u: float, y: float) -> bool:
	return not game._zone_at(u, y).is_empty()

# ---------------------------------------------------------------------------------------------
## Light only lands on real wall: not over a doorway, not above the wall's top, not past a wall end.
func _wall_limits() -> void:
	print("Wall limits · doorway, wall top, wall ends and corners")
	# The demo chapter (scenes/main.tscn) keeps the room with a lit doorway (level_03).
	state.transitioning = false
	change_scene_to_file("res://scenes/main.tscn")
	await process_frame
	await process_frame
	await physics_frame
	game = current_scene
	if not game.game_started: game._start_game()
	await _frames(5)
	game._enter_room(3)
	var r3: SombraRoom = game.rooms[2]
	var lamp: SombraLantern = r3.get_node("Puzzle/BackWallLantern")
	game.body.global_position = r3.get_spawn_position() + Vector3(0, 0.1, 0)
	lamp.lit = true
	game.projection_dirty = true
	await _frames(10)
	var square: Dictionary = game._lamp_zone(lamp)
	print("    back lantern square u %.2f-%.2f; zones %s" % [square.u_min, square.u_max, _zones_text()])
	# The BACK wall of this room has a doorway between u 33.6 and 37.6 (lintel above y = 7).
	_check(square.u_max > 33.7, "Test setup: the lantern's square reaches over the doorway")
	_check(not _lit_at(34.0, 1.0) and _lit_at(33.0, 1.0), "No light over the doorway, light on the wall beside it")
	# Walk the shadow toward the doorway: it stops where the wall ends.
	r3.release_on_back = true # this room normally forces the LEFT -> BACK route
	game.body.global_position = Vector3(lamp.global_position.x - 1.0, 0.1, lamp.global_position.z - 1.5)
	await _frames(3)
	game.projection_dirty = true
	await _frames(2)
	game._toggle_shadow()
	await _frames(10)
	_check(game.shadow_deployed, "Shadow released next to the doorway (u=%.2f)" % game.shadow_u)
	await _walk_measure("move_right", 120, 0)
	var edge: float = game.shadow_u + game.SHADOW_WIDTH * 0.5
	print("    walked right to u=%.2f (right edge %.2f)" % [game.shadow_u, edge])
	_check(game.shadow_deployed and edge <= 33.62, "The shadow stops where the wall ends at the doorway (edge %.2f)" % edge)
	await _walk_measure("move_right", 60, 12)
	edge = game.shadow_u + game.SHADOW_WIDTH * 0.5
	_check(game.shadow_deployed and edge <= 33.62, "Jumping does not carry it over the doorway either (edge %.2f)" % edge)
	game._recall_shadow("")
	# A square taller than the wall: the light ends at the wall's top (10 m).
	lamp.light_size = 13.0
	game.projection_dirty = true
	await _frames(5)
	var top := 0.0
	for z in game.shadow_zones: top = maxf(top, z.y_max)
	_check(game._lamp_zone(lamp).y_max > 10.5 and top <= 10.01, "A 13 m square is cut at the 10 m top of the wall (top %.2f)" % top)
	lamp.light_size = 6.0
	# Wall ends: a LEFT square pushed past the front end and past the corner keeps to 0..20.
	var side: SombraLantern = r3.get_node("Puzzle/LeftWallLantern")
	side.lit = true
	side.light_size = 8.0
	var back_z: float = r3.get_back_z()
	for z_u in [[back_z + 18.5, "front end"], [back_z + 1.5, "corner"]]:
		side.global_position.z = z_u[0]
		game.projection_dirty = true
		await _frames(5)
		var lo := INF
		var hi := -INF
		for z in game.shadow_zones:
			if z.wall == "LEFT":
				lo = minf(lo, z.u_min)
				hi = maxf(hi, z.u_max)
		print("    LEFT square at the %s: u %.2f-%.2f" % [z_u[1], lo, hi])
		_check(lo >= 0.0 and hi <= 20.0, "LEFT light stays on its wall at the %s (u %.2f-%.2f)" % [z_u[1], lo, hi])
	# The silhouette shader decides the wall of a fragment by the nearest plane: a point on the
	# BACK wall 0.3 m from the corner belongs to BACK (u 20.3), not to LEFT.
	_check(_shader_wall_u(Vector3(-9.7, 1.0, back_z + 0.13), back_z) > 20.0 and _shader_wall_u(Vector3(-9.87, 1.0, back_z + 0.3), back_z) < 20.0, "Corner: each wall's fragments are read as that wall (no light leaking around it)")

## GDScript copy of shaders/shadow_silhouette.gdshader wall_u() (wall_mode 1).
func _shader_wall_u(p: Vector3, back_z: float) -> float:
	var d_left := p.x + 10.0
	var d_right := 10.0 - p.x
	var d_back := p.z - back_z
	if d_left < d_back and d_left <= d_right: return back_z + 20.0 - p.z
	if d_right < d_back: return 40.0 + p.z - back_z
	return 30.0 + p.x

# ---------------------------------------------------------------------------------------------
## A crate pushed by the body into the shadow: the shadow is pushed along while there is room,
## never stood on top of the crate, and returns to the body when it is crushed.
func _crate_push() -> void:
	print("Crate silhouette vs shadow · push, crush against the light's end, crush between two")
	for scenario in ["edge", "between", "appear", "ride"]:
		var r2 := await _two_lights_room()
		var back_lamp: SombraLantern = r2.get_node("Puzzle/LinternaFondo")
		var back_z: float = r2.get_back_z()
		var crate: SombraMovableBox = r2.get_node("Puzzle/CajaA")
		crate.global_position = Vector3(-8.2, crate.global_position.y, back_z + 1.6)
		if scenario == "between":
			var other: SombraMovableBox = r2.get_node("Puzzle/CajaB")
			other.global_position = Vector3(-3.0, other.global_position.y, back_z + 1.6)
		game.projection_dirty = true
		await _frames(5)
		game.body.global_position = Vector3(-5.5, 0.1, back_lamp.global_position.z - 2.0)
		await _frames(3)
		game.projection_dirty = true
		await _frames(2)
		game._toggle_shadow()
		await _frames(20)
		print("    [%s] shadow u=%.2f y=%.2f; zones %s; platforms %s" % [scenario, game.shadow_u, game.shadow_y, _zones_text(), game.shadow_platforms.map(func(p: Dictionary) -> String: return "%.2f-%.2f top %.2f" % [p.u_min, p.u_max, p.y_max])])
		_check(game.shadow_deployed and game._wall_at(game.shadow_u) == "BACK", "[%s] shadow released on the BACK light" % scenario)
		game._toggle_shadow() # back to the body: the shadow waits on the wall
		await _frames(2)
		var crushes_before: int = game.shadow_crushes
		var max_step := 0.0
		var max_rise := 0.0
		var embedded := 0
		var last_u: float = game.shadow_u
		var y0: float = game.shadow_y
		var frames := 0
		if scenario == "ride":
			# Standing on the crate's silhouette, the shadow travels with it (a moving platform).
			game._toggle_shadow()
			game.shadow_u = (crate.global_position.x + 30.0)
			game.shadow_y = 1.8
			await _frames(30)
			_check(game.shadow_grounded and absf(game.shadow_y - 1.4) < 0.05, "[ride] the shadow stands on the crate's silhouette")
			game._toggle_shadow()
			var start_u: float = game.shadow_u
			for i in range(90):
				crate.global_position.x += 1.4 / 60.0
				game.projection_dirty = true
				await physics_frame
			await _frames(3)
			print("    [ride] carried %.2f m (crate moved 2.10 m), y=%.2f" % [game.shadow_u - start_u, game.shadow_y])
			_check(game.shadow_deployed and absf(game.shadow_u - start_u - 2.1) < 0.1 and absf(game.shadow_y - 1.4) < 0.05, "[ride] pushing the crate carries the shadow standing on it")
			game._recall_shadow("")
			continue
		if scenario == "appear":
			# The crate's silhouette suddenly covers the shadow (moved there in one step).
			crate.global_position.x = (game.shadow_u - 30.0) - 0.3
			game.projection_dirty = true
			await _frames(3)
			for p in game.shadow_platforms:
				if game._overlaps_shadow_deeply(p, game.shadow_u, game.shadow_y): embedded += 1
			print("    [appear] shadow now u=%.2f y=%.2f deployed=%s" % [game.shadow_u, game.shadow_y, game.shadow_deployed])
			_check(game.shadow_deployed and embedded == 0 and absf(game.shadow_y - y0) < 0.01, "[appear] a silhouette appearing over the shadow moves it aside, never on top")
			_check(absf(game.shadow_u - last_u) < 2.5, "[appear] it moves only out of the way (%.2f m)" % absf(game.shadow_u - last_u))
			game._recall_shadow("")
			continue
		while game.shadow_deployed and frames < 400:
			frames += 1
			# What _try_push does when the body pushes: small steps, then a projection rebuild.
			crate.global_position.x += 1.4 / 60.0
			game.projection_dirty = true
			await physics_frame
			await process_frame
			if not game.shadow_deployed: break
			max_step = maxf(max_step, absf(game.shadow_u - last_u))
			max_rise = maxf(max_rise, game.shadow_y - y0)
			for p in game.shadow_platforms:
				if game._overlaps_shadow_deeply(p, game.shadow_u, game.shadow_y): embedded += 1
			last_u = game.shadow_u
		print("    [%s] pushed %d frames; last u=%.2f; max step %.3f; rise %.3f; recalled=%s" % [scenario, frames, last_u, max_step, max_rise, not game.shadow_deployed])
		_check(max_rise < 0.01, "[%s] the shadow is never put on top of the crate (rise %.3f)" % [scenario, max_rise])
		_check(embedded == 0, "[%s] the shadow never overlaps the crate's silhouette (%d frames)" % [scenario, embedded])
		_check(max_step < 0.06, "[%s] it is pushed smoothly, no teleport (max step %.3f m)" % [scenario, max_step])
		var limit: float = 27.6 if scenario == "edge" else 24.6
		_check(last_u > limit - 0.1, "[%s] it was pushed along until there was no room (u %.2f)" % [scenario, last_u])
		_check(not game.shadow_deployed and game.shadow_crushes == crushes_before + 1, "[%s] crushed: it returns to the body" % scenario)

# ---------------------------------------------------------------------------------------------
func _anim() -> String:
	return String(game.shadow_model.get_art().animation)

## The texture the silhouette shader draws is the figure's own current frame (not the fold copy's).
func _drawn_ok() -> bool:
	var spr: AnimatedSprite3D = game.shadow_model.get_art()
	return game.figure_material.get_shader_parameter("sprite_texture") == spr.sprite_frames.get_frame_texture(spr.animation, spr.frame)

## Facing of the shadow: inherited from the body when released, A/D set the side, W/S/jump never
## reset it, it survives corners and only a new release changes front/back.
func _orientation() -> void:
	print("Orientation · front/back from the body, A/D persist, W/S/jump keep it")
	var r2 := await _two_lights_room()
	var back_lamp: SombraLantern = r2.get_node("Puzzle/LinternaFondo")
	var spot := Vector3(-5.5, 0.1, back_lamp.global_position.z - 2.0)
	# body yaw -> expected view on the BACK wall (BACK is at -z: facing it = yaw PI)
	var cases := [[PI, "down", "facing the wall -> seen from the front"], [0.0, "up", "back to the wall -> seen from the back"], [PI / 2.0, "right", "facing +x -> right"], [-PI / 2.0, "left", "facing -x -> left"]]
	for c in cases:
		if game.shadow_deployed: game._recall_shadow("")
		await _frames(25)
		game.body.global_position = spot
		game.body.rotation.y = c[0]
		await _frames(2)
		var preview_view: String = game.preview_visual.get_child(0).get_view()
		game._toggle_shadow()
		await _frames(3)
		await _frames(20)
		_check(game.shadow_view == c[1] and _anim().ends_with(c[1]) and preview_view == c[1] and _drawn_ok(), "Release, body %s (anim %s, preview %s, drawn frame matches)" % [c[2], _anim(), preview_view])
		for key in ["move_forward", "move_back"]:
			Input.action_press(key)
			await _frames(20)
			Input.action_release(key)
			await _frames(3)
			_check(game.shadow_view == c[1] and _anim().ends_with(c[1]), "  %s keeps it (%s)" % ["W" if key == "move_forward" else "S", _anim()])
		await _tap("jump")
		await _frames(6)
		var air := _anim()
		await _frames(50)
		_check(game.shadow_view == c[1] and _anim().ends_with(c[1]), "  a jump keeps it (in the air %s, landed %s)" % [air, _anim()])
	# A/D set the side; it stays after stopping and after W/S/jump.
	for side in [["move_right", "right"], ["move_left", "left"]]:
		Input.action_press(side[0])
		await _frames(10)
		Input.action_release(side[0])
		await _frames(5)
		_check(game.shadow_view == side[1] and _anim() == "idle_" + side[1], "%s turns it %s and it stays when stopping (%s)" % [side[0], side[1], _anim()])
		Input.action_press("move_forward")
		await _frames(15)
		Input.action_release("move_forward")
		await _tap("jump")
		await _frames(50)
		_check(game.shadow_view == side[1] and _anim().ends_with(side[1]), "  W and a jump do not reset %s (%s)" % [side[1], _anim()])
	# Around the corner the side is kept.
	game._recall_shadow("")
	await _frames(25)
	game.body.global_position = Vector3(-8.6, 0.1, r2.get_center_z() - 7.5)
	game.body.rotation.y = 0.0
	await _frames(2)
	game._toggle_shadow()
	await _frames(3)
	_check(game.shadow_deployed and game._wall_at(game.shadow_u) == "LEFT", "Released on LEFT for the corner test")
	Input.action_press("move_right")
	for i in range(120):
		await physics_frame
		if game.shadow_u > 21.0: break
	Input.action_release("move_right")
	await _frames(5)
	_check(game._wall_at(game.shadow_u) == "BACK" and game.shadow_view == "right" and _anim() == "idle_right", "After the corner it still faces right (%s)" % _anim())
	# Facing the LEFT wall gives the front view there too.
	game._recall_shadow("")
	await _frames(25)
	game.body.rotation.y = -PI / 2.0
	await _frames(2)
	game._toggle_shadow()
	await _frames(3)
	_check(game._wall_at(game.shadow_u) == "LEFT" and game.shadow_view == "down", "Facing the LEFT wall -> front view (%s)" % game.shadow_view)
	game._recall_shadow("")
	await _frames(3)
	_check(game.shadow_view == "", "Back in the body the orientation is cleared for the next release")

# ---------------------------------------------------------------------------------------------
## 2D tutorial: checkpoints stand on the ground; after the fall into the hole the stain does not
## vanish, it eats the whole view before the next sequence loads.
func _chase_2d() -> void:
	print("2D tutorial · checkpoints and the stain after the hole")
	await _load("shadow_tutorial")
	await _frames(5)
	for m in game.markers:
		if m.kind != SombraRunnerMarker2D.Kind.CHECKPOINT: continue
		var p: Vector2 = m.wall_position()
		var g: float = game._ground_at(p.x)
		_check(g > -INF and p.y >= g - 0.05 and p.y - g < 0.3, "%s stands on the ground, never under it (y %.2f, ground %.2f)" % [m.name, p.y, g])
	# Run into the hole with the stain behind.
	var hole: SombraRunnerMarker2D = null
	for m in game.markers:
		if m.kind == SombraRunnerMarker2D.Kind.EXIT: hole = m
		elif m.wall_position().x < 190.0: m.fired = true
	game.wake_left = 0.0
	var start := Vector2(hole.wall_position().x - hole.width * 0.5 - 4.0, 0.0)
	game.respawn = start
	game._spawn(Vector2(start.x, game._ground_at(start.x)))
	game._start_chase("")
	await _frames(5)
	Input.action_press("move_right")
	for i in range(400):
		if game.finished: break
		await physics_frame
	Input.action_release("move_right")
	_check(game.finished, "The shadow falls into the hole")
	await _frames(10)
	_check(game.chaser.visible and game.chaser.devouring, "The stain stays and keeps eating after the fall")
	var view_right: float = game.camera.position.x / SombraWall2D.PPM + game.get_viewport_rect().size.x * 0.5 / game.camera_zoom / SombraWall2D.PPM
	# Final iteration: the fall lasts (lines, darkness closing in) before the view is devoured.
	var until := Time.get_ticks_msec() + 20000
	while Time.get_ticks_msec() < until:
		if game.devoured: break
		await process_frame
	_check(game.devoured and game.chaser.front_x() > view_right, "It eats the whole view (front %.1f m, view ends at %.1f m)" % [game.chaser.front_x(), view_right])
	_check(state.current_sequence == "shadow_tutorial" or state.transitioning, "Only then the next sequence starts")
