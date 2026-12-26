extends SceneTree
## Run in a clean XDG_DATA_HOME after importing the project.

var failures := 0


func _initialize() -> void:
	for division in PartCatalog.CAPS_KG:
		for preset in RobotBlueprint.PRESETS:
			var draft := RobotBlueprint.starter(preset, division)
			var report := RobotAssembly.preview(draft)
			_expect(report.errors.is_empty(), "%s %s: %s" % [division, preset, report.errors])
			_expect(report.spec.parts.size() == draft.parts.size(), "One record per part")
			_expect(report.mass_kg <= report.cap_kg and report.endurance_s >= 180, "Rated starter")
	var a := RobotAssembly.build(RobotBlueprint.starter())
	var b := RobotAssembly.build(RobotBlueprint.starter("wedge"))
	if a != null and b != null:
		_expect(a.mass > b.mass and a.top_speed < b.top_speed, "Distinct speed and mass")
		_expect(a.center_of_mass.z < b.center_of_mass.z and a.turn_rate != b.turn_rate, "Balance and steering")
		_expect(a.weapon == &"flipper" and b.weapon == &"wedge", "Phase 1 weapons")
		print("Flipper / wedge mass: %.2f / %.2f, balance Z %.3f / %.3f, turn %.2f / %.2f" % [a.mass, b.mass, a.center_of_mass.z, b.center_of_mass.z, a.turn_rate, b.turn_rate])
	_test_geometry()
	_test_sockets()
	_test_copies()
	_test_slots()
	print("Workshop rules: %d failures" % failures)
	quit(1 if failures else 0)


func _test_geometry() -> void:
	var d := RobotBlueprint.starter()
	d.place("rail", Vector2i(5, 0))
	_reject(d, "beyond")
	d.parts.back().turns = 1
	_expect(RobotAssembly.build(d) != null, "Rotated 2x1 fits right edge")
	d.place("brace", Vector2i(5, 1))
	_reject(d, "overlaps")
	d = RobotBlueprint.starter()
	d.place("brace", Vector2i(0, 6))
	_reject(d, "disconnected")
	d = RobotBlueprint.starter()
	d.place("bulkhead", Vector2i(1, 6))
	d.place("bulkhead", Vector2i(3, 6))
	_reject(d, "Overweight")
	_expect(RobotAssembly.build(d, false) != null, "Sandbox may relax weight, not geometry")
	d.place("skin", Vector2i(1, 6))
	_expect(RobotAssembly.build(d, false) == null, "Sandbox rejects overlap")
	d = RobotBlueprint.starter()
	d.part_at(Vector2i(2, 4)).definition = "cell"
	_reject(d, "Power shortfall")
	d = RobotBlueprint.starter()
	d.part_at(Vector2i(2, 0)).turns = 2
	_reject(d, "front clearance")
	d = RobotBlueprint.starter()
	d.parts.append(d.parts.front().duplicate())
	_reject(d, "Duplicate")
	d = RobotBlueprint.starter()
	d.parts.front().group = 3
	_reject(d, "trigger")
	d = RobotBlueprint.starter()
	d.remove(d.part_at(Vector2i(0, 3)).id)
	_reject(d, "drive")


func _test_sockets() -> void:
	var d := RobotBlueprint.starter("saw")
	var base: String = d.part_at(Vector2i(2, 0)).id
	var arm: String = d.occupant(base, "pivot").id
	var report := RobotAssembly.preview(d)
	_expect(is_equal_approx(report.mass_kg, 26.91) and report.draw_w == 781, "Children counted once")
	var blades := 0
	for record in report.records:
		if record.weapon == "saw":
			blades += 1
			_expect(record.transform.origin.z < -1.3 and record.parent == arm, "Saw at arm tip")
		if record.weapon == "flame":
			_expect(record.group == 2, "Independent flame group")
	_expect(blades == 2, "Two blades")
	d.parts.reverse()
	_expect(RobotAssembly.build(d) != null, "Unordered save")
	d.attach("saw", arm, "left")
	_reject(d, "occupied")
	d.remove(d.parts.back().id)
	d.attach("fork", arm, "right")
	_reject(d, "incompatible")
	d.remove(d.parts.back().id)
	d.part(arm).parent = d.occupant(arm, "left").id
	_reject(d, "cycle")
	d.part(arm).parent = "missing"
	_reject(d, "missing parent")
	d = RobotBlueprint.starter("saw")
	d.remove(base)
	_expect(d.part(arm).is_empty() and d.parts.size() == 10, "Remove mounted subtree")
	d = RobotBlueprint.starter()
	var post := d.place("port", Vector2i(2, 6))
	d.attach("saw", post, "tip")
	_reject(d, "cannot reach")
	d = RobotBlueprint.starter()
	for x in [1, 2]:
		post = d.place("port", Vector2i(x, 6), 2)
		d.attach("saw", post, "tip")
	_reject(d, "No clearance")
	d = RobotBlueprint.starter()
	d.remove(d.part_at(Vector2i(2, 0)).id)
	base = d.place("mount", Vector2i(2, 6), 2)
	arm = d.attach("fork", base, "pivot")
	var id := d.attach("saw", arm, "left")
	report = RobotAssembly.preview(d)
	_expect(report.errors.is_empty(), "Rear-facing arm clears deck")
	for part in report.records:
		if part.id == id:
			_expect(part.transform.origin.z > 1.3 and part.transform.origin.x > 0, "Inherit parent orientation")


func _test_copies() -> void:
	var d := RobotBlueprint.starter("saw")
	var spec := RobotAssembly.build(d)
	if spec != null:
		spec.parts[0].armor = 0
		_expect(RobotAssembly.build(d).parts[0].armor > 0, "Fresh runtime condition")
	var data := d.to_dict()
	var copy := RobotBlueprint.from_dict(data)
	_expect(copy != null and copy.to_dict() == data, "Dictionary round trip")
	data.parts[0].x = 0.5
	_expect(RobotBlueprint.from_dict(data) == null and d.parts[0].x == 2, "Reject fractional coordinates")
	data = d.to_dict()
	data.parts[0].damage = 9
	_expect(RobotBlueprint.from_dict(data) == null, "Do not import runtime state")
	data = d.to_dict()
	data.version += 1
	_expect(RobotBlueprint.from_dict(data) == null, "Reject unknown version")
	_expect(RobotBlueprint.from_dict({}) == null, "Reject missing fields")


func _test_slots() -> void:
	for i in [4, 5]:
		if FileAccess.file_exists("user://workshop_%d.json" % i):
			_expect(false, "Use a fresh XDG_DATA_HOME for tests")
			return
	var a := RobotBlueprint.starter("saw")
	var b := RobotBlueprint.starter("wedge")
	_expect(BlueprintStore.save_slot(4, a) == OK and BlueprintStore.save_slot(5, b) == OK, "Save designs")
	var broken := a.copy()
	broken.place("brace", Vector2i(2, 2))
	_expect(BlueprintStore.save_slot(4, broken) != OK, "Invalid overwrite refused")
	broken = a.copy()
	broken.display_name = ""
	_expect(BlueprintStore.save_slot(4, broken) != OK, "Do not overwrite a slot with unreadable data")
	var loaded := BlueprintStore.load_slot(4)
	_expect(loaded != null and loaded.to_dict() == a.to_dict(), "Reload intact assembly")
	loaded = BlueprintStore.load_slot(5)
	_expect(loaded != null and loaded.to_dict() == b.to_dict(), "Independent slot")
	var file := FileAccess.open("user://workshop_5.json", FileAccess.WRITE)
	file.store_string("{broken")
	file.close()
	_expect(BlueprintStore.load_slot(5) == null, "Reject corrupt file")
	for i in [4, 5]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://workshop_%d.json" % i))


func _reject(d: RobotBlueprint, reason: String) -> void:
	var errors: PackedStringArray = BlueprintValidator.check(d).errors
	_expect(RobotAssembly.build(d) == null and reason in " ".join(errors), "Expected '%s', got %s" % [reason, errors])


func _expect(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
