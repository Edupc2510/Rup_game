@tool
class_name SombraNPC
extends Node3D
## A character of the world (final iteration 2): its drawing (art/npcs/) standing in the scene,
## alive (breathing, a slow sway, a nod now and then, it turns toward the player), and its own
## dialogue in a comic speech bubble above it.
##   - Walk close: a small "…" bubble shows it can be talked to.
##   - E: the bubble shows the next line (one line per press). Walk away: the bubble closes.
##   - The first time it says `first_lines`; once the star is complete, `star_lines` (if any);
##     afterwards `repeat_lines` (one of them; several = one at random each visit).
##   - Only one bubble at a time in the whole game. Texts are English keys translated by
##     locale/strings.csv (the language chosen in Options).
## Everything is editable in the Inspector of each NPC scene (scenes/npcs/).

@export var npc_id := "npc"
@export var npc_name := "NPC":
	set(value):
		npc_name = value
		_refresh()
@export var drawing: Texture2D:
	set(value):
		drawing = value
		_refresh()
## Height of the character on screen, in meters (the protagonist is ~1.45 m).
@export var height := 1.4:
	set(value):
		height = value
		_refresh()
@export var talk_radius := 2.6
@export var first_lines: PackedStringArray = []
@export var star_lines: PackedStringArray = []
@export var repeat_lines: PackedStringArray = []
## Breathing / sway amount (0 = still).
@export_range(0.0, 2.0, 0.05) var liveliness := 1.0

static var _speaker: SombraNPC
var _sprite: Sprite3D
var _clock := 0.0
var _lines: PackedStringArray = []
var _line := -1
var _talking := false
var _bubble_layer: CanvasLayer
var _bubble: PanelContainer
var _label: Label
var _tail: Polygon2D
var _nod := 0.0
var _nod_wait := 3.0

func _ready() -> void:
	_clock = randf() * 10.0
	_refresh()
	if Engine.is_editor_hint(): return
	_build_bubble()

func _refresh() -> void:
	if not is_inside_tree(): return
	_sprite = get_node_or_null("Sprite") as Sprite3D
	if _sprite == null: return
	_sprite.texture = drawing
	if drawing:
		var used := drawing.get_image().get_used_rect() if drawing.get_image() else Rect2i(0, 0, drawing.get_width(), drawing.get_height())
		_sprite.pixel_size = height / maxf(1.0, float(used.size.y))
		# Feet on the ground: the drawing's lowest painted pixel sits at y = 0.
		_sprite.offset = Vector2(drawing.get_width() * 0.5 - (used.position.x + used.size.x * 0.5), used.end.y - drawing.get_height() * 0.5)
		_sprite.position.y = 0.0
		_sprite.centered = true
	var label := get_node_or_null("Name") as Label3D
	if label:
		label.text = npc_name
		label.visible = Engine.is_editor_hint()

func _process(delta: float) -> void:
	if Engine.is_editor_hint() or _sprite == null: return
	_clock += delta
	# Alive: breathing (from the feet), a slow sway, a small nod now and then.
	_nod_wait -= delta
	if _nod_wait <= 0.0:
		_nod_wait = randf_range(3.5, 7.0)
		_nod = 1.0
	_nod = maxf(0.0, _nod - delta * 2.2)
	var breath := sin(_clock * 2.1) * 0.022 * liveliness
	_sprite.scale = Vector3(1.0 - breath * 0.4, 1.0 + breath, 1.0)
	_sprite.rotation.z = sin(_clock * 0.7) * 0.025 * liveliness + sin(_nod * PI) * 0.06 * liveliness
	var player := get_tree().get_first_node_in_group("sombra_player") as Node3D
	if player == null: return
	var to := player.global_position - global_position
	to.y = 0.0
	var near := to.length() < talk_radius
	# It looks toward the player (the drawing turns to face their side).
	if near and absf(to.x) > 0.3:
		var cam := get_viewport().get_camera_3d()
		if cam:
			var right := cam.global_basis.x
			_sprite.flip_h = to.dot(right) < 0.0
	if not near:
		if _talking or (_speaker == self): _close()
		_show_hint(false)
		return
	if _speaker != null and _speaker != self and is_instance_valid(_speaker) and _speaker._talking:
		_show_hint(false)
		return
	if not _talking: _show_hint(true)
	if Input.is_action_just_pressed("interact") and not bool(player.get_meta("hidden", false)): _advance()
	_place_bubble()

func _advance() -> void:
	if _speaker != null and _speaker != self and is_instance_valid(_speaker): _speaker._close()
	_speaker = self
	if not _talking:
		_lines = _pick_lines()
		_line = -1
		_talking = true
	_line += 1
	if _line >= _lines.size():
		_close()
		_remember()
		return
	_say(_lines[_line])

func _pick_lines() -> PackedStringArray:
	var game := get_node_or_null("/root/GameState")
	var talked: bool = game != null and game.has_flag("talked_" + npc_id)
	if game and game.has_star() and not star_lines.is_empty() and not game.has_flag("talked_star_" + npc_id): return star_lines
	if talked and not repeat_lines.is_empty():
		var pick := PackedStringArray()
		pick.append(repeat_lines[randi() % repeat_lines.size()])
		return pick
	return first_lines

func _remember() -> void:
	var game := get_node_or_null("/root/GameState")
	if game == null: return
	if game.has_star() and not star_lines.is_empty(): game.set_flag("talked_star_" + npc_id)
	game.set_flag("talked_" + npc_id)

func _close() -> void:
	_talking = false
	_line = -1
	if _speaker == self: _speaker = null
	if _bubble: _bubble.visible = false
	if _tail: _tail.visible = false

func _show_hint(on: bool) -> void:
	if _bubble == null or _talking: return
	_bubble.visible = on
	_tail.visible = on
	if on:
		_label.text = "…"
		_label.add_theme_font_size_override("font_size", 30)
		_bubble.reset_size()
		_place_bubble()

func _say(text: String) -> void:
	_label.add_theme_font_size_override("font_size", 23)
	_label.text = tr(text)
	_bubble.visible = true
	_tail.visible = true
	_bubble.reset_size()
	_place_bubble()

# --- The comic bubble (screen space, pinned above the head) ----------------------------------------
func _build_bubble() -> void:
	_bubble_layer = CanvasLayer.new()
	_bubble_layer.layer = 5
	add_child(_bubble_layer)
	_bubble = PanelContainer.new()
	_bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.95, 0.93, 0.88)
	style.border_color = Color(0.08, 0.07, 0.07)
	style.set_border_width_all(3)
	style.set_corner_radius_all(22)
	style.content_margin_left = 20
	style.content_margin_right = 20
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	style.shadow_color = Color(0, 0, 0, 0.35)
	style.shadow_size = 6
	_bubble.add_theme_stylebox_override("panel", style)
	_label = Label.new()
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.custom_minimum_size = Vector2(80, 0)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_color_override("font_color", Color(0.1, 0.08, 0.08))
	_bubble.add_child(_label)
	_bubble_layer.add_child(_bubble)
	_tail = Polygon2D.new()
	_tail.polygon = PackedVector2Array([Vector2(-14, 0), Vector2(14, 0), Vector2(-4, 26)])
	_tail.color = Color(0.95, 0.93, 0.88)
	var outline := Line2D.new()
	outline.points = PackedVector2Array([Vector2(-14, 0), Vector2(-4, 26), Vector2(14, 0)])
	outline.width = 3.0
	outline.default_color = Color(0.08, 0.07, 0.07)
	_tail.add_child(outline)
	_bubble_layer.add_child(_tail)
	_bubble.visible = false
	_tail.visible = false

func _place_bubble() -> void:
	if _bubble == null or not _bubble.visible: return
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var head := global_position + Vector3.UP * (height + 0.25)
	if cam.is_position_behind(head):
		_bubble.visible = false
		_tail.visible = false
		return
	var p := cam.unproject_position(head)
	var vp := get_viewport().get_visible_rect().size
	# Long lines wrap; the bubble never leaves the screen.
	var max_w := minf(460.0, vp.x * 0.42)
	# The bubble is as wide as its line (measured with the label's font), up to max_w; longer
	# lines wrap. With autowrap and no width the label would collapse into a vertical column.
	var font := _label.get_theme_font("font")
	var font_size := _label.get_theme_font_size("font_size")
	var text_w := font.get_string_size(_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x if font else 200.0
	_label.custom_minimum_size.x = clampf(text_w + 4.0, 40.0, max_w - 40.0)
	_bubble.reset_size()
	var size := _bubble.size
	var pos := Vector2(p.x - size.x * 0.5, p.y - size.y - 26.0)
	pos.x = clampf(pos.x, 12.0, vp.x - size.x - 12.0)
	pos.y = clampf(pos.y, 12.0, vp.y * 0.7 - size.y)
	_bubble.position = pos
	_tail.position = Vector2(clampf(p.x, pos.x + 24.0, pos.x + size.x - 24.0), pos.y + size.y - 2.0)
