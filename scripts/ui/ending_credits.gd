extends Control
## The ending (scenes/sequences/ending.tscn, final iteration): the three closing lines fade in one
## after another, then the title (art/Title) and the credits roll up (music: the Credits layer of
## the adaptive music, `creditos`). Space skips the roll; at its end Space goes back to the menu.
## Every text is a node of the scene: edit, add or remove credit lines there.

@export var line_step := 2.4
@export var roll_speed := 38.0
@export var next_sequence := "title"

@onready var lines: Array[Label] = [$Lines/Line1, $Lines/Line2, $Lines/Line3]
@onready var logo: Control = $Logo
@onready var roll: Control = $Roll
@onready var prompt: Label = $Prompt

var _rolling := false
var _done := false
var _time := 0.0

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for l in lines: l.modulate.a = 0.0
	logo.modulate.a = 0.0
	prompt.modulate.a = 0.0
	roll.position.y = size.y + 40.0
	var tw := create_tween()
	tw.tween_interval(0.8)
	for l in lines:
		tw.tween_property(l, "modulate:a", 1.0, 1.4)
		tw.tween_interval(line_step)
	tw.tween_property($Lines, "modulate:a", 0.0, 1.4)
	tw.tween_property(logo, "modulate:a", 1.0, 1.8)
	tw.tween_interval(2.2)
	tw.tween_property(logo, "modulate:a", 0.0, 1.4)
	tw.tween_callback(func() -> void: _rolling = true)
	# Behind the roll, the key art fades in, dark, with a slow push-in (a film's end titles).
	var art := get_node_or_null("KeyArt") as Control
	if art:
		var a := create_tween()
		a.tween_interval(line_step * 3.0 + 8.0)
		a.tween_property(art, "modulate:a", 1.0, 3.0)
		var z := create_tween()
		z.tween_property(art, "scale", Vector2(1.12, 1.12), 70.0).set_trans(Tween.TRANS_SINE)

func _process(delta: float) -> void:
	_time += delta
	if _rolling:
		roll.position.y -= roll_speed * delta
		if roll.position.y + roll.size.y < size.y * 0.45: _finish_roll()
	if _done: prompt.modulate.a = 0.35 + 0.55 * (0.5 + 0.5 * sin(_time * 2.2))
	if Input.is_action_just_pressed("ui_accept") or Input.is_physical_key_pressed(KEY_SPACE):
		if _done: _back_to_menu()
		elif _rolling: roll_speed = 420.0

func _finish_roll() -> void:
	if _done: return
	_rolling = false
	_done = true

func _back_to_menu() -> void:
	_done = false
	var game := get_node_or_null("/root/GameState")
	if game: game.go_to(next_sequence, 1.5)
