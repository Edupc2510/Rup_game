extends SceneTree
## Builds assets/characters/protagonist_2d/protagonist_frames.tres (SpriteFrames) from the PNG
## frames exported by tools/sprite2d/render_protagonist.ps1 and their animations.json.
##   Godot --headless --path . --import
##   Godot --headless --path . --script res://tools/build_protagonist_sprites.gd
const DIR := "res://assets/characters/protagonist_2d/"

func _initialize() -> void:
	var json_text := FileAccess.get_file_as_string(DIR + "animations.json")
	var list = JSON.parse_string(json_text.strip_edges().trim_prefix("﻿"))
	if not (list is Array):
		push_error("animations.json missing or invalid")
		quit(1)
		return
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	var total := 0
	for entry in list:
		var name: String = entry.name
		frames.add_animation(name)
		frames.set_animation_speed(name, float(entry.fps))
		frames.set_animation_loop(name, bool(entry.loop))
		for i in range(int(entry.frames)):
			var path := DIR + "frames/%s/%02d.png" % [name, i]
			var tex := load(path) as Texture2D
			if tex == null:
				push_error("Missing frame (run Godot --import first): " + path)
				quit(1)
				return
			frames.add_frame(name, tex)
			total += 1
	var err := ResourceSaver.save(frames, DIR + "protagonist_frames.tres")
	print("SpriteFrames saved: %d animations, %d frames, error=%d" % [list.size(), total, err])
	quit(0 if err == OK else 1)
