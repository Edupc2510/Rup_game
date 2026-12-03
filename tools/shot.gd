extends SceneTree
## One screenshot of one sequence (needs a GPU, not --headless). Used to review art direction.
##   Godot --path . --script res://tools/shot.gd -- --scene=hub --out=name [--room=3] [--pos=x,y,z]
##        [--frames=90] [--yaw=deg] [--frags=2] [--call=method] [--size=1280x720]
## The image is saved to artifacts/screenshots/<out>.png.
const OUT := "res://artifacts/screenshots/"

func _initialize() -> void: call_deferred("_run")

func _arg(name: String, fallback: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name): return a.get_slice("=", 1)
	return fallback

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var size := _arg("size", "1280x720").split("x")
	root.size = Vector2i(int(size[0]), int(size[1]))
	var gs := root.get_node_or_null("GameState")
	if _arg("locale", "") != "": TranslationServer.set_locale(_arg("locale", ""))
	var id := _arg("scene", "hub")
	var frags := int(_arg("frags", "0"))
	if gs:
		gs.fragments.clear()
		for i in range(frags): gs.fragments[gs.FRAGMENT_IDS[i]] = true
		gs.current_sequence = id
		gs.flags = {"hub_monster_intro": true} if _arg("intro", "0") == "0" else {}
	var path: String = gs.SEQUENCES[id] if gs and gs.SEQUENCES.has(id) else id
	change_scene_to_file(path)
	for i in range(20): await process_frame
	var g := current_scene
	var room := int(_arg("room", "0"))
	if room > 0 and g.has_method("_enter_room"):
		var r = g.rooms[room - 1]
		g.body.global_position = r.global_position + Vector3(0, 0.1, 6)
		g._enter_room(room)
	var pos := _arg("pos", "")
	if pos != "" and g.get("body"):
		var p := pos.split(",")
		g.body.global_position = Vector3(float(p[0]), float(p[1]), float(p[2]))
	var yaw := _arg("yaw", "")
	if yaw != "" and g.get("body"):
		g.body.rotation.y = deg_to_rad(float(yaw))
		if g.get("cam_target") != null: g.cam_target = g.body.rotation.y + (0.0 if g.get("_intro_running") != null else PI)
	if _arg("light", "0") == "1" and g.get("lamps") != null:
		for lamp in g.lamps:
			if g._in_active_room(lamp): lamp.lit = true
		g.projection_dirty = true
		for i in range(10): await process_frame
	if _arg("release", "0") == "1" and g.has_method("_toggle_shadow"):
		g._toggle_shadow()
		print("release: ", g.shadow_deployed, " ", g.message.text)
		for i in range(int(_arg("walk", "0"))):
			Input.action_press("move_right")
			await physics_frame
		Input.action_release("move_right")
	var place := _arg("shadow", "")
	if place != "" and g.get("shadow_zones") != null:
		var zone: Dictionary = g.shadow_zones[0] if not g.shadow_zones.is_empty() else {}
		var su := float(place.get_slice(",", 0))
		if su < 0.0 and not zone.is_empty(): su = (float(zone.u_min) + float(zone.u_max)) * 0.5
		g.shadow_deployed = true
		g.physical_mode = false
		g.shadow_u = su
		g.shadow_y = float(place.get_slice(",", 1)) if place.contains(",") else (float(zone.y_min) if not zone.is_empty() else 0.0)
		g.shadow_camera_u = su
		g._fade_figure(true)
		print("release: zone ", zone.get("u_min"), "..", zone.get("u_max"), " y ", zone.get("y_min"))
	var sx := _arg("sx", "")
	if sx != "" and g.get("shadow_x") != null:
		g._cinematic = false
		g.wake_left = 0.0
		g._fall_camera = false
		g.shadow_x = float(sx)
		g.shadow_y = float(_arg("sy", "0"))
		g._camera_placed = false
	var campx := _arg("campx", "")
	if campx != "" and g.get("camera") != null:
		g.finished = true
		g._fall_camera = true
		g.camera.position = Vector2(float(campx.get_slice(",", 0)), float(campx.get_slice(",", 1)))
		for l in g.lights: l.set("active", true)
	if _arg("hole", "0") == "1" and g.has_method("_finish"):
		g._cinematic = false
		for mk in g.markers:
			if mk.name == "TheHole":
				g.shadow_x = mk.wall_position().x
				g._finish(mk)
	if _arg("opengates", "0") == "1":
		for gate in g.find_children("*", "", true, false):
			if gate is SombraGate: gate.open()
	var talk := _arg("talk", "")
	if talk != "":
		for i in range(20): await process_frame
		for n in g.find_children("*", "", true, false):
			if n is SombraNPC and String(n.name).contains(talk):
				n._advance()
				if _arg("talk2", "0") == "1": n._advance()
	var call := _arg("call", "")
	if call != "" and g.has_method(call): g.call(call)
	var gcall := _arg("gcall", "")
	if gcall != "":
		get_root().get_node("GameState").call(gcall)
		for i in range(30): await process_frame
	var burst := _arg("burst", "")
	if burst != "":
		# --burst=count:seconds — real-time spaced captures (the frames of a cinematic).
		var count := int(burst.get_slice(":", 0))
		var every := float(burst.get_slice(":", 1))
		var cols := 3
		var cell := Vector2i(426, 240) if count > 1 else root.size
		var sheet := Image.create(cell.x * cols, cell.y * int(ceil(count / float(cols))), false, Image.FORMAT_RGBA8)
		for k in range(count):
			var until := Time.get_ticks_msec() + int(every * 1000.0)
			while Time.get_ticks_msec() < until: await process_frame
			await RenderingServer.frame_post_draw
			var shot_img := root.get_viewport().get_texture().get_image()
			shot_img.convert(Image.FORMAT_RGBA8)
			shot_img.resize(cell.x, cell.y)
			sheet.blit_rect(shot_img, Rect2i(Vector2i.ZERO, cell), Vector2i((k % cols) * cell.x, (k / cols) * cell.y))
		sheet.save_png(ProjectSettings.globalize_path(OUT + _arg("out", id) + "_sheet.png"))
		print("SHOT burst ", _arg("out", id))
		quit()
		return
	for i in range(int(_arg("frames", "90"))): await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_viewport().get_texture().get_image()
	var crop := _arg("crop", "")
	if crop != "":
		var c := crop.split(",")
		img = img.get_region(Rect2i(int(c[0]), int(c[1]), int(c[2]), int(c[3])))
		img.resize(int(c[2]) * 4, int(c[3]) * 4, Image.INTERPOLATE_NEAREST)
	img.save_png(ProjectSettings.globalize_path(OUT + _arg("out", id) + ".png"))
	print("SHOT ", _arg("out", id))
	quit()
