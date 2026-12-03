extends Control
## Main menu of SOMBRA (scenes/sequences/title.tscn, final iteration). Every node is authored in the
## scene; this script only wires the buttons:
##   Play     — a new game from the shadow tutorial. With a saved game it asks first (Confirm); the
##              old save is only replaced when the new game reaches its first checkpoint.
##   Continue — loads the last checkpoint (GameState.continue_game). Disabled without a save.
##   Options  — Resolution and Language only (Settings autoload), kept between sessions.
##   Quit     — closes the game.

@onready var main_panel: Control = $Center/Main
@onready var options_panel: Control = $Center/Options
@onready var confirm_panel: Control = $Center/Confirm
@onready var play_button: Button = $Center/Main/Buttons/Play
@onready var continue_button: Button = $Center/Main/Buttons/Continue
@onready var no_save_label: Label = $Center/Main/NoSave
@onready var resolution_option: OptionButton = $Center/Options/Grid/Resolution
@onready var language_option: OptionButton = $Center/Options/Grid/Language
@onready var logo: Control = $Logo

var _resolutions: PackedStringArray = []
var _busy := false
## Menu v2: the drawing layers (Layers/*, metadata "depth") drift slightly with the mouse and time.
@export var parallax_pixels := 22.0
var _layer_base: Dictionary = {}
var _clock := 0.0

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var state := get_node_or_null("/root/GameState")
	if state: state.current_sequence = "title"
	$Center/Main/Buttons/Play.pressed.connect(_on_play)
	$Center/Main/Buttons/Continue.pressed.connect(_on_continue)
	$Center/Main/Buttons/Options.pressed.connect(_show_panel.bind("options"))
	$Center/Main/Buttons/Quit.pressed.connect(func() -> void: get_tree().quit())
	$Center/Options/Back.pressed.connect(_show_panel.bind("main"))
	$Center/Confirm/Buttons/Yes.pressed.connect(_start_new_game)
	$Center/Confirm/Buttons/No.pressed.connect(_show_panel.bind("main"))
	resolution_option.item_selected.connect(_on_resolution)
	language_option.item_selected.connect(_on_language)
	for b in find_children("*", "Button", true, false):
		(b as Button).focus_entered.connect(_on_focus.bind(b))
		(b as Button).mouse_entered.connect(func() -> void: if not (b as Button).disabled: (b as Button).grab_focus())
	_fill_options()
	_refresh_continue()
	_show_panel("main")
	# The logo fades in over the fog.
	logo.modulate.a = 0.0
	$Center.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(logo, "modulate:a", 1.0, 1.6).set_delay(0.3)
	tw.tween_property($Center, "modulate:a", 1.0, 0.8)
	_store_layers.call_deferred()

func _store_layers() -> void:
	for layer in get_node("Layers").get_children() if has_node("Layers") else []:
		_layer_base[layer] = (layer as Control).position

func _process(delta: float) -> void:
	_clock += delta
	if _layer_base.is_empty(): return
	var vp := get_viewport_rect().size
	var mouse := get_viewport().get_mouse_position() / vp - Vector2(0.5, 0.5)
	for layer in _layer_base:
		var depth := float((layer as Control).get_meta("depth", 0.0))
		var drift := Vector2(sin(_clock * 0.09 + depth * 2.0), cos(_clock * 0.07 + depth)) * 4.0 * depth
		var target: Vector2 = _layer_base[layer] - mouse * parallax_pixels * depth + drift
		(layer as Control).position = (layer as Control).position.lerp(target, minf(1.0, delta * 3.0))

func _refresh_continue() -> void:
	var state := get_node_or_null("/root/GameState")
	var has_save: bool = state != null and state.has_save()
	continue_button.disabled = not has_save
	continue_button.focus_mode = Control.FOCUS_ALL if has_save else Control.FOCUS_NONE
	no_save_label.visible = not has_save

func _show_panel(which: String) -> void:
	main_panel.visible = which == "main"
	options_panel.visible = which == "options"
	confirm_panel.visible = which == "confirm"
	# Deferred: the containers lay out their buttons first (the focus mark needs their size).
	match which:
		"main": (continue_button if not continue_button.disabled else play_button).call_deferred("grab_focus")
		"options": resolution_option.call_deferred("grab_focus")
		"confirm": $Center/Confirm/Buttons/No.call_deferred("grab_focus")

func _on_play() -> void:
	var state := get_node_or_null("/root/GameState")
	if state and state.has_save(): _show_panel("confirm")
	else: _start_new_game()

func _start_new_game() -> void:
	if _busy: return
	_busy = true
	_click()
	var state := get_node_or_null("/root/GameState")
	if state: state.new_game()

func _on_continue() -> void:
	if _busy or continue_button.disabled: return
	var state := get_node_or_null("/root/GameState")
	if state and state.continue_game():
		_busy = true
		_click()
	else: _refresh_continue()

func _fill_options() -> void:
	var settings := get_node_or_null("/root/Settings")
	resolution_option.clear()
	language_option.clear()
	if settings == null: return
	_resolutions = settings.available_resolutions()
	for r in _resolutions:
		resolution_option.add_item(tr("Fullscreen") if r == "fullscreen" else r.replace("x", " × "))
	var current: int = _resolutions.find(settings.resolution)
	resolution_option.select(maxi(0, current))
	var i := 0
	for code in settings.LANGUAGES:
		language_option.add_item(settings.LANGUAGES[code])
		language_option.set_item_metadata(i, code)
		if code == settings.language: language_option.select(i)
		i += 1

func _on_resolution(index: int) -> void:
	var settings := get_node_or_null("/root/Settings")
	if settings and index >= 0 and index < _resolutions.size(): settings.set_resolution(_resolutions[index])

func _on_language(index: int) -> void:
	var settings := get_node_or_null("/root/Settings")
	if settings == null: return
	settings.set_language(str(language_option.get_item_metadata(index)))
	# Buttons and labels translate themselves; the option lists are rebuilt for "Fullscreen".
	_fill_options()

func _on_focus(button: Button) -> void:
	# The lantern mark follows the focused button.
	var mark := $Center/Main/Buttons.get_node_or_null("../Mark") as Control
	if mark and main_panel.visible and button.get_parent() == $Center/Main/Buttons:
		var font := button.get_theme_font("font")
		var text_w := font.get_string_size(tr(button.text), HORIZONTAL_ALIGNMENT_LEFT, -1, button.get_theme_font_size("font_size")).x
		var box: Control = $Center/Main/Buttons
		var target := Vector2(box.position.x + button.position.x + (button.size.x - text_w) * 0.5 - 30.0, box.position.y + button.position.y + button.size.y * 0.5 - 2.0)
		var tw := create_tween()
		tw.tween_property(mark, "position", target, 0.12)
	if is_inside_tree() and has_node("Hover"): ($Hover as AudioStreamPlayer).play()

func _click() -> void:
	if has_node("Click"): ($Click as AudioStreamPlayer).play()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not main_panel.visible:
		_show_panel("main")
		get_viewport().set_input_as_handled()
