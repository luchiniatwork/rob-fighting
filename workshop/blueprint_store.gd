class_name BlueprintStore
extends RefCounted
## Fixed sandbox slots only. Career can store the same dictionary separately.
const SLOT_COUNT := 5


static func _path(slot: int) -> String:
	return "user://workshop_%d.json" % slot


static func save_slot(slot: int, draft: RobotBlueprint, enforce_cap: bool = true) -> Error:
	if slot < 1 or slot > SLOT_COUNT:
		return ERR_INVALID_DATA
	var data := draft.to_dict()
	if RobotBlueprint.from_dict(data) == null or RobotAssembly.build(draft, enforce_cap) == null:
		return ERR_INVALID_DATA
	var path := _path(slot)
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	var ok := file.store_string(JSON.stringify(data))
	file.flush()
	var error := file.get_error()
	file.close()
	if not ok or error != OK:
		return ERR_FILE_CANT_WRITE
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(path + ".tmp"),
		ProjectSettings.globalize_path(path))


# Returns an editable draft, not permission to fight. Keep previously legal
# v1/v2 machines available for repair, without accepting other bad files.
static func load_slot(slot: int, enforce_cap: bool = true) -> RobotBlueprint:
	if slot < 1 or slot > SLOT_COUNT:
		return null
	var file := FileAccess.open(_path(slot), FileAccess.READ)
	if file == null or file.get_length() > 65536:
		return null
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK:
		return null
	var draft := RobotBlueprint.from_dict(json.data)
	if not draft:
		return null
	var report := BlueprintValidator.check(draft, enforce_cap)
	if report.errors.is_empty() or (json.data.version < RobotBlueprint.VERSION and report.repairable):
		return draft
	return null
