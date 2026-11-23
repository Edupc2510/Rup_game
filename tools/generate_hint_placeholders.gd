extends SceneTree
## Writes the PLACEHOLDER pencil sketches used by the tutorial notes (assets/hints/*.png) and the
## paper sheet behind them. Replace any PNG with your own hand drawing (same file name, any size,
## transparent background recommended) and every hint using it updates. Run only to regenerate:
##   Godot --headless --path . --script res://tools/generate_hint_placeholders.gd
## Existing files are NOT overwritten unless you pass  -- --force

const OUT := "res://assets/hints/"
const W := 256
const H := 192
const INK := Color(0.16, 0.13, 0.11, 0.92)
const SHADOW_INK := Color(0.05, 0.05, 0.07, 0.95)
var img: Image
var rng := RandomNumberGenerator.new()
var force := false

func _initialize() -> void:
	force = "--force" in OS.get_cmdline_user_args()
	rng.seed = 77
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	_paper()
	_sketch("hint_move", _draw_move)
	_sketch("hint_jump", _draw_jump)
	_sketch("hint_lever", _draw_lever)
	_sketch("hint_light", _draw_light)
	_sketch("hint_danger", _draw_danger)
	_sketch("hint_release", _draw_release)
	_sketch("hint_push", _draw_push)
	_sketch("hint_plate", _draw_plate)
	_sketch("hint_no_jump", _draw_no_jump)
	_sketch("hint_hide", _draw_hide)
	_sketch("hint_noise", _draw_noise)
	_sketch("hint_blink", _draw_blink)
	_sketch("hint_star", _draw_star)
	print("Hint placeholders written to ", OUT)
	quit(0)

func _sketch(name: String, painter: Callable) -> void:
	var path := OUT + name + ".png"
	if FileAccess.file_exists(path) and not force: return
	img = Image.create(W, H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	painter.call()
	img.save_png(ProjectSettings.globalize_path(path))

func _paper() -> void:
	var path := OUT + "paper.png"
	if FileAccess.file_exists(path) and not force: return
	var w := 320
	var h := 300
	var paper := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.frequency = 0.04
	for y in range(h):
		for x in range(w):
			var edge := minf(minf(x, w - 1 - x), minf(y, h - 1 - y))
			var tear := 3.0 + 4.0 * absf(noise.get_noise_2d(x * 3.0, y * 3.0))
			if edge < tear:
				paper.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			var n := noise.get_noise_2d(x, y) * 0.05 + noise.get_noise_2d(x * 7.0, y * 7.0) * 0.025
			var stain := clampf(1.0 - edge / 40.0, 0.0, 1.0) * 0.12
			var v := 0.9 + n - stain
			# Faint ruled lines, like a page torn from a notebook.
			if y % 24 == 0: v -= 0.05
			paper.set_pixel(x, y, Color(v, v * 0.95, v * 0.84, 0.97))
	paper.save_png(ProjectSettings.globalize_path(path))

# ---------- pencil primitives (slightly wobbly, like a hand drawing) ----------
func _dot(p: Vector2, r: float, c: Color) -> void:
	for y in range(int(p.y - r) - 1, int(p.y + r) + 2):
		for x in range(int(p.x - r) - 1, int(p.x + r) + 2):
			if x < 0 or y < 0 or x >= W or y >= H: continue
			var d := Vector2(x, y).distance_to(p)
			if d <= r:
				var a := c.a * clampf(r - d + 0.5, 0.0, 1.0) * rng.randf_range(0.75, 1.0)
				var old := img.get_pixel(x, y)
				img.set_pixel(x, y, Color(c.r, c.g, c.b, maxf(old.a, a)))

func _line(a: Vector2, b: Vector2, thick: float = 2.0, c: Color = INK) -> void:
	var steps := int(a.distance_to(b) * 1.5) + 1
	var wobble := rng.randf_range(-1.5, 1.5)
	var normal := (b - a).orthogonal().normalized()
	for i in range(steps + 1):
		var t := float(i) / steps
		var p := a.lerp(b, t) + normal * sin(t * PI) * wobble
		_dot(p, thick * 0.5, c)

func _circle(c: Vector2, r: float, thick: float = 2.0, color: Color = INK) -> void:
	var prev := c + Vector2(r, 0)
	for i in range(1, 41):
		var a := TAU * i / 40.0
		var p := c + Vector2(cos(a), sin(a)) * (r + rng.randf_range(-0.6, 0.6))
		_line(prev, p, thick, color)
		prev = p

func _fill_rect(r: Rect2, c: Color) -> void:
	for y in range(int(r.position.y), int(r.end.y)):
		for x in range(int(r.position.x), int(r.end.x)):
			if x >= 0 and y >= 0 and x < W and y < H: img.set_pixel(x, y, c)

func _rect(r: Rect2, thick: float = 2.0) -> void:
	_line(r.position, Vector2(r.end.x, r.position.y), thick)
	_line(Vector2(r.end.x, r.position.y), r.end, thick)
	_line(r.end, Vector2(r.position.x, r.end.y), thick)
	_line(Vector2(r.position.x, r.end.y), r.position, thick)

func _arrow(a: Vector2, b: Vector2, thick: float = 2.0) -> void:
	_line(a, b, thick)
	var d := (b - a).normalized()
	_line(b, b - d.rotated(0.5) * 10.0, thick)
	_line(b, b - d.rotated(-0.5) * 10.0, thick)

func _dotted_arc(a: Vector2, b: Vector2, height: float) -> void:
	for i in range(0, 21, 2):
		var t := float(i) / 20.0
		var p := a.lerp(b, t) + Vector2(0, -sin(t * PI) * height)
		var q := a.lerp(b, t + 0.05) + Vector2(0, -sin((t + 0.05) * PI) * height)
		_line(p, q, 1.6)

## Rag-doll figure (the protagonist). Filled = its shadow.
func _figure(feet: Vector2, s: float = 1.0, filled: bool = false, lean: float = 0.0) -> void:
	var c := SHADOW_INK if filled else INK
	var head := feet + Vector2(lean * 12.0, -46.0) * s
	var hip := feet + Vector2(lean * 4.0, -18.0) * s
	if filled:
		for i in range(10): _circle(head, 9.0 * s * (1.0 - i * 0.1), 2.0, c)
		for i in range(5): _line(head + Vector2(-4 + i * 2, 8) * s, hip + Vector2(-4 + i * 2, 0) * s, 3.0, c)
	else:
		_circle(head, 9.0 * s, 2.0, c)
		_line(head + Vector2(0, 9) * s, hip, 2.2, c)
	_line(hip, feet + Vector2(-7, 0) * s, 2.2, c)
	_line(hip, feet + Vector2(7, 0) * s, 2.2, c)
	_line(head + Vector2(0, 16) * s, head + Vector2(-13 + lean * 10.0, 26) * s, 2.0, c)
	_line(head + Vector2(0, 16) * s, head + Vector2(13 + lean * 10.0, 26) * s, 2.0, c)

func _key(center: Vector2, letter: String) -> void:
	_rect(Rect2(center - Vector2(13, 13), Vector2(26, 26)), 1.8)
	# Block letters from strokes (only the few keys the game uses).
	var o := center
	match letter:
		"E":
			_line(o + Vector2(-5, -7), o + Vector2(-5, 7)); _line(o + Vector2(-5, -7), o + Vector2(5, -7))
			_line(o + Vector2(-5, 0), o + Vector2(3, 0)); _line(o + Vector2(-5, 7), o + Vector2(5, 7))
		"Q":
			_circle(o, 6.5, 1.8); _line(o + Vector2(2, 3), o + Vector2(7, 8))
		"A":
			_line(o + Vector2(-6, 7), o + Vector2(0, -7)); _line(o + Vector2(0, -7), o + Vector2(6, 7)); _line(o + Vector2(-3, 2), o + Vector2(3, 2))
		"D":
			_line(o + Vector2(-5, -7), o + Vector2(-5, 7)); _line(o + Vector2(-5, -7), o + Vector2(3, -4)); _line(o + Vector2(3, -4), o + Vector2(3, 4)); _line(o + Vector2(3, 4), o + Vector2(-5, 7))
		"W":
			_line(o + Vector2(-7, -7), o + Vector2(-4, 7)); _line(o + Vector2(-4, 7), o + Vector2(0, -1)); _line(o + Vector2(0, -1), o + Vector2(4, 7)); _line(o + Vector2(4, 7), o + Vector2(7, -7))
		"S":
			_line(o + Vector2(5, -6), o + Vector2(-5, -5)); _line(o + Vector2(-5, -5), o + Vector2(4, 4)); _line(o + Vector2(4, 4), o + Vector2(-5, 7))
		"_":
			_line(o + Vector2(-8, 4), o + Vector2(8, 4))

# ---------- sketches ----------
func _draw_move() -> void:
	_line(Vector2(30, 150), Vector2(226, 150), 1.5)
	_figure(Vector2(128, 150), 1.4)
	_arrow(Vector2(100, 120), Vector2(60, 120)); _arrow(Vector2(156, 120), Vector2(196, 120))
	_key(Vector2(70, 36), "W"); _key(Vector2(100, 36), "A"); _key(Vector2(130, 36), "S"); _key(Vector2(160, 36), "D")

func _draw_jump() -> void:
	_fill_rect(Rect2(20, 140, 80, 40), Color(0.05, 0.05, 0.07, 0.85))
	_fill_rect(Rect2(160, 110, 80, 70), Color(0.05, 0.05, 0.07, 0.85))
	_figure(Vector2(60, 140), 1.0, true)
	_dotted_arc(Vector2(70, 130), Vector2(190, 100), 70.0)
	_figure(Vector2(196, 110), 1.0, true)
	_rect(Rect2(108, 18, 60, 22), 1.8); _key(Vector2(138, 29), "_")

func _draw_lever() -> void:
	_line(Vector2(20, 20), Vector2(20, 170), 1.2); _line(Vector2(236, 20), Vector2(236, 170), 1.2)
	_rect(Rect2(140, 70, 30, 40), 2.0)
	_line(Vector2(155, 90), Vector2(185, 55), 3.0)
	_circle(Vector2(186, 54), 5.0, 2.0)
	_figure(Vector2(120, 168), 1.4, true, 0.3)
	_key(Vector2(60, 50), "E")

func _draw_light() -> void:
	_rect(Rect2(110, 20, 120, 120), 1.4)
	for i in range(18): _line(Vector2(30, 160), Vector2(110 + i * 7, 20 + (i % 2) * 120), 0.8, Color(0.5, 0.38, 0.2, 0.5))
	_circle(Vector2(30, 160), 8.0, 2.0)
	_figure(Vector2(160, 140), 1.2, true)
	_line(Vector2(60, 40), Vector2(90, 70), 3.0); _line(Vector2(90, 40), Vector2(60, 70), 3.0)

func _draw_danger() -> void:
	_line(Vector2(20, 170), Vector2(236, 170), 1.5)
	for i in range(8):
		var x := 80.0 + i * 14.0
		_line(Vector2(x, 170), Vector2(x + 7, 140), 2.0); _line(Vector2(x + 7, 140), Vector2(x + 14, 170), 2.0)
	_figure(Vector2(45, 170), 1.2, true)
	_dotted_arc(Vector2(55, 150), Vector2(215, 160), 80.0)
	_line(Vector2(120, 40), Vector2(150, 70), 3.0); _line(Vector2(150, 40), Vector2(120, 70), 3.0)

func _draw_release() -> void:
	_line(Vector2(160, 10), Vector2(160, 180), 1.6)
	_figure(Vector2(70, 170), 1.3)
	_figure(Vector2(205, 150), 1.3, true)
	_arrow(Vector2(100, 110), Vector2(180, 100))
	_key(Vector2(40, 40), "Q")

func _draw_push() -> void:
	_line(Vector2(20, 165), Vector2(236, 165), 1.5)
	_rect(Rect2(130, 95, 70, 70), 2.4); _line(Vector2(130, 95), Vector2(200, 165), 1.2); _line(Vector2(200, 95), Vector2(130, 165), 1.2)
	_figure(Vector2(100, 165), 1.4, false, 0.6)
	_arrow(Vector2(150, 70), Vector2(210, 70))
	_key(Vector2(50, 40), "D")

func _draw_plate() -> void:
	_line(Vector2(20, 160), Vector2(236, 160), 1.5)
	_rect(Rect2(90, 152, 76, 8), 2.0)
	_figure(Vector2(128, 152), 1.4)
	for i in range(3):
		_line(Vector2(70 - i * 8, 150 - i * 6), Vector2(60 - i * 8, 140 - i * 6), 1.6)
		_line(Vector2(186 + i * 8, 150 - i * 6), Vector2(196 + i * 8, 140 - i * 6), 1.6)
	_rect(Rect2(196, 40, 40, 90), 2.0); _arrow(Vector2(216, 120), Vector2(216, 60))

func _draw_no_jump() -> void:
	_line(Vector2(20, 165), Vector2(236, 165), 1.5)
	_rect(Rect2(150, 120, 60, 45), 2.4)
	_figure(Vector2(100, 165), 1.4)
	_dotted_arc(Vector2(110, 120), Vector2(180, 110), 50.0)
	_line(Vector2(130, 50), Vector2(170, 90), 3.4); _line(Vector2(170, 50), Vector2(130, 90), 3.4)

func _draw_hide() -> void:
	_rect(Rect2(110, 20, 70, 150), 2.6)
	for i in range(4): _line(Vector2(125, 40 + i * 8), Vector2(165, 40 + i * 8), 1.4)
	_circle(Vector2(145, 105), 5.0, 2.0)
	_figure(Vector2(70, 170), 1.3, false, 0.4)
	_arrow(Vector2(85, 110), Vector2(115, 110))
	_key(Vector2(40, 40), "E")

func _draw_noise() -> void:
	_rect(Rect2(40, 110, 60, 55), 2.4)
	for i in range(3): _circle(Vector2(70, 137), 40.0 + i * 18.0, 1.2, Color(0.16, 0.13, 0.11, 0.5))
	# The watching eye.
	_line(Vector2(160, 60), Vector2(200, 45)); _line(Vector2(200, 45), Vector2(240, 60))
	_line(Vector2(160, 60), Vector2(200, 75)); _line(Vector2(200, 75), Vector2(240, 60))
	_circle(Vector2(200, 60), 7.0, 3.0)

func _draw_blink() -> void:
	_circle(Vector2(60, 70), 16.0, 2.4)
	for i in range(8):
		var a := TAU * i / 8.0
		_line(Vector2(60, 70) + Vector2(cos(a), sin(a)) * 24.0, Vector2(60, 70) + Vector2(cos(a), sin(a)) * 36.0, 1.8)
	_circle(Vector2(190, 70), 16.0, 2.4)
	_fill_rect(Rect2(176, 56, 28, 28), Color(0.05, 0.05, 0.07, 0.7))
	_arrow(Vector2(100, 70), Vector2(150, 70))
	_figure(Vector2(60, 180), 0.9, true)
	_arrow(Vector2(170, 150), Vector2(110, 160))

func _draw_star() -> void:
	var c := Vector2(128, 96)
	var prev := Vector2.ZERO
	for i in range(11):
		var r := 60.0 if i % 2 == 0 else 26.0
		var a := -PI / 2.0 + TAU * i / 10.0
		var p := c + Vector2(cos(a), sin(a)) * r
		if i > 0: _line(prev, p, 2.6)
		prev = p
	_line(c + Vector2(-8, -50), c + Vector2(6, 8), 1.6); _line(c + Vector2(6, 8), c + Vector2(-20, 40), 1.6)
