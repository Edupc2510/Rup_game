extends Node
## Autoload "Settings": the two options of the main menu (final iteration), kept between sessions in
## user://settings.cfg.
##   language   — "en" (default) or any locale with a column in locale/strings.csv ("es").
##   resolution — a window size ("1280x720") or "fullscreen". Sizes larger than the screen are never
##                offered (see available_resolutions). The UI scales with the window (stretch mode
##                canvas_items), so every size keeps the same layout.

signal language_changed(locale: String)

const PATH := "user://settings.cfg"
const LANGUAGES := {"en": "English", "es": "Español"}
const SIZES := [Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3840, 2160)]

var language := "en"
## Fullscreen by default in an exported game; a window while developing (editor runs).
var resolution := "fullscreen" if not OS.is_debug_build() else "1600x900"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load()
	TranslationServer.set_locale(language)
	# Headless runs (tests, tools) keep the window alone.
	if DisplayServer.get_name() != "headless" and not OS.get_cmdline_args().has("--script"):
		apply_resolution.call_deferred()

func set_language(locale: String) -> void:
	if not LANGUAGES.has(locale): return
	language = locale
	TranslationServer.set_locale(locale)
	save()
	language_changed.emit(locale)

func set_resolution(value: String) -> void:
	resolution = value
	apply_resolution()
	save()

## Every window size that fits the current screen, plus "fullscreen".
func available_resolutions() -> PackedStringArray:
	var result := PackedStringArray(["fullscreen"])
	var screen := DisplayServer.screen_get_size()
	for s in SIZES:
		if s.x <= screen.x and s.y <= screen.y: result.append("%dx%d" % [s.x, s.y])
	return result

func apply_resolution() -> void:
	if DisplayServer.get_name() == "headless": return
	if resolution == "fullscreen" or not available_resolutions().has(resolution):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		return
	var parts := resolution.split("x")
	var size := Vector2i(int(parts[0]), int(parts[1]))
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(size)
	var screen := DisplayServer.screen_get_position() + (DisplayServer.screen_get_size() - size) / 2
	DisplayServer.window_set_position(screen)

func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("options", "language", language)
	cfg.set_value("options", "resolution", resolution)
	cfg.save(PATH)

func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK: return
	language = str(cfg.get_value("options", "language", "en"))
	if not LANGUAGES.has(language): language = "en"
	resolution = str(cfg.get_value("options", "resolution", resolution))
