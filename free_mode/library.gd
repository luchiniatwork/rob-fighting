class_name FreeLibrary
extends RefCounted
## A snapshot per menu visit. Preset and slot identities survive duplicate names.
var designs: Dictionary[String, RobotBlueprint] = {}
var over_cap: Array[String] = []


func _init() -> void:
	for key in RobotBlueprint.PRESETS:
		designs[key] = RobotBlueprint.starter(key)
	for slot in range(1, BlueprintStore.SLOT_COUNT + 1):
		var saved := BlueprintStore.load_slot(slot, false)
		if saved == null:
			continue
		var id := "slot_%d" % slot
		designs[id] = saved
		if RobotAssembly.build(saved) == null:
			over_cap.append(id)


func copy(id: String, unrestricted := false) -> RobotBlueprint:
	if not designs.has(id) or (id in over_cap and not unrestricted):
		return null
	return designs[id].copy()


func slot_number(id: String) -> int:
	return id.trim_prefix("slot_").to_int() if id.begins_with("slot_") else 0


func label(id: String) -> String:
	var slot := slot_number(id)
	var prefix := L10n.t("Slot %02d") % slot if slot else L10n.t("Preset")
	return "%s   /   %s%s" % [prefix, L10n.t("No cap · ") if id in over_cap else "", designs[id].display_name]
