extends SceneTree
## Final iteration: main menu, save game, Continue, language and resolution options.
##   Godot --headless --path . --script res://tests/menu_save_check.gd
## Uses the real user://savegame.cfg and settings.cfg: it backs them up first and restores them.

var failures := 0
var state: Node
var settings: Node

func _initialize() -> void: call_deferred("_run")

func _check(condition: bool, label: String) -> void:
	if condition: print("  ok  ", label)
	else:
		failures += 1
		printerr("  FAIL ", label)

func _frames(n: int) -> void:
	for i in range(n): await process_frame

func _backup(path: String) -> String:
	if FileAccess.file_exists(path):
		var data := FileAccess.get_file_as_string(path)
		return data
	return ""

func _restore(path: String, data: String) -> void:
	if data == "":
		if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		return
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(data)
	f.close()

func _wait_scene(id: String) -> bool:
	for i in range(600):
		await process_frame
		if state.current_sequence == id and not state.transitioning and current_scene and current_scene.scene_file_path == state.SEQUENCES[id]: return true
	return false

func _run() -> void:
	state = root.get_node("GameState")
	settings = root.get_node("Settings")
	var save_bak := _backup(state.SAVE_PATH)
	var settings_bak := _backup(settings.PATH)
	if FileAccess.file_exists(state.SAVE_PATH): DirAccess.remove_absolute(ProjectSettings.globalize_path(state.SAVE_PATH))
	print("Menú principal")
	change_scene_to_file(state.SEQUENCES["title"])
	await _frames(30)
	var menu := current_scene
	_check(menu.get_node_or_null("Logo") is TextureRect and (menu.get_node("Logo") as TextureRect).texture != null, "The menu shows the title PNG")
	_check(menu.get_node("Center/Main/Buttons/Play") is Button and menu.get_node("Center/Main/Buttons/Options") is Button, "Play, Continue and Options exist")
	_check((menu.get_node("Center/Main/Buttons/Continue") as Button).disabled, "Without a save, Continue is disabled")
	_check(menu.get_node("Center/Main/NoSave").visible, "…and says there is no saved game")
	# Options: resolutions fit the screen, language changes the texts.
	var res: PackedStringArray = settings.available_resolutions()
	_check(res.size() >= 1 and res[0] == "fullscreen", "Resolution list starts with Fullscreen (%s)" % ", ".join(res))
	settings.set_language("es")
	await _frames(2)
	_check(TranslationServer.get_locale().begins_with("es") and tr("Play") == "Jugar", "Language: Spanish translates the menu (Play -> %s)" % tr("Play"))
	var cfg := ConfigFile.new()
	_check(cfg.load(settings.PATH) == OK and cfg.get_value("options", "language") == "es", "The language choice is saved between sessions")
	settings.set_language("en")
	_check(tr("Play") == "Play", "English is back (default)")
	# Play: a new game from the shadow tutorial; the checkpoint is written there.
	menu.get_node("Center/Main/Buttons/Play").emit_signal("pressed")
	_check(await _wait_scene("shadow_tutorial"), "Play starts the shadow tutorial")
	_check(state.has_save(), "The first checkpoint is saved")
	# Progress, then a checkpoint in the hub.
	state.fragments = {"installation_1": true}
	state.set_flag("hub_monster_intro")
	state.hub_spawn = "installation_1"
	state.go_to("hub", 0.1)
	_check(await _wait_scene("hub"), "Into the hub")
	# Forget everything, then Continue from the menu.
	state.fragments.clear()
	state.flags.clear()
	state.hub_spawn = ""
	state.go_to("title", 0.1)
	await _wait_scene("title")
	await _frames(10)
	menu = current_scene
	_check(not (menu.get_node("Center/Main/Buttons/Continue") as Button).disabled, "With a save, Continue is enabled")
	menu.get_node("Center/Main/Buttons/Continue").emit_signal("pressed")
	_check(await _wait_scene("hub"), "Continue loads the saved sequence (the hub)")
	_check(state.has_fragment("installation_1") and state.has_flag("hub_monster_intro") and state.hub_spawn == "installation_1", "…with its fragments, flags and return point")
	# Play with a save asks before replacing it.
	state.go_to("title", 0.1)
	await _wait_scene("title")
	await _frames(10)
	menu = current_scene
	menu.get_node("Center/Main/Buttons/Play").emit_signal("pressed")
	await _frames(3)
	_check(menu.get_node("Center/Confirm").visible and state.current_sequence == "title", "Play with a save asks for confirmation first")
	menu.get_node("Center/Confirm/Buttons/No").emit_signal("pressed")
	await _frames(3)
	_check(menu.get_node("Center/Main").visible and state.has_save(), "No keeps the save and returns to the menu")
	_restore(state.SAVE_PATH, save_bak)
	_restore(settings.PATH, settings_bak)
	print("Menu/save check: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)
