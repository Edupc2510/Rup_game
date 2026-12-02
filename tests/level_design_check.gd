extends SceneTree
## Iteration 9: plays the level-design proof «Antes de la puerta» with simulated input, the way
## the reference describes it (references/Level Design: drawing 1 + Level Design.docx).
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
	change_scene_to_file(state.SEQUENCES["ld_antes_puerta"])
	await process_frame
	await process_frame
	await physics_frame
	game = current_scene
	state.current_sequence = "ld_antes_puerta"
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

## Holds `dir` ("move_left"/"move_right") until the shadow reaches wall x `stop_x`, jumping when
## it is on the ground and past `jump_x` (or never when jump_x is NAN). Returns the shadow's x.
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

func _antes_de_la_puerta() -> void:
	print("LD · Antes de la puerta")
	var names := ["Puzzle/PiedraA", "Puzzle/ColganteB", "Puzzle/PlacaC", "Puzzle/PiedraD/PiedraD_Alta", "Puzzle/PiedraD/PiedraD_Escalon",
		"Puzzle/Palanca", "Puzzle/HumoE", "Puzzle/HumoF", "LinternaPared1"]
	var missing := names.filter(func(n: String) -> bool: return game.get_node_or_null("Rooms/01_AntesDeLaPuerta/" + n) == null)
	_check(missing.is_empty(), "Every element of the drawing exists by its letter %s" % ("" if missing.is_empty() else str(missing)))
	var b: SombraLiftColumn = _p("Puzzle/ColganteB")
	var lever: SombraLever = _p("Puzzle/Palanca")
	var e: Array = _p("Puzzle/HumoE").get_children()
	var f: Array = _p("Puzzle/HumoF").get_children()
	var e_on := func() -> bool: return e.all(func(v: SombraHazard) -> bool: return v.get_state() != "off")
	var f_on := func() -> bool: return f.all(func(v: SombraHazard) -> bool: return v.get_state() != "off")
	_check(e_on.call() and not f_on.call(), "At the start smoke E burns and smoke F is off")
	_check(not lever.one_shot and lever.projected, "The lever toggles and is pulled through its shadow")
	# Wall 1: light only on the wall, a broken top edge.
	var top := 0.0
	for z in game.shadow_zones: top = maxf(top, z.y_max)
	var heights := {}
	for s in game._receiver_surfaces(game._current_back()).get("BACK", []): heights[snappedf(s.y_max, 0.1)] = true
	_check(heights.size() >= 3 and top <= 10.0 and game.shadow_zones.size() == 1, "Wall 1 has a broken top edge (heights %s); the lit area is one seamless piece" % str(heights.keys()))
	# Stone a fades when it hides the body.
	var see: SombraSeeThrough = _p("Puzzle/PiedraA/SeeThrough")
	game.body.global_position = Vector3(-1.5, 0.1, -5.6)
	await _frames(40)
	var faded := see.is_covering()
	game.body.global_position = Vector3(-6.0, 0.1, -6.0)
	await _frames(40)
	_check(faded and not see.is_covering(), "Stone A turns see-through only while it hides the body")
	# 0) Smoke E stops the body; without plate C the shadow cannot reach the lever.
	game.body.global_position = Vector3(-0.6, 0.1, -6.0)
	await _frames(5)
	var reached_e: bool = await _walk_body_to(Vector3(3.0, 0.1, -4.4), 240)
	var died := not reached_e
	_check(died, "While smoke E burns, the body cannot cross it")
	await _frames(150)
	game.body.global_position = Vector3(0.15, 0.1, -8.4)
	await _frames(10)
	game._toggle_shadow()
	await _frames(20)
	await _shadow_run("move_left", -1.2, -0.25)
	await _shadow_run("move_right", 0.6, -0.95)
	await _shadow_run("move_right", 2.55, 1.2)
	_check(game.shadow_deployed and game._lever_in_reach() != lever and game.shadow_y < 3.0, "Without plate C (B up), the shadow cannot get onto stone D (y %.2f)" % game.shadow_y)
	game._recall_shadow("")
	await _frames(20)
	# 1) The intended solution.
	var b_rest := b.global_position.y
	_check(await _walk_body_to(Vector3(0.15, 0.1, -6.0)), "The body walks onto plate C")
	await _frames(120)
	_check(b.is_active and b.global_position.y < b_rest - 2.9, "Plate C lowers hanging B (%.2f m down)" % (b_rest - b.global_position.y))
	var b_top := b.get_collision_aabb().end.y
	game._toggle_shadow()
	await _frames(20)
	_check(game.shadow_deployed and not game.physical_mode, "Standing on C, the shadow is released onto wall 1 (x %.2f)" % (game.shadow_u - 30.0))
	# Shadow: floor -> stone A -> hanging B -> stone D.
	var x := await _shadow_run("move_left", -1.2, -0.05)
	_check(game.shadow_grounded and absf(game.shadow_y - 1.5) < 0.05, "The shadow climbs onto stone A's silhouette (x %.2f, y %.2f)" % [x, game.shadow_y])
	x = await _shadow_run("move_right", 0.7, -0.95)
	_check(game.shadow_grounded and absf(game.shadow_y - b_top) < 0.05, "From A it jumps onto lowered B (y %.2f, B top %.2f)" % [game.shadow_y, b_top])
	x = await _shadow_run("move_right", 2.55, 1.2)
	_check(game.shadow_grounded and absf(game.shadow_y - 3.2) < 0.05, "From B it reaches the top of stone D (x %.2f, y %.2f)" % [x, game.shadow_y])
	_check(game._lever_in_reach() == lever, "The lever on D is in the shadow's reach")
	await _tap("interact")
	await _frames(10)
	_check(not e_on.call() and f_on.call(), "Lever: smoke E off, smoke F on")
	# 2) The body crosses where E was; F now closes the exit.
	await _tap("shadow_switch")
	await _frames(5)
	_check(game.physical_mode, "Q: back to the body")
	var crossed := await _walk_body_to(Vector3(1.0, 0.1, -4.2))
	crossed = crossed and await _walk_body_to(Vector3(4.7, 0.1, -4.2))
	crossed = crossed and await _walk_body_to(Vector3(4.7, 0.1, -7.8))
	_check(crossed and not game.dying, "The body crosses the corridor where smoke E burned")
	await _frames(60)
	_check(not b.is_active, "Off plate C, hanging B goes back up")
	game._recall_shadow("")
	await _frames(20)
	game._toggle_shadow()
	await _frames(20)
	_check(game.shadow_deployed and absf(game.shadow_u - 30.0 - 4.7) < 0.5, "Right of D, the shadow is released again (x %.2f)" % (game.shadow_u - 30.0))
	x = await _shadow_run("move_left", 3.6, 4.45)
	_check(absf(game.shadow_y - 1.6) < 0.05, "It climbs D's lower step from the right (y %.2f)" % game.shadow_y)
	x = await _shadow_run("move_left", 2.65, 3.45)
	_check(absf(game.shadow_y - 3.2) < 0.05 and game._lever_in_reach() == lever, "Then D's top, next to the lever (x %.2f, y %.2f)" % [x, game.shadow_y])
	await _tap("interact")
	await _frames(10)
	_check(e_on.call() and not f_on.call(), "Lever again: smoke F off, smoke E on")
	await _tap("shadow_switch")
	await _frames(5)
	# 3) Out through the opening behind F.
	var at_door := await _walk_body_to(Vector3(8.85, 0.1, -9.4))
	_check(at_door and not game.dying, "The body reaches the exit opening past smoke F")
	game.autopilot_target = Vector3(8.85, 0.1, -12.5)
	for i in range(240):
		await physics_frame
		if game.chapter_complete: break
	_check(game.chapter_complete, "Through the opening, the level is complete")
	# Smoke E really kills: touching it while lit restarts the room.
	_check(e.all(func(v: SombraHazard) -> bool: return v.affects_body) and f.all(func(v: SombraHazard) -> bool: return v.affects_body), "Both smokes burn the body when on")
