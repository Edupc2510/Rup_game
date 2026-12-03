extends Control
## Paper note used by SombraHintTrigger. Layout and look live in scenes/ui/hint_card.tscn:
## "Paper" (TextureRect, the sheet), "Paper/Drawing" (TextureRect, the sketch) and
## "Paper/Caption" (Label, the handwritten line). Edit that scene to restyle every hint at once.

func present(drawing: Texture2D, caption: String, screen_position: Vector2, tilt_degrees: float) -> void:
	var paper := get_node("Paper") as Control
	var picture := get_node("Paper/Drawing") as TextureRect
	var label := get_node("Paper/Caption") as Label
	if drawing: picture.texture = SombraText.hint_texture(drawing)
	label.text = caption
	# Final iteration 2: hints sit low on the right (texts live at the bottom of the screen).
	# Right side, middle height: never over the subtitles (bottom band, SombraText.style_subtitle).
	screen_position = Vector2(clampf(screen_position.x, 0.8, 0.86), clampf(screen_position.y, 0.4, 0.48))
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper.anchor_left = screen_position.x
	paper.anchor_right = screen_position.x
	paper.anchor_top = screen_position.y
	paper.anchor_bottom = screen_position.y
	paper.position -= paper.size * 0.5
	paper.pivot_offset = paper.size * 0.5
	paper.rotation_degrees = tilt_degrees
	modulate.a = 0.0
	paper.scale = Vector2(0.94, 0.94)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(self, "modulate:a", 1.0, 0.45)
	tween.tween_property(paper, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func dismiss(done: Callable) -> void:
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.5)
	tween.tween_callback(done)
