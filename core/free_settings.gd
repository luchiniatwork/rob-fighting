class_name FreeSettings
extends RefCounted
## Shared preferences. Keep the original path and read v1's two switches.
## Never touch the global audio bus, input map or career save.
const PATH := "user://free_settings.json"
const VERSION := 3
const CHANNELS := ["effects", "ambience", "speech", "music"]
const QUIET_DB := -12.0
var mix := {"effects": 100, "ambience": 100, "speech": 100, "music": 100}
var steady := false
var sound := true
var quiet := false
var markers := true
var high_quality := false


func _init() -> void:
	var file := FileAccess.open(PATH, FileAccess.READ)
	if not file or file.get_length() > 1024:
		return
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK or not json.data is Dictionary:
		return
	var data: Dictionary = json.data
	if not (data.get("version") is int or data.get("version") is float):
		return
	if (data.version == 1 or data.version == 2 or data.version == VERSION) and data.get("steady") is bool and data.get("sound") is bool:
		steady = data.steady
		sound = data.sound
		if data.get("quiet") is bool:
			quiet = data.quiet
		if data.get("markers") is bool:
			markers = data.markers
		if data.version >= 2 and data.get("high_quality") is bool:
			high_quality = data.high_quality
		if data.version == VERSION and data.get("mix") is Dictionary:
			for channel in CHANNELS:
				var value: Variant = data.mix.get(channel)
				if (value is int or value is float) and value >= 0 and value <= 100 and fmod(value, 10.0) == 0:
					mix[channel] = int(value)


func apply(bout: CombatMatch) -> void:
	bout.set_presentation(steady, sound, QUIET_DB if quiet else 0.0, markers, high_quality, mix)


func save() -> bool:
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	if not file:
		return false
	var ok := file.store_string(JSON.stringify({"version": VERSION, "steady": steady,
		"sound": sound, "quiet": quiet, "markers": markers, "high_quality": high_quality, "mix": mix}))
	file.flush()
	return ok and file.get_error() == OK
