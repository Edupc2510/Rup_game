extends SceneTree
## Iteration 9: plays room 1 of the discovery cave, «Antes de la puerta», with simulated input, the
## way the reference describes it (references/Level Design: drawing 1 + Level Design.docx).
##   Godot --headless --path . --script res://tests/level_design_check.gd

var failures := 0
var game: Node
var state: Node

func _initialize() -> void:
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

func _run() -> void:
	state = root.get_node("GameState")
	state.transitioning = false
	state.entry_point = ""
	change_scene_to_file(state.SEQUENCES["discovery"])
	await process_frame
	await process_frame
	await physics_frame
	game = current_scene
	state.current_sequence = "discovery"
	await _frames(20)
	await _antes_de_la_puerta()
	print("Level design check: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)

func _p(path: String) -> Node:
	return game.get_node("Rooms/01_AntesDeLaPuerta/" + path)

func _walk_body_to(target: Vector3, max_frames: int = 600) -> bool:
	game.autopilot_target = target
	for i in range(max_frames):
		await physics_frame
		if game.dying: return false
		if game.autopilot_target == null: return true
	game.autopilot_target = null
	return false

## Holds `dir` ("move_left"/"move_right") until the shadow reaches wall x `stop_x`, jumping once
## when it is on the ground and past `jump_x` (never when jump_x is NAN). Returns the shadow's x.
func _shadow_run(dir: String, stop_x: float, jump_x: float = NAN, max_frames: int = 240) -> float:
	var sign := 1.0 if dir == "move_right" else -1.0
	Input.action_press(dir)
	var jumped_at := -100
	for i in range(max_frames):
		var x: float = game.shadow_u - 30.0
		if (x - stop_x) * sign >= 0.0:
			# Past the target: let go of the direction (as a player would) and land.
			Input.action_release(dir)
			if game.shadow_grounded: break
		if not is_nan(jump_x) and jumped_at < 0 and game.shadow_grounded and (x - jump_x) * sign >= 0.0:
			Input.action_press("jump")
			jumped_at = i
		elif jumped_at >= 0 and i - jumped_at == 2:
			Input.action_release("jump")
		await physics_frame
	Input.action_release(dir)
	Input.action_release("jump")
	await _frames(12)
	return game.shadow_u - 30.0

func _state_is(vents: Array, wanted: String) -> bool:
	return vents.all(func(v: SombraHazard) -> bool: return v.get_state() == wanted)

func _antes_de_la_puerta() -> void:
	print("Cueva · sala 1: Antes de la puerta")
	var names := ["Puzzle/PiedraA", "Puzzle/ColganteB", "Puzzle/PlacaC", "Puzzle/PiedraD/PiedraD_Alta", "Puzzle/PiedraD/PiedraD_Escalon",
		"Puzzle/Palanca", "Puzzle/HumoE", "Puzzle/HumoF", "Puzzle/Pinchos", "LinternaPared1", "Salida"]
	var missing := names.filter(func(n: String) -> bool: return game.get_node_or_null("Rooms/01_AntesDeLaPuerta/" + n) == null)
	_check(missing.is_empty(), "Every element of the drawing exists by its letter %s" % ("" if missing.is_empty() else str(missing)))
	_check(game.rooms.size() == 2 and game.room_index == 1, "It is the first room of the cave, before the Star Gate cavern")
	var room: SombraRoom = game.rooms[0]
	var b: SombraLiftColumn = _p("Puzzle/ColganteB")
	var lever: SombraLever = _p("Puzzle/Palanca")
	var spikes: SombraHazard = _p("Puzzle/Pinchos")
	var e: Array = _p("Puzzle/HumoE").get_children()
	var f: Array = _p("Puzzle/HumoF").get_children()
	_check(_state_is(e, "active") and _state_is(f, "off"), "At the start smoke E burns and smoke F is off (both steady)")
	var jet: Node3D = e[0]
	_check(absf(jet.global_basis.x.z) > 0.99 and jet.get("size").x > 7.0, "The smoke is a horizontal jet across the corridor")
	_check(not lever.one_shot and lever.projected, "The lever toggles and is pulled through its shadow")
	_check(room.exit_side == "RIGHT" and not room.exit_to.is_empty(), "The exit is an opening in the right wall")
	# Wall 1: light only on the wall, a broken top edge outside the light.
	var top := 0.0
	for z in game.shadow_zones: top = maxf(top, z.y_max)
	var heights := {}
	for s in game._receiver_surfaces(game._current_back()).get("BACK", []): heights[snappedf(s.y_max, 0.1)] = true
	_check(heights.size() >= 3 and top <= 10.0, "Wall 1 has a broken top edge (heights %s)" % str(heights.keys()))
	# The spikes live only in the shadow world: drawn on the wall, harmless to the body.
	var drawn := false
	for key in game.silhouettes:
		if String(key).begins_with("spikes:"): drawn = true
	_check(spikes.affects_shadow and not spikes.affects_body and spikes.shadow_teeth > 0 and drawn, "Spikes are drawn on wall 1 in the shadow world, between stones A and D")
	# Stone a fades when it hides the body.
	var see: SombraSeeThrough = _p("Puzzle/PiedraA/SeeThrough")
	game.body.global_position = Vector3(-1.9, 0.1, -5.6)
	await _frames(40)
	var faded := see.is_covering()
	game.body.global_position = Vector3(-6.0, 0.1, -6.0)
	await _frames(40)
	_check(faded and not see.is_covering(), "Stone A turns see-through only while it hides the body")
	# Smoke E stops the body.
	game.body.global_position = Vector3(-0.6, 0.1, -8.4)
	await _frames(5)
	var reached_e: bool = await _walk_body_to(Vector3(3.0, 0.1, -4.4), 240)
	_check(not reached_e, "While smoke E burns, the body cannot cross it")
	await _frames(150)
	# Released from plate C, the shadow lands on the spikes and is torn off.
	var on_plate: bool = await _walk_body_to(Vector3(0.15, 0.1, -6.0))
	_check(on_plate, "The body walks onto plate C")
	await _frames(120)
	var b_low := b.global_position.y
	_check(b.is_active, "Plate C lowers hanging B")
	game._toggle_shadow()
	await _frames(30)
	_check(not game.shadow_deployed, "Released over the spikes, the shadow is torn off at once")
	# 1) The intended solution: the shadow waits left of stone A; the body then holds plate C.
	await _walk_body_to(Vector3(-3.3, 0.1, -9.0))
	await _frames(90)
	_check(not b.is_active and b.global_position.y > b_low + 2.9, "Off plate C, hanging B goes back up")
	game._toggle_shadow()
	await _frames(20)
	_check(game.shadow_deployed and absf(game.shadow_u - 30.0 + 3.3) < 0.3, "Left of stone A, the shadow is released on the lit wall (x %.2f)" % (game.shadow_u - 30.0))
	await _tap("shadow_switch")
	await _frames(5)
	_check(game.physical_mode and game.shadow_deployed, "Q: back to the body; the shadow waits on the wall")
	var to_plate: bool = await _walk_body_to(Vector3(0.15, 0.1, -6.0))
	_check(to_plate, "The body goes to plate C")
	await _frames(120)
	var b_top := b.get_collision_aabb().end.y
	_check(b.is_active and absf(b_top - 2.6) < 0.05, "B is down (top %.2f m)" % b_top)
	await _tap("shadow_switch")
	await _frames(5)
	_check(not game.physical_mode, "Q: control goes to the waiting shadow")
	var x := await _shadow_run("move_right", -1.9, -3.25)
	_check(game.shadow_grounded and absf(game.shadow_y - 1.5) < 0.05, "The shadow climbs onto stone A's silhouette (x %.2f, y %.2f)" % [x, game.shadow_y])
	x = await _shadow_run("move_right", 0.7, -1.25)
	_check(game.shadow_grounded and absf(game.shadow_y - b_top) < 0.05, "From A it jumps onto lowered B, over the spikes (y %.2f)" % game.shadow_y)
	x = await _shadow_run("move_right", 2.55, 1.2)
	_check(game.shadow_grounded and absf(game.shadow_y - 3.2) < 0.05, "From B it reaches the top of stone D (x %.2f, y %.2f)" % [x, game.shadow_y])
	_check(game._lever_in_reach() == lever, "The lever on D is in the shadow's reach")
	await _tap("interact")
	await _frames(10)
	_check(_state_is(e, "off") and _state_is(f, "active"), "Lever: smoke E off, smoke F on")
	# 2) The body crosses where E was; F now closes the right end and its opening.
	await _tap("shadow_switch")
	await _frames(5)
	var crossed: bool = await _walk_body_to(Vector3(1.0, 0.1, -4.2))
	if crossed: crossed = await _walk_body_to(Vector3(5.2, 0.1, -4.2))
	_check(crossed and not game.dying, "The body crosses the corridor where smoke E burned")
	# Smoke F covers every way to the opening (checked without walking into it: dying would send
	# the shadow back to the body).
	var f_box: SombraHazard = f[0]
	var covered := true
	for z in [-9.6, -7.6, -6.4, -5.2, -3.2]:
		covered = covered and f_box.contains_point(Vector3(9.5, 0.4, z))
	_check(covered and f_box.is_active(), "Smoke F closes the whole right end, the opening included")
	# The shadow is still on D (the body left it there): Q and pull the lever again.
	_check(game.shadow_deployed, "The shadow kept waiting on stone D")
	await _tap("shadow_switch")
	await _frames(5)
	_check(game._lever_in_reach() == lever, "Back in the shadow, the lever is right there")
	await _tap("interact")
	await _frames(10)
	_check(_state_is(e, "active") and _state_is(f, "off"), "Lever again: smoke F off, smoke E on")
	# D's lower step also leads up from the right (a second way to the lever).
	game._recall_shadow("")
	await _frames(20)
	game.body.global_position = Vector3(4.7, 0.1, -9.0)
	await _frames(10)
	game._toggle_shadow()
	await _frames(20)
	x = await _shadow_run("move_left", 3.6, 4.45)
	x = await _shadow_run("move_left", 2.65, 3.45)
	_check(absf(game.shadow_y - 3.2) < 0.05 and game._lever_in_reach() == lever, "From the right, D's step leads up to the lever too (y %.2f)" % game.shadow_y)
	await _tap("shadow_switch")
	await _frames(5)
	# 3) Out through the right opening, into the Star Gate cavern.
	var at_door: bool = await _walk_body_to(Vector3(9.4, 0.1, -6.4))
	_check(at_door and not game.dying, "The body reaches the opening in the right wall")
	game.autopilot_target = Vector3(12.5, 0.1, -6.4)
	for i in range(240):
		await physics_frame
		if game.room_index == 2: break
	await _frames(30)
	_check(game.room_index == 2 and game.body.global_position.z < -14.0, "Through the opening the body walks into the Star Gate cavern")
