class_name FreeSettings
extends RefCounted
## Shared preferences. Keep the original path and read v1's two switches.
## Reading is side-effect free. The menu applies desktop and control changes.
const PATH := "user://free_settings.json"
const VERSION := 4
const SIZES := [Vector2i(960, 540), Vector2i(1024, 768), Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3840, 2160)]
const DEFAULT_SIZE := Vector2i(1280, 720)
const CHANNELS := ["effects", "ambience", "speech", "music"]
const QUIET_DB := -12.0
var mix := {"effects": 100, "ambience": 100, "speech": 100, "music": 100}
var steady := false
var sound := true
var quiet := false
var markers := true
var high_quality := false
var bindings := Bindings.DEFAULTS.duplicate(true)
var language := "en"
var resolution := DEFAULT_SIZE
var fullscreen := false
var has_display := false


func _init() -> void:
	var file := FileAccess.open(PATH, FileAccess.READ)
	if not file or file.get_length() > 16384:
		return
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK or not json.data is Dictionary:
		return
	var data: Dictionary = json.data
	if not (data.get("version") is int or data.get("version") is float):
		return
	if (data.version == 1 or data.version == 2 or data.version == 3 or data.version == VERSION) and data.get("steady") is bool and data.get("sound") is bool:
		steady = data.steady
		sound = data.sound
		if data.get("quiet") is bool:
			quiet = data.quiet
		if data.get("markers") is bool:
			markers = data.markers
		if data.version >= 2 and data.get("high_quality") is bool:
			high_quality = data.high_quality
		if data.version == VERSION:
			bindings = Bindings.decode(data.get("bindings"))
			if data.get("language") is String and data.language in L10n.LANGUAGES:
				language = data.language
			if data.get("fullscreen") is bool:
				fullscreen = data.fullscreen
			if data.get("resolution") is String:
				for size: Vector2i in SIZES:
					if data.resolution == size_id(size):
						resolution = size
						has_display = true
		if data.version >= 3 and data.get("mix") is Dictionary:
			for channel in CHANNELS:
				var value: Variant = data.mix.get(channel)
				if (value is int or value is float) and value >= 0 and value <= 100 and fmod(value, 10.0) == 0:
					mix[channel] = int(value)


func apply(bout: CombatMatch) -> void:
	bout.set_presentation(steady, sound, QUIET_DB if quiet else 0.0, markers, high_quality, mix)


static func size_id(size: Vector2i) -> String:
	return "%dx%d" % [size.x, size.y]


static func display(window: Window, size: Vector2i, full: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	# Borderless fullscreen uses the monitor's native resolution. Remember the
	# chosen window size and adapt when a monitor is unplugged between runs.
	if full:
		window.mode = Window.MODE_FULLSCREEN
		return
	window.mode = Window.MODE_WINDOWED
	var area := DisplayServer.screen_get_usable_rect(window.current_screen)
	var fit := minf(1.0, minf(float(area.size.x) / size.x, float(area.size.y) / size.y))
	if fit > 0:
		window.size = Vector2i(Vector2(size) * fit)
		window.position = area.position + (area.size - window.size) / 2


func save() -> bool:
	var temp := PATH + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if not file:
		return false
	var ok := file.store_string(JSON.stringify({"version": VERSION, "steady": steady,
		"sound": sound, "quiet": quiet, "markers": markers, "high_quality": high_quality, "mix": mix,
		"bindings": bindings, "language": language, "resolution": size_id(resolution), "fullscreen": fullscreen}))
	file.flush()
	ok = ok and file.get_error() == OK
	file.close()
	return ok and DirAccess.rename_absolute(temp, PATH) == OK
