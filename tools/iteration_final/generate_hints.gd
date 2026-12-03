extends SceneTree
## Final iteration 2: the hints that have no new drawing yet, made in the style of the new ones
## (art/hints/hint_*.PNG: an ink blot with chalk drawings). A new blot is emptied of its chalk; then
## chalk pieces cut from the new hints (the bunny, the E key, the skull, the curved arrow) and simple
## shapes drawn with a jittered chalk stroke are composed on it. Output: art/hints/hint_<name>.png.
## Replace any of them with a hand-drawn version of the same name whenever you have one.
##   Godot --headless --path . --script res://tools/iteration_final/generate_hints.gd

const CHALK := Color(0.84, 0.86, 0.9)
const DIR := "res://art/hints/"
var rng := RandomNumberGenerator.new()
var palanca: Image
var pinchos: Image
var sombra: Image

func _load(name: String) -> Image:
	var img := Image.load_from_file(ProjectSettings.globalize_path(DIR + name))
	img.convert(Image.FORMAT_RGBA8)
	return img

func _initialize() -> void:
	rng.seed = 2026
	palanca = _load("hint_palanca.PNG")
	pinchos = _load("hint_pinchos.PNG")
	sombra = _load("hint_sombra.PNG")
	var blank := _blank_blot(palanca)
	# hide: E key, the bunny, a locker, the curved arrow into it.
	var img := blank.duplicate() as Image
	_paste(img, palanca, Rect2i(1035, 585, 215, 195), Vector2i(1070, 560))
	_paste(img, palanca, Rect2i(956, 826, 220, 250), Vector2i(900, 830))
	_locker(img, Vector2(1340, 840))
	_arrow(img, Vector2(1130, 860), Vector2(1240, 860))
	_save(img, "hint_esconderse")
	# push: the bunny pushing a crate, a straight arrow.
	img = blank.duplicate()
	_paste(img, sombra, Rect2i(935, 885, 175, 200), Vector2i(920, 830))
	_crate(img, Vector2(1180, 880), 170.0)
	_arrow(img, Vector2(1290, 760), Vector2(1430, 760))
	_save(img, "hint_empujar")
	# light: E key, the bunny, a lantern with rays.
	img = blank.duplicate()
	_paste(img, palanca, Rect2i(1035, 585, 215, 195), Vector2i(1080, 560))
	_paste(img, palanca, Rect2i(956, 826, 220, 250), Vector2i(900, 830))
	_lantern(img, Vector2(1300, 930), true)
	_save(img, "hint_linterna")
	# plate: a crate over a pressure plate, a down arrow.
	img = blank.duplicate()
	_crate(img, Vector2(1180, 760), 150.0)
	_arrow(img, Vector2(1180, 860), Vector2(1180, 940))
	_line(img, Vector2(980, 1010), Vector2(1400, 1010), 10.0)
	_rect(img, Rect2(1090, 975, 180, 34), 9.0)
	_paste(img, sombra, Rect2i(935, 885, 175, 200), Vector2i(930, 800))
	_save(img, "hint_placa")
	# blink: a lantern lit, then dark, arrows between (wait for the light).
	img = blank.duplicate()
	_lantern(img, Vector2(1030, 900), true)
	_lantern(img, Vector2(1330, 900), false)
	_arrow(img, Vector2(1110, 760), Vector2(1250, 760))
	_arrow(img, Vector2(1250, 1050), Vector2(1110, 1050))
	_save(img, "hint_luz")
	# smoke: smoke curls over a vent, the skull, the bunny keeping away.
	img = blank.duplicate()
	_paste(img, pinchos, Rect2i(985, 555, 210, 225), Vector2i(1090, 520))
	for k in range(3): _smoke(img, Vector2(1180 + (k - 1) * 70, 1000), 230.0)
	_line(img, Vector2(1060, 1020), Vector2(1300, 1020), 10.0)
	_paste(img, sombra, Rect2i(935, 885, 175, 200), Vector2i(880, 840))
	_save(img, "hint_humo")
	# noise / eyes: an eye watching, sound arcs, the bunny walking softly.
	img = blank.duplicate()
	_eye(img, Vector2(1180, 650))
	for k in range(3): _arc(img, Vector2(1060, 960), 60.0 + k * 45.0, -0.9, 0.9)
	_paste(img, sombra, Rect2i(935, 885, 175, 200), Vector2i(1180, 860))
	_save(img, "hint_ruido")
	print("hints generated")
	quit()

## The blot of a new hint with its chalk removed (light pixels inside the blot become ink).
func _blank_blot(src: Image) -> Image:
	var img := src.duplicate() as Image
	var c := Vector2(1170, 840)
	for y in range(430, 1260):
		for x in range(700, 1640):
			var d := (Vector2(x, y) - c) / Vector2(470, 400)
			if d.length() > 1.0: continue
			var p := img.get_pixel(x, y)
			if p.a > 0.5 and p.get_luminance() > 0.13:
				var n := 0.015 + rng.randf() * 0.02
				img.set_pixel(x, y, Color(n, n, n * 1.1, p.a))
	return img

func _paste(dst: Image, src: Image, region: Rect2i, at: Vector2i) -> void:
	for y in range(region.size.y):
		for x in range(region.size.x):
			var p := src.get_pixel(region.position.x + x, region.position.y + y)
			if p.get_luminance() < 0.35 or p.a < 0.5: continue
			var q := dst.get_pixel(at.x + x, at.y + y)
			dst.set_pixel(at.x + x, at.y + y, Color(maxf(p.r, q.r), maxf(p.g, q.g), maxf(p.b, q.b), maxf(p.a, q.a)))

func _dot(img: Image, p: Vector2, r: float) -> void:
	for y in range(int(p.y - r) - 1, int(p.y + r) + 2):
		for x in range(int(p.x - r) - 1, int(p.x + r) + 2):
			var d := Vector2(x, y).distance_to(p)
			if d > r: continue
			# Chalk: grainy edge, a few missing specks.
			if d > r * 0.6 and rng.randf() < 0.35: continue
			var a := clampf((r - d) / 1.5, 0.0, 1.0)
			var q := img.get_pixel(x, y)
			img.set_pixel(x, y, q.lerp(Color(CHALK.r, CHALK.g, CHALK.b, 1.0), a * 0.95))

func _line(img: Image, a: Vector2, b: Vector2, width: float) -> void:
	var n := int(a.distance_to(b) / 2.0) + 1
	var wobble := Vector2(rng.randf_range(-3, 3), rng.randf_range(-3, 3))
	for i in range(n + 1):
		var t := float(i) / n
		var p := a.lerp(b, t) + wobble * sin(t * PI)
		_dot(img, p, width * 0.75 * rng.randf_range(0.85, 1.1))

func _poly(img: Image, pts: Array, width: float, closed: bool = true) -> void:
	for i in range(pts.size() - (0 if closed else 1)):
		_line(img, pts[i], pts[(i + 1) % pts.size()], width)

func _rect(img: Image, r: Rect2, width: float) -> void:
	_poly(img, [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)], width)

func _arc(img: Image, c: Vector2, radius: float, from: float, to: float) -> void:
	var pts := []
	for i in range(17):
		var t := lerpf(from, to, i / 16.0)
		pts.append(c + Vector2(cos(t), sin(t)) * radius)
	_poly(img, pts, 9.0, false)

func _arrow(img: Image, a: Vector2, b: Vector2) -> void:
	_line(img, a, b, 10.0)
	var dir := (b - a).normalized()
	var side := Vector2(-dir.y, dir.x)
	_line(img, b, b - dir * 34 + side * 24, 10.0)
	_line(img, b, b - dir * 34 - side * 24, 10.0)

func _crate(img: Image, c: Vector2, s: float) -> void:
	var r := Rect2(c - Vector2(s, s) * 0.5, Vector2(s, s))
	_rect(img, r, 10.0)
	_line(img, r.position + Vector2(12, 12), r.end - Vector2(12, 12), 8.0)
	_line(img, Vector2(r.end.x - 12, r.position.y + 12), Vector2(r.position.x + 12, r.end.y - 12), 8.0)

func _locker(img: Image, c: Vector2) -> void:
	var r := Rect2(c - Vector2(70, 130), Vector2(140, 260))
	_rect(img, r, 10.0)
	for k in range(3): _line(img, Vector2(r.position.x + 30, r.position.y + 40 + k * 18), Vector2(r.end.x - 30, r.position.y + 40 + k * 18), 6.0)
	_line(img, Vector2(r.end.x - 26, c.y), Vector2(r.end.x - 26, c.y + 34), 8.0)

func _lantern(img: Image, c: Vector2, lit: bool) -> void:
	_rect(img, Rect2(c + Vector2(-48, -70), Vector2(96, 130)), 10.0)
	_poly(img, [c + Vector2(-62, -70), c + Vector2(0, -118), c + Vector2(62, -70)], 10.0)
	_line(img, c + Vector2(-62, 62), c + Vector2(62, 62), 10.0)
	_line(img, c + Vector2(0, -66), c + Vector2(0, 56), 6.0)
	if lit:
		for k in range(7):
			var ang := -PI * 0.5 + (k - 3) * 0.42
			_line(img, c + Vector2(cos(ang), sin(ang) * 0.9) * 130, c + Vector2(cos(ang), sin(ang) * 0.9) * 175, 8.0)
		for y in range(int(c.y) - 40, int(c.y) + 40, 8): _line(img, Vector2(c.x - 30, y), Vector2(c.x + 30, y), 7.0)

func _smoke(img: Image, base: Vector2, height: float) -> void:
	var pts := []
	for i in range(13):
		var t := i / 12.0
		pts.append(base + Vector2(sin(t * TAU * 1.3 + base.x) * 22.0, -t * height))
	_poly(img, pts, 9.0, false)

func _eye(img: Image, c: Vector2) -> void:
	var top := []
	var bottom := []
	for i in range(13):
		var t := i / 12.0
		var x := lerpf(-130, 130, t)
		var y := sin(t * PI) * 60.0
		top.append(c + Vector2(x, -y))
		bottom.append(c + Vector2(x, y))
	_poly(img, top, 10.0, false)
	_poly(img, bottom, 10.0, false)
	for r in [34.0, 18.0]:
		var ring := []
		for i in range(20): ring.append(c + Vector2(cos(i / 20.0 * TAU), sin(i / 20.0 * TAU)) * r)
		_poly(img, ring, 9.0)

func _save(img: Image, name: String) -> void:
	img.save_png(ProjectSettings.globalize_path(DIR + name + ".png"))
