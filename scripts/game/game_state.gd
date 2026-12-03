extends Node
## Autoload "GameState": progress between sequences, fade transitions, the save game and the
## developer start menu.
## Save game (final iteration): user://savegame.cfg is written every time a playable sequence starts
## (a checkpoint): the sequence, the star fragments, the learned hints, the hub entrance to come back
## to and the one-time flags (e.g. the giant's presentation in the hub). The main menu's Continue
## loads it; Play starts a new game and only replaces the save once the new game reaches its first
## checkpoint (the shadow tutorial), after the menu has asked for confirmation. Every sequence is an ordinary scene listed in SEQUENCES; nothing else needs registering.
##
## Developer tools (debug builds only, never in an exported release):
##   F1  open/close the sequence menu (start any sequence, with or without star fragments)
##   F5  restart the current sequence from its beginning
##   Command line:  Godot --path . -- --seq=hub   (any id from SEQUENCES)

signal fragments_changed(count: int)

const SEQUENCES := {
	"title": "res://scenes/sequences/title.tscn",
	"shadow_tutorial": "res://scenes/sequences/s1_shadow_tutorial.tscn",
	"body_tutorial": "res://scenes/sequences/s2_body_tutorial.tscn",
	# Reference scene, kept out of the normal progression (only the F1 menu opens it).
	"interaction_tutorial": "res://scenes/sequences/s2b_interaction_tutorial.tscn",
	"discovery": "res://scenes/sequences/s2c_discovery_cave.tscn",
	"hub": "res://scenes/sequences/s3_underground_hub.tscn",
	"installation_1": "res://scenes/sequences/s4_installation_1.tscn",
	"installation_2": "res://scenes/sequences/s5_installation_2.tscn",
	"boss": "res://scenes/sequences/s6_extraction_core.tscn",
	"ending": "res://scenes/sequences/ending.tscn",
}
const DEV_ENTRIES := [
	["1 · Tutorial de sombra", "shadow_tutorial", 0],
	["2 · Tutorial del cuerpo (humo y vigilancia)", "body_tutorial", 0],
	["2c · La sombra y la cueva de la estrella", "discovery", 0],
	["(Referencia) Tutorial cuerpo + sombra, fuera de la partida", "interaction_tutorial", 0],
	["3 · Mundo subterráneo", "hub", 0],
	["3b · Mundo subterráneo con 2 fragmentos", "hub", 2],
	["4 · Primera instalación", "installation_1", 0],
	["5 · Segunda instalación (luz intermitente)", "installation_2", 1],
	["6 · Jefe final: el Núcleo de Extracción", "boss", 2],
	["Final", "ending", 2],
	["Pantalla de título", "title", 0],
]
const FRAGMENT_IDS := ["installation_1", "installation_2"]

## Fragment ids collected ("installation_1", "installation_2").
var fragments: Dictionary = {}
## Hub spawn point id used the next time the hub loads (the entrance the player comes back to).
var hub_spawn := ""
## Named entry the next sequence starts at (a Marker3D "Entry_<id>" in it); cleared on arrival.
var entry_point := ""
## Hint ids the player has already learned (they never show again).
var learned_hints: Dictionary = {}
var current_sequence := ""
## Monsters currently chasing the player: hints stay hidden and the chase sting plays.
var chasers := 0
var transitioning := false
## One-time events already seen ("hub_monster_intro"...). Saved with the game.
var flags: Dictionary = {}

const SAVE_PATH := "user://savegame.cfg"
## Sequences that are never a checkpoint (menus and the credits).
const NO_CHECKPOINT := ["title", "ending", "interaction_tutorial", ""]

var _fade_layer: CanvasLayer
var _fade: ColorRect
var _dev_layer: CanvasLayer

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_fade_layer = CanvasLayer.new()
	_fade_layer.layer = 50
	add_child(_fade_layer)
	_fade = ColorRect.new()
	_fade.color = Color(0.008, 0.01, 0.016, 0.0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade_layer.add_child(_fade)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seq="):
			var id := arg.trim_prefix("--seq=")
			if SEQUENCES.has(id): _dev_start.call_deferred(id, 2 if id == "boss" else 0)

func fragment_count() -> int:
	return fragments.size()

func has_star() -> bool:
	return fragment_count() >= FRAGMENT_IDS.size()

func has_fragment(id: String) -> bool:
	return fragments.has(id)

func collect_fragment(id: String) -> void:
	if id == "" or fragments.has(id): return
	fragments[id] = true
	fragments_changed.emit(fragment_count())

func learn_hint(id: String) -> void:
	if id != "": learned_hints[id] = true

func is_hint_learned(id: String) -> bool:
	return id != "" and learned_hints.has(id)

func new_game() -> void:
	fragments.clear()
	learned_hints.clear()
	flags.clear()
	hub_spawn = ""
	entry_point = ""
	go_to("shadow_tutorial")

func set_flag(id: String) -> void:
	flags[id] = true

func has_flag(id: String) -> bool:
	return flags.has(id)

# --- Save game ---------------------------------------------------------------------------------
func has_save() -> bool:
	var cfg := ConfigFile.new()
	return cfg.load(SAVE_PATH) == OK and SEQUENCES.has(str(cfg.get_value("game", "sequence", "")))

## Writes the checkpoint: the sequence that just started and the progress so far.
func save_checkpoint() -> void:
	if current_sequence in NO_CHECKPOINT: return
	var cfg := ConfigFile.new()
	cfg.set_value("game", "sequence", current_sequence)
	cfg.set_value("game", "fragments", fragments.keys())
	cfg.set_value("game", "learned_hints", learned_hints.keys())
	cfg.set_value("game", "flags", flags.keys())
	cfg.set_value("game", "hub_spawn", hub_spawn)
	cfg.set_value("game", "saved_at", Time.get_datetime_string_from_system())
	cfg.save(SAVE_PATH)

## Loads the checkpoint and goes to its sequence. False when there is no valid save.
func continue_game() -> bool:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK: return false
	var id := str(cfg.get_value("game", "sequence", ""))
	if not SEQUENCES.has(id) or id in NO_CHECKPOINT: return false
	fragments.clear()
	for f in cfg.get_value("game", "fragments", []): fragments[str(f)] = true
	learned_hints.clear()
	for h in cfg.get_value("game", "learned_hints", []): learned_hints[str(h)] = true
	flags.clear()
	for f in cfg.get_value("game", "flags", []): flags[str(f)] = true
	hub_spawn = str(cfg.get_value("game", "hub_spawn", ""))
	entry_point = ""
	go_to(id)
	return true

## Fades to black, loads the sequence and fades back in.
func go_to(id: String, fade_time: float = 0.9) -> void:
	if transitioning or not SEQUENCES.has(id): return
	transitioning = true
	chasers = 0
	var tween := create_tween()
	tween.tween_property(_fade, "color:a", 1.0, fade_time)
	await tween.finished
	current_sequence = id
	get_tree().paused = false
	get_tree().change_scene_to_file(SEQUENCES[id])
	await get_tree().process_frame
	await get_tree().process_frame
	transitioning = false
	save_checkpoint()
	var back := create_tween()
	back.tween_property(_fade, "color:a", 0.0, fade_time * 1.3)

func restart_sequence() -> void:
	if current_sequence == "":
		get_tree().reload_current_scene()
	else:
		go_to(current_sequence, 0.35)

## Brief full-screen flash (the monster's catch, a death): color then back to clear.
func flash(color: Color, seconds: float = 0.6) -> void:
	var tween := create_tween()
	_fade.color = Color(color.r, color.g, color.b, 0.0)
	tween.tween_property(_fade, "color:a", 0.85, seconds * 0.35)
	tween.tween_property(_fade, "color:a", 0.0, seconds * 0.65)
	tween.tween_callback(func() -> void: _fade.color = Color(0.008, 0.01, 0.016, 0.0))

## Pause (final iteration 2): Esc or P during play opens scenes/ui/pause_menu.tscn.
const NO_PAUSE := ["title", "ending", ""]
var _pause: Node

func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo: return
	if (key.physical_keycode == KEY_ESCAPE or key.physical_keycode == KEY_P) and _pause == null \
			and not transitioning and _dev_layer == null and not (current_sequence in NO_PAUSE):
		open_pause()
		get_viewport().set_input_as_handled()

func open_pause() -> void:
	_pause = (load("res://scenes/ui/pause_menu.tscn") as PackedScene).instantiate()
	add_child(_pause)
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var bus := AudioServer.get_bus_index("Music")
	if bus >= 0: AudioServer.set_bus_volume_db(bus, -10.0)
	_pause.closed.connect(func() -> void:
		get_tree().paused = false
		if bus >= 0: AudioServer.set_bus_volume_db(bus, -2.0)
		# The open world plays with the mouse captured (camera).
		if current_sequence == "hub": Input.mouse_mode = Input.MOUSE_MODE_CAPTURED)
	_pause.tree_exited.connect(func() -> void:
		_pause = null
		if bus >= 0: AudioServer.set_bus_volume_db(bus, -2.0))

func is_paused_by_menu() -> bool:
	return _pause != null

func _unhandled_input(event: InputEvent) -> void:
	if not OS.is_debug_build(): return
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo: return
	if key.physical_keycode == KEY_F1:
		_toggle_dev_menu()
		get_viewport().set_input_as_handled()
	elif key.physical_keycode == KEY_F5:
		_close_dev_menu()
		restart_sequence()
		get_viewport().set_input_as_handled()

func _dev_start(id: String, fragment_count_wanted: int) -> void:
	_close_dev_menu()
	fragments.clear()
	for i in range(mini(fragment_count_wanted, FRAGMENT_IDS.size())): fragments[FRAGMENT_IDS[i]] = true
	hub_spawn = ""
	go_to(id, 0.25)

func _toggle_dev_menu() -> void:
	if _dev_layer:
		_close_dev_menu()
		return
	_dev_layer = CanvasLayer.new()
	_dev_layer.layer = 60
	add_child(_dev_layer)
	var veil := ColorRect.new()
	veil.color = Color(0, 0, 0, 0.75)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dev_layer.add_child(veil)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	box.custom_minimum_size = Vector2(460, 0)
	box.position = Vector2(-230, -230)
	_dev_layer.add_child(box)
	var title := Label.new()
	title.text = "MENÚ DE DESARROLLO  (F1 cerrar · F5 reiniciar secuencia)"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var first: Button
	for entry in DEV_ENTRIES:
		var button := Button.new()
		button.text = entry[0]
		button.pressed.connect(_dev_start.bind(entry[1], entry[2]))
		box.add_child(button)
		if first == null: first = button
	get_tree().paused = true
	first.grab_focus()

func _close_dev_menu() -> void:
	if _dev_layer == null: return
	_dev_layer.queue_free()
	_dev_layer = null
	get_tree().paused = false
