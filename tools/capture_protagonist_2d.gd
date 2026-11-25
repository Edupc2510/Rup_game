extends SceneTree
## Screenshots of the 2D protagonist inside the real game (needs a GPU, not --headless):
##   Godot --path . --script res://tools/capture_protagonist_2d.gd
## Output: artifacts/protagonist_2d/*.png — walking in the four directions, pushing a crate,
## and the shadow figure running and jumping on the lit wall.
const OUT := "res://artifacts/protagonist_2d/"
const KEYS := ["move_forward", "move_back", "move_left", "move_right"]
var game: Node

func _initialize() -> void: call_deferred("_run")

func _shot(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT + name + ".png"))
	print("shot ", name)

func _tap(action: String) -> void:
	Input.action_press(action)
	await process_frame
	await physics_frame
	Input.action_release(action)
	await process_frame
	await physics_frame

func _walk_to(target: Vector2, tolerance := 0.12, max_frames := 1200) -> void:
	for i in range(max_frames):
		var p: Vector3 = game.body.global_position
		var d := Vector2(target.x - p.x, target.y - p.z)
		for key in KEYS: Input.action_release(key)
		if absf(d.x) <= tolerance and absf(d.y) <= tolerance: return
		if d.x > tolerance: Input.action_press("move_right")
		elif d.x < -tolerance: Input.action_press("move_left")
		if d.y > tolerance: Input.action_press("move_back")
		elif d.y < -tolerance: Input.action_press("move_forward")
		await physics_frame
	for key in KEYS: Input.action_release(key)

## Holds a key for `frames` physics frames and shoots midway (the walk cycle is playing).
func _walk_shot(key: String, frames: int, name: String) -> void:
	Input.action_press(key)
	for i in range(frames): await physics_frame
	await _shot(name)
	for i in range(6): await physics_frame
	Input.action_release(key)

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	root.size = Vector2i(1600, 900)
	change_scene_to_file("res://scenes/main.tscn")
	for i in range(3): await process_frame
	game = current_scene
	for i in range(90): await process_frame
	await _tap("jump")
	for i in range(90): await physics_frame
	await _shot("01_idle_spawn")
	# Room one: light the lantern and release the shadow on the back wall.
	await _walk_to(Vector2(-1.0, 8.0))
	await _tap("interact")
	for i in range(40): await physics_frame
	await _walk_to(Vector2(0.6, 8.0)); await _walk_to(Vector2(0.6, 4.6)); await _walk_to(Vector2(-1.0, 4.6))
	for i in range(20): await physics_frame
	await _shot("06_body_in_light")
	await _tap("shadow_switch")
	for i in range(50): await physics_frame
	await _shot("07_shadow_idle")
	Input.action_press("move_right")
	for i in range(18): await physics_frame
	await _shot("08_shadow_run")
	Input.action_press("jump")
	for i in range(8): await physics_frame
	await _shot("09_shadow_jump")
	Input.action_release("jump")
	for i in range(22): await physics_frame
	await _shot("10_shadow_fall")
	Input.action_release("move_right")
	Input.action_press("move_left")
	for i in range(20): await physics_frame
	await _shot("11_shadow_run_left")
	Input.action_release("move_left")
	await _tap("shadow_switch")
	for i in range(40): await physics_frame
	await _shot("12_back_to_body")
	# The four walking directions, inside the lantern's light.
	await _walk_to(Vector2(0.0, 6.0))
	await _walk_shot("move_back", 14, "02_walk_down")
	await _walk_shot("move_right", 14, "03_walk_right")
	await _walk_shot("move_forward", 14, "04_walk_up")
	await _walk_shot("move_left", 14, "05_walk_left")
	for i in range(30): await physics_frame
	await _shot("13_idle_in_light")
	quit()
