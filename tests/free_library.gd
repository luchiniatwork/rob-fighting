extends SceneTree

var failures := 0
var tests := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if FileAccess.file_exists("user://workshop_1.json") or FileAccess.file_exists(FreeSettings.PATH):
		push_error("Use a fresh XDG_DATA_HOME")
		quit(1)
		return
	var deck: Workshop = load("res://workshop/workshop.tscn").instantiate()
	deck.unrestricted_sandbox = true
	root.add_child(deck)
	deck.test_requested.connect(func(_spec: RobotSpec): tests += 1)
	for x in [1, 3]:
		deck.ui.palette.bulkhead.pressed.emit()
		deck.ui.deck.picked.emit(Vector2i(x, 6), "", false)
	var heavy := deck.get_blueprint()
	_check(RobotAssembly.build(heavy) == null and not deck.ui.test.disabled, "sandbox releases mass only")
	deck.ui.test.pressed.emit()
	deck.ui.save.pressed.emit()
	_check(tests == 1 and BlueprintStore.load_slot(1) == null, "test and store a sandbox-only machine")
	var library := FreeLibrary.new()
	_check(library.copy("slot_1") == null and "No cap" in library.label("slot_1"), "don't offer it as a legal entry")
	var copy := library.copy("slot_1", true)
	_check(copy != null and copy.to_dict() == heavy.to_dict(), "unrestricted slot round trip")
	if copy:
		copy.parts.clear()
		_check(library.copy("slot_1", true).parts.size() == heavy.parts.size(), "snapshot is independent")
	deck.ui.preset.item_selected.emit(2)
	deck.ui.load_build.pressed.emit()
	_check(deck.get_blueprint().to_dict() == heavy.to_dict(), "load overweight via workshop")
	var broken := heavy.copy()
	broken.place("brace", Vector2i(1, 6))
	deck.set_blueprint(broken)
	_check(deck.ui.test.disabled and deck.ui.save.disabled, "no overlap in sandbox")
	broken = heavy.copy()
	broken.part_at(Vector2i(2, 4)).definition = "cell"
	deck.set_blueprint(broken)
	_check(deck.ui.test.disabled and deck.ui.save.disabled, "no power deficit in sandbox")
	deck.free()
	deck = load("res://workshop/workshop.tscn").instantiate()
	root.add_child(deck)
	var legal := deck.get_blueprint().to_dict()
	deck.ui.load_build.pressed.emit()
	_check(deck.get_blueprint().to_dict() == legal and "Overweight" in deck.ui.message.text, "restricted load preserves draft")
	deck.ui.save.pressed.emit()
	_check(BlueprintStore.load_slot(1, false).to_dict() == heavy.to_dict(), "restricted save cannot erase no-cap slot")
	deck.set_blueprint(heavy)
	_check(deck.ui.test.disabled and deck.ui.save.disabled, "workshop defaults remain strict")
	deck.free()
	var menu: MainMenu = load("res://core/main_menu.tscn").instantiate()
	root.add_child(menu)
	var open := menu.desk.find_child("Library", true, false) as Button
	open.pressed.emit()
	var designs := menu.desk.find_child("Design", true, false) as OptionButton
	var slot := menu.library.designs.keys().find("slot_1")
	designs.select(slot)
	designs.item_selected.emit(slot)
	var cap := menu.desk.find_child("Weight", true, false) as OptionButton
	_check(cap.selected == 1 and cap.is_item_disabled(0), "overweight selection requires no cap")
	menu.desk.back.call()
	var local := menu.desk.find_child("Local", true, false) as Button
	local.pressed.emit()
	for side in 2:
		var options := menu.desk.find_child("Robot%d" % side, true, false) as OptionButton
		_check(options.is_item_disabled(slot), "can't enter a sandbox-only robot for P%d" % (side + 1))
	menu.free()
	for bad in ['{', '{"version":"1","steady":true,"sound":false}', '{"version":1,"steady":"yes","sound":false}',
			'{"version":1.5,"steady":true,"sound":false,"high_quality":true}',
			'{"version":99,"steady":true,"sound":false,"high_quality":true}']:
		var file := FileAccess.open(FreeSettings.PATH, FileAccess.WRITE)
		file.store_string(bad)
		file.close()
		var preferences := FreeSettings.new()
		_check(not preferences.steady and preferences.sound and not preferences.high_quality, "malformed settings leave defaults intact")
	for version in [1, 2]:
		var file := FileAccess.open(FreeSettings.PATH, FileAccess.WRITE)
		var old := JSON.stringify({"version": version, "steady": true, "sound": true,
			"quiet": true, "markers": false, "high_quality": "yes"})
		file.store_string(old)
		file.close()
		var preferences := FreeSettings.new()
		_check(not preferences.high_quality and preferences.steady and preferences.quiet and not preferences.markers,
			"v1 or invalid quality defaults to Low without resetting other preferences")
		_check(FileAccess.get_file_as_string(FreeSettings.PATH) == old, "no settings rewrite on load")
		preferences.high_quality = true
		_check(preferences.save() and FreeSettings.new().high_quality, "migrate to High on save")
		preferences.high_quality = false
		_check(preferences.save() and not FreeSettings.new().high_quality, "return to Low on save")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(FreeSettings.PATH))
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://workshop_1.json"))
	print("Free library: %d failures" % failures)
	quit(1 if failures else 0)


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
