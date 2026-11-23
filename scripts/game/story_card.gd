extends Control
## Title screen and ending card (scenes/sequences/title.tscn, ending.tscn). Its Label children
## fade in one after another in tree order; Space then goes to `next_sequence` ("new_game" starts
## a fresh game). Edit texts, fonts and colors directly in the scene.

@export var next_sequence := "new_game"
@export var fade_step := 1.2
## Label that pulses while waiting for Space (e.g. "PULSA ESPACIO").
@export var pulse_label: NodePath
@export var music_key := "title_start"

var _ready_for_input := false
var _time := 0.0
var _pulse: Label

func _ready() -> void:
	_pulse = get_node_or_null(pulse_label) as Label
	var dev := get_node_or_null("DevHint") as Label
	if dev: dev.visible = OS.is_debug_build()
	var tween := create_tween()
	for child in get_children():
		if child is Label and child != dev:
			(child as Label).modulate.a = 0.0
			tween.tween_property(child, "modulate:a", 1.0, fade_step)
	tween.tween_callback(func() -> void: _ready_for_input = true)
	var path := "res://assets/audio/ambience_loop.wav"
	if ResourceLoader.exists(path):
		var ambience := AudioStreamPlayer.new()
		ambience.stream = load(path)
		ambience.volume_db = -16.0
		add_child(ambience)
		ambience.play()

func _process(delta: float) -> void:
	_time += delta
	if _pulse and _ready_for_input: _pulse.modulate.a = 0.35 + 0.55 * (0.5 + 0.5 * sin(_time * 2.2))
	if _ready_for_input and Input.is_physical_key_pressed(KEY_SPACE): _continue()

func _continue() -> void:
	_ready_for_input = false
	var path := "res://assets/audio/%s.wav" % music_key
	if ResourceLoader.exists(path):
		var p := AudioStreamPlayer.new()
		p.stream = load(path)
		p.volume_db = -10.0
		add_child(p)
		p.play()
	var game := get_node_or_null("/root/GameState")
	if game == null: return
	if next_sequence == "new_game": game.new_game()
	else: game.go_to(next_sequence, 1.5)
