extends CanvasLayer
## Pause menu (final iteration 2), opened by GameState with Esc / P during play. The tree is
## paused (movement, enemies, physics, timers, animations and their sounds stop); the music keeps
## playing, lower. Resume continues exactly where the game was. Main menu asks first and saves the
## progress (the checkpoint of this area, plus fragments, flags and NPC talks) before leaving.

signal closed

@onready var main_box: Control = $Center/Main
@onready var confirm_box: Control = $Center/Confirm

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	$Center/Main/Resume.pressed.connect(close)
	$Center/Main/MainMenu.pressed.connect(func() -> void: _show(false))
	$Center/Confirm/Buttons/Yes.pressed.connect(_to_menu)
	$Center/Confirm/Buttons/No.pressed.connect(func() -> void: _show(true))
	_show(true)
	$Shade.modulate.a = 0.0
	create_tween().tween_property($Shade, "modulate:a", 1.0, 0.2)

func _show(main: bool) -> void:
	main_box.visible = main
	confirm_box.visible = not main
	(($Center/Main/Resume if main else $Center/Confirm/Buttons/No) as Button).call_deferred("grab_focus")

func close() -> void:
	closed.emit()
	queue_free()

func _to_menu() -> void:
	var state := get_node_or_null("/root/GameState")
	if state:
		state.save_checkpoint()
		get_tree().paused = false
		state.go_to("title", 0.8)
	queue_free()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or (event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).physical_keycode == KEY_P):
		if confirm_box.visible: _show(true)
		else: close()
		get_viewport().set_input_as_handled()
