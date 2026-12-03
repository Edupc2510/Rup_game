extends SceneTree
## Final iteration 2: the new protagonist (RUP) from the team's sprites in references/Assets/Sprites
## (three 12-frame walk cycles: away from the camera, to the right, to the left). Each frame is
## scaled and placed on a 512×512 canvas so its height and feet line match the old frames (the
## 3D body, the wall shadow and the 2D tutorial keep their sizes), then the SpriteFrames
## assets/characters/rup/rup_frames.tres is written with every animation the game asks for.
## States without their own drawing reuse frames of the cycles (see MISSING in the final report):
##   idle_*  = the contact pose of each direction (+ breathing in SombraCharacterVisual)
##   walk_down (toward the camera) = the 3/4 right cycle
##   jump_* / fall_* = stride poses of the side cycles, push_* = the side cycle, slower.
##   Godot --headless --path . --script res://tools/iteration_final/build_rup_frames.gd

const SRC := "res://references/Assets/Sprites/"
const OUT := "res://assets/characters/rup/frames/"
const CYCLES := {"up": "caminada hacia adelante", "right": "caminada hacia derecha", "left": "caminada hacia izquierda"}
const TARGET_HEIGHT := 440.0
const FEET_Y := 498.0

func _initialize() -> void:
	var frames := {}
	for dir in CYCLES:
		frames[dir] = _normalize(dir, CYCLES[dir])
	var sf := SpriteFrames.new()
	sf.remove_animation("default")
	_anim(sf, "walk_up", frames["up"], 13.0, true)
	_anim(sf, "walk_right", frames["right"], 13.0, true)
	_anim(sf, "walk_left", frames["left"], 13.0, true)
	_anim(sf, "walk_down", frames["right"], 13.0, true)
	_anim(sf, "idle_up", [frames["up"][0]], 1.0, true)
	_anim(sf, "idle_right", [frames["right"][0]], 1.0, true)
	_anim(sf, "idle_left", [frames["left"][0]], 1.0, true)
	_anim(sf, "idle_down", [frames["right"][0]], 1.0, true)
	_anim(sf, "jump_right", [frames["right"][3], frames["right"][4]], 6.0, false)
	_anim(sf, "jump_left", [frames["left"][3], frames["left"][4]], 6.0, false)
	_anim(sf, "fall_right", [frames["right"][9], frames["right"][10]], 6.0, true)
	_anim(sf, "fall_left", [frames["left"][9], frames["left"][10]], 6.0, true)
	_anim(sf, "push_right", frames["right"], 8.0, true)
	_anim(sf, "push_left", frames["left"], 8.0, true)
	_anim(sf, "push_up", frames["up"], 8.0, true)
	_anim(sf, "push_down", frames["right"], 8.0, true)
	ResourceSaver.save(sf, "res://assets/characters/rup/rup_frames.tres")
	print("rup frames built")
	quit()

func _normalize(dir: String, folder: String) -> Array:
	var names := []
	for f in DirAccess.get_files_at(ProjectSettings.globalize_path(SRC + folder)):
		if f.ends_with(".png"): names.append(f)
	names.sort()
	var union := Rect2i()
	var images := []
	for f in names:
		var img := Image.load_from_file(ProjectSettings.globalize_path(SRC + folder + "/" + f))
		img.convert(Image.FORMAT_RGBA8)
		images.append(img)
		union = img.get_used_rect() if union.size == Vector2i.ZERO else union.merge(img.get_used_rect())
	var s := TARGET_HEIGHT / float(union.size.y)
	var cx := (union.position.x + union.size.x * 0.5) * s
	var bottom := float(union.end.y) * s
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT + dir))
	var result := []
	for k in range(images.size()):
		var img: Image = images[k]
		img.resize(int(img.get_width() * s), int(img.get_height() * s), Image.INTERPOLATE_LANCZOS)
		var canvas := Image.create(512, 512, false, Image.FORMAT_RGBA8)
		var ox := int(256.0 - cx)
		var oy := int(FEET_Y - bottom)
		var src := Rect2i(maxi(0, -ox), maxi(0, -oy), img.get_width(), img.get_height())
		canvas.blit_rect(img, src, Vector2i(maxi(0, ox), maxi(0, oy)))
		var path := OUT + "%s/%02d.png" % [dir, k]
		canvas.save_png(ProjectSettings.globalize_path(path))
		result.append(path)
	return result

func _anim(sf: SpriteFrames, name: String, paths: Array, fps: float, loop: bool) -> void:
	sf.add_animation(name)
	sf.set_animation_speed(name, fps)
	sf.set_animation_loop(name, loop)
	for p in paths:
		sf.add_frame(name, _tex(p))

## The imported texture of a frame file (so the .tres references the PNGs, not embedded images).
func _tex(path: String) -> Texture2D:
	return load(path) if ResourceLoader.exists(path) else ImageTexture.create_from_image(Image.load_from_file(ProjectSettings.globalize_path(path)))
