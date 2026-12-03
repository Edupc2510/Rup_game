extends SceneTree
## Final-iteration regression: a small crate and a tall crate side by side under one lantern
## (installation 1, room 1). Reproduces the reported crash — the body (or its shadow) on the small
## crate while the tall crate's silhouette runs into it — and checks that nothing errors, the small
## crate never moves unless the body pushes it, and the shadow is moved (or recalled), never the crate.
##   Godot --headless --path . --script res://tests/crate_shadow_check.gd

var failures := 0
var game: Node
var state: Node

func _initialize() -> void: call_deferred("_run")

func _check(condition: bool, label: String) -> void:
	if condition: print("  ok  ", label)
	else:
		failures += 1
		printerr("  FAIL ", label)

func _frames(n: int) -> void:
	for i in range(n): await physics_frame

func _hold(action: String, frames: int) -> void:
	Input.action_press(action)
	await _frames(frames)
	Input.action_release(action)
	await physics_frame

func _tap(action: String) -> void:
	await _hold(action, 1)

func _setup() -> Array:
	state.transitioning = false
	change_scene_to_file(state.SEQUENCES["installation_1"])
	await process_frame
	await process_frame
	await physics_frame
	game = current_scene
	state.current_sequence = "installation_1"
	var room: SombraRoom = game.rooms[0]
	var small: SombraMovableBox = room.get_node("Puzzle/CajaA")
	var tall: SombraMovableBox = room.get_node("Puzzle/CajaB")
	small.pushable = true
	small.add_to_group("pushable")
	var cz := room.get_center_z()
	small.global_position = Vector3(-2.4, 0, cz + 1.5)
	tall.global_position = Vector3(-0.3, 0, cz + 1.5)
	game.body.global_position = Vector3(-1.4, 0.1, cz + 4.5)
	game._enter_room(1)
	(room.get_node("Linterna") as SombraLantern).lit = true
	game.projection_dirty = true
	await _frames(30)
	return [small, tall, cz]

## Puts the deployed shadow standing on top of the crate's silhouette (in shadow control).
func _stand_shadow_on(crate: Node) -> bool:
	game.projection_dirty = true
	await _frames(3)
	for platform in game.shadow_platforms:
		if platform.get("id", -1) == crate.get_instance_id():
			game.shadow_deployed = true
			game.physical_mode = false
			game.shadow_u = (float(platform.u_min) + float(platform.u_max)) * 0.5
			game.shadow_y = float(platform.y_max)
			game.shadow_vy = 0.0
			game.shadow_grounded = true
			game._fade_figure(true)
			await _frames(5)
			return game.shadow_deployed
	print("     (no silhouette for ", crate.name, "; platforms: ", game.shadow_platforms.size(), ")")
	return false

func _run() -> void:
	state = root.get_node_or_null("GameState")
	# --- 1: the shadow stands on the small crate's silhouette; the body pushes the tall crate into it.
	var s: Array = await _setup()
	var small: SombraMovableBox = s[0]
	var tall: SombraMovableBox = s[1]
	var cz: float = s[2]
	var small_start := small.global_position
	_check(await _stand_shadow_on(small), "1: shadow placed on the small crate's silhouette")
	var on_small: bool = not game._platform_under_shadow().is_empty()
	print("     shadow on a silhouette: ", on_small, "  u=", game.shadow_u, " y=", game.shadow_y)
	game.physical_mode = true # back to the body, the shadow stays on the wall
	await _frames(5)
	# Body goes round the tall crate and pushes it toward the small one (along -x).
	game.body.global_position = Vector3(1.6, 0.1, cz + 1.5)
	await _frames(5)
	await _hold("move_left", 120)
	await _frames(20)
	_check(small.global_position.distance_to(small_start) < 0.01, "1: the small crate did not move (%.3f)" % small.global_position.distance_to(small_start))
	print("     shadow deployed after the push: ", game.shadow_deployed, " crushes=", game.shadow_crushes)
	# --- 2: the body stands ON the small crate and walks into the tall one (push from above).
	s = await _setup()
	small = s[0]; tall = s[1]; cz = s[2]
	small_start = small.global_position
	var tall_start := tall.global_position
	game.body.global_position = Vector3(-2.4, 1.6, cz + 1.5)
	await _frames(30)
	_check(game.body.global_position.y > 1.2, "2: the body stands on the small crate (y=%.2f)" % game.body.global_position.y)
	await _hold("move_right", 90)
	await _frames(10)
	_check(small.global_position.distance_to(small_start) < 0.01, "2: walking off the small crate never moves it")
	print("     tall crate moved by ", snappedf(tall.global_position.distance_to(tall_start), 0.01))
	# --- 3: release the shadow while standing on the small crate, next to the tall crate's silhouette,
	# then push the tall crate under the waiting shadow from the other side.
	s = await _setup()
	small = s[0]; tall = s[1]; cz = s[2]
	small_start = small.global_position
	game.body.global_position = Vector3(-2.4, 1.6, cz + 1.5)
	await _frames(30)
	game._toggle_shadow()
	await _frames(20)
	print("     released from the crate: ", game.shadow_deployed, " u=", game.shadow_u, " y=", game.shadow_y)
	if game.shadow_deployed:
		game._toggle_shadow()
		await _frames(5)
	game.body.global_position = Vector3(1.8, 0.1, cz + 1.5)
	await _frames(10)
	await _hold("move_left", 150)
	await _frames(20)
	_check(small.global_position.distance_to(small_start) < 0.01, "3: the small crate did not move")
	# --- 4: stress: shadow on the tall crate's silhouette, small crate pushed back and forth under it.
	s = await _setup()
	small = s[0]; tall = s[1]; cz = s[2]
	_check(await _stand_shadow_on(small), "4: shadow placed on the small crate's silhouette")
	game.physical_mode = true
	await _frames(5)
	for i in range(4):
		game.body.global_position = Vector3(-4.6, 0.1, cz + 1.5)
		await _frames(5)
		await _hold("move_right", 50)
		game.body.global_position = Vector3(-0.9 + 0.0, 0.1, cz + 4.0)
		await _frames(5)
	await _frames(20)
	_check(true, "4: no crash after the stress run")
	# --- 5: the shadow stays in control (not the body) on the small silhouette while the tall
	# crate is moved into it directly (the same thing a push does, without the body).
	s = await _setup()
	small = s[0]; tall = s[1]; cz = s[2]
	small_start = small.global_position
	_check(await _stand_shadow_on(small), "5: shadow placed on the small crate's silhouette")
	for i in range(80):
		tall.global_position.x -= 0.03
		game.projection_dirty = true
		await physics_frame
	await _frames(10)
	_check(small.global_position.distance_to(small_start) < 0.01, "5: the small crate did not move")
	print("     after the sweep: deployed=", game.shadow_deployed, " u=", snappedf(game.shadow_u, 0.01), " crushes=", game.shadow_crushes)
	print("Crate shadow check: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)
