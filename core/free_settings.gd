class_name FreeSettings
extends RefCounted
## Shared preferences. Keep the original path and read v1's two switches.
## Never touch the global audio bus, input map or career save.
const PATH := "user://free_settings.json"
const VERSION := 2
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
	if (data.version == 1 or data.version == VERSION) and data.get("steady") is bool and data.get("sound") is bool:
		steady = data.steady
		sound = data.sound
		if data.get("quiet") is bool:
			quiet = data.quiet
		if data.get("markers") is bool:
			markers = data.markers
		if data.version == VERSION and data.get("high_quality") is bool:
			high_quality = data.high_quality


func apply(bout: CombatMatch) -> void:
	bout.set_presentation(steady, sound, -12.0 if quiet else 0.0, markers, high_quality)


func save() -> bool:
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	if not file:
		return false
	var ok := file.store_string(JSON.stringify({"version": VERSION, "steady": steady,
		"sound": sound, "quiet": quiet, "markers": markers, "high_quality": high_quality}))
	file.flush()
	return ok and file.get_error() == OK
