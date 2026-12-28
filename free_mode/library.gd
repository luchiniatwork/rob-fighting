class_name FreeLibrary
extends RefCounted
## A snapshot per menu visit. Preset and slot identities survive duplicate names.
var designs: Dictionary[String, RobotBlueprint] = {}
var over_cap: Array[String] = []
var needs_repair: Array[String] = []


func _init() -> void:
	for key in RobotBlueprint.PRESETS:
		designs[key] = RobotBlueprint.starter(key)
	for slot in range(1, BlueprintStore.SLOT_COUNT + 1):
		var saved := BlueprintStore.load_slot(slot, false)
		if saved == null:
			continue
		var id := "slot_%d" % slot
		designs[id] = saved
		var report := BlueprintValidator.check(saved, false)
		if report.repairable:
			needs_repair.append(id)
		if report.mass_kg > report.cap_kg:
			over_cap.append(id)


func can_enter(id: String) -> bool:
	return designs.has(id) and id not in over_cap and id not in needs_repair


func copy(id: String, unrestricted := false) -> RobotBlueprint:
	if not designs.has(id) or (id in over_cap and not unrestricted):
		return null
	return designs[id].copy()


func slot_number(id: String) -> int:
	return id.trim_prefix("slot_").to_int() if id.begins_with("slot_") else 0


func label(id: String) -> String:
	var slot := slot_number(id)
	var prefix := L10n.t("Slot %02d") % slot if slot else L10n.t("Preset")
	var warning := L10n.t("No cap · ") if id in over_cap else ""
	if id in needs_repair:
		warning = L10n.t("Check fit") + " · "
	return "%s   /   %s%s" % [prefix, warning, designs[id].display_name]
