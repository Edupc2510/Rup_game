class_name SombraText
extends RefCounted
## How every on-screen line of SOMBRA is written (final iteration). Texts are English in the scenes
## and scripts; other languages come from locale/strings.csv (Godot's translation system: tr()).
## One text field can hold more than one line:
##   "First line|Second line"        → shown one after another (a short exchange).
##   "One option||Another||A third"  → one of them, at random (deaths, respawns).
## Both can be combined: "A|B||C" picks "A|B" or "C". Translate the whole field as one string.

const SEQUENCE := "|"
const VARIANT := "||"

## The lines to show for `text`, translated, with one variant picked.
static func lines(text: String) -> PackedStringArray:
	if text.strip_edges() == "": return PackedStringArray()
	var translated := TranslationServer.translate(text)
	var options := translated.split(VARIANT, false)
	var chosen: String = options[randi() % options.size()] if options.size() > 0 else translated
	var result := PackedStringArray()
	for line in chosen.split(SEQUENCE, false):
		var clean := line.strip_edges()
		if clean != "": result.append(clean)
	return result

## A queue of lines for a message label: show(text, seconds) replaces what is showing, the lines of a
## sequence follow each other; update(delta) returns the line to display ("" = nothing).
class Queue:
	var _lines: PackedStringArray = []
	var _seconds := 3.0
	var _left := 0.0
	var current := ""

	func show(text: String, seconds: float) -> void:
		_lines = SombraText.lines(text)
		_seconds = seconds
		_next()

	func clear() -> void:
		_lines = []
		current = ""
		_left = 0.0

	func _next() -> void:
		if _lines.is_empty():
			current = ""
			return
		current = _lines[0]
		_lines.remove_at(0)
		# Each line of a sequence gets the full time, short lines a little less.
		_left = maxf(1.6, _seconds * clampf(current.length() / 60.0, 0.55, 1.0)) if _lines.size() > 0 or current.length() < 40 else _seconds

	func update(delta: float) -> String:
		if current == "": return ""
		_left -= delta
		if _left <= 0.0: _next()
		return current

	func busy() -> bool:
		return current != ""

## The one subtitle style of the game (final iteration 2): bottom of the screen, centred, wrapped,
## white smoke with a dark outline, in the game's typeface (IM FELL English, the project theme).
const SUBTITLE_COLOR := Color(0.93, 0.92, 0.9)
static func style_subtitle(label: Label, font_size: int = 26) -> void:
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.anchor_left = 0.12
	label.anchor_right = 0.88
	label.anchor_top = 0.74
	label.anchor_bottom = 0.93
	label.offset_left = 0
	label.offset_right = 0
	label.offset_top = 0
	label.offset_bottom = 0
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", SUBTITLE_COLOR)
	label.add_theme_color_override("font_outline_color", Color(0.01, 0.012, 0.02, 0.92))
	label.add_theme_constant_override("outline_size", 9)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 3)

## The new hint drawings (art/hints, 2420×1668 with wide empty margins): the ink blot only.
static func hint_texture(tex: Texture2D) -> Texture2D:
	if tex == null or tex is AtlasTexture: return tex
	if tex.get_width() == 2420 and tex.get_height() == 1668:
		var a := AtlasTexture.new()
		a.atlas = tex
		a.region = Rect2(470, 250, 1290, 1130)
		return a
	return tex
