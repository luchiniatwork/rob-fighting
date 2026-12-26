class_name FreeSettings
extends RefCounted
## Free play preferences only. Nothing here is applied to the global audio
## bus, project input map, or to another mode's save.
const PATH := "user://free_settings.json"
var steady := false
var sound := true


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
	if data.version == 1 and data.get("steady") is bool and data.get("sound") is bool:
		steady = data.steady
		sound = data.sound


func save() -> bool:
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	if not file:
		return false
	var ok := file.store_string(JSON.stringify({"version": 1, "steady": steady, "sound": sound}))
	file.flush()
	return ok and file.get_error() == OK
