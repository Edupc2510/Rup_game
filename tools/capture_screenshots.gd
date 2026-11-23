extends SceneTree
## Captures key views of every sequence into artifacts/screenshots/ to review lighting and
## composition (needs a GPU, not --headless):  Godot --path . --script res://tools/capture_screenshots.gd
const OUT := "res://artifacts/screenshots/"
func _initialize() -> void: call_deferred("_run")
func _shot(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT + name + ".png"))
func _go(path: String, frames: int) -> Node:
	change_scene_to_file(path)
	for i in range(frames): await process_frame
	return current_scene
func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	root.size = Vector2i(1280, 720)
	var gs = load("res://scripts/game/game_state.gd").new(); gs.name = "GameState"
	if root.get_node_or_null("GameState") == null: root.add_child(gs)
	var g = await _go("res://scenes/sequences/s1_shadow_tutorial.tscn", 40)
	await _shot("s1_start")
	g.shadow_x = 47.6; g.shadow_y = 1.6
	for i in range(60): await process_frame
	await _shot("s1_lever")
	g.shadow_x = 105.0; g.shadow_y = 0.2; g._start_chase("¡CORRE!")
	for i in range(90): await process_frame
	await _shot("s1_chase")
	g = await _go("res://scenes/sequences/s2_body_tutorial.tscn", 60)
	await _shot("s2_cave")
	g.body.global_position = Vector3(5.5, 0.1, -40); g._enter_room(3)
	g.monsters[0].wake(Vector3(0, 0, -50))
	for i in range(240): await process_frame
	await _shot("s2_store")
	g = await _go("res://scenes/sequences/s3_underground_hub.tscn", 60)
	await _shot("s3_arrival")
	g.body.global_position = Vector3(0, 0.2, -12); g.cam_target = 0.0
	for i in range(90): await process_frame
	await _shot("s3_core")
	g.body.global_position = Vector3(6, 0.2, 18)
	for i in range(90): await process_frame
	await _shot("s3_village")
	g = await _go("res://scenes/sequences/s5_installation_2.tscn", 60)
	await _shot("s5_room1")
	g = await _go("res://scenes/sequences/s6_extraction_core.tscn", 60)
	await _shot("s6_phase1")
	g.body.global_position = Vector3(5.5, 0.1, -63.8); g._enter_room(4)
	for i in range(90): await process_frame
	await _shot("s6_core")
	var t = await _go("res://scenes/sequences/title.tscn", 200)
	await _shot("title")
	quit()
