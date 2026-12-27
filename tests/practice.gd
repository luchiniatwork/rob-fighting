extends "res://tests/combat.gd"
## Use a temporary XDG_DATA_HOME. Exercise the editor-to-fight boundary, not a mock arena.
const PRACTICE := preload("res://core/practice.tscn")
var host: Practice
var capture := "--capture" in OS.get_cmdline_user_args()


func _run() -> void:
	if FileAccess.file_exists("user://workshop_1.json"):
		push_error("Use a fresh XDG_DATA_HOME for practice tests")
		quit(1)
		return
	host = PRACTICE.instantiate()
	root.add_child(host)
	current_scene = host
	await _wait(4)
	if capture:
		await _capture("workshop")
	var flipper := await _drive_build(1)
	var wedge := await _drive_build(2)
	print("Measured reverse speeds: %.2f / %.2f m/s" % [flipper, wedge])
	_check(wedge > flipper + 0.5, "sprint wedge outpaces the armored flipper")
	await _launch()
	await _armed_build()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://workshop_1.json"))
	host.free()
	print("Practice: %d failed" % failed)
	quit(1 if failed else 0)


func _click(button: Button) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = button.get_global_rect().get_center()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		root.push_input(event, true)


func _drive_build(preset: int) -> float:
	var editor := host.workshop
	editor.ui.preset.item_selected.emit(preset)
	var before := editor.get_blueprint().to_dict()
	_click(editor.ui.save)
	editor.ui.preset.item_selected.emit(RobotBlueprint.PRESETS.size() + 1)
	_click(editor.ui.load_build)
	_check(editor.get_blueprint().to_dict() == before, "restored saved design")
	_click(editor.ui.test)
	bout = host.bout
	if not bout:
		_check(false, "Test arena launches a bout")
		return 0.0
	_tap(KEY_TAB)
	await _wait(10)
	var bot := bout.fighters[0]
	var expected := RobotAssembly.build(editor.get_blueprint())
	_check(not editor.visible and bot.mobile and bout.local_versus, "only the test match handles controls")
	_check(is_equal_approx(bot.mass, expected.mass) and bot.center_of_mass.is_equal_approx(expected.center_of_mass), "workshop balance reaches physics")
	var model := bot.find_child("Build", true, false) as RobotVisuals
	_check(model != null and model.by_id.size() == expected.parts.size(), "arena displays every placed component")
	for fighter in bout.fighters:
		var build := fighter.find_child("Build", true, false) as RobotVisuals
		var roots := fighter.spec.parts.filter(func(part: Dictionary) -> bool: return part.parent == "")
		_check(build.get_child_count() == roots.size() and build.get_children().all(
			func(node: Node) -> bool: return build.by_id.get(node.name) == node),
			"only placed roots render on each fighter, without a deck under empty cells")
	if capture and preset == 1:
		await _capture("practice")
	_key(KEY_S)
	await _wait(52)
	var speed := -bot.linear_velocity.x
	_key(KEY_S, false)
	_tap(KEY_ESCAPE)
	await _wait(3)
	_check(not host.bout and editor.visible and editor.ui.deck.has_focus(), "return to the active editor")
	_check(editor.get_blueprint().to_dict() == before and BlueprintStore.load_slot(1).to_dict() == before,
		"practice changes neither the draft nor the saved machine")
	return speed


func _launch() -> void:
	host.workshop.ui.preset.item_selected.emit(1)
	_click(host.workshop.ui.test)
	bout = host.bout
	_tap(KEY_TAB)
	await _strike()
	_check(not bout.fighters[1].mobile and bout.fighters[1].position.y > 1.0, "assembled flipper launches assembled wedge")
	if capture:
		await _capture("practice-strike")
	_tap(KEY_ESCAPE)
	await _wait(3)


func _armed_build() -> void:
	var editor := host.workshop
	editor.ui.preset.item_selected.emit(3)
	var before := editor.get_blueprint().to_dict()
	_click(editor.ui.save)
	_click(editor.ui.test)
	bout = host.bout
	_key(KEY_SPACE)
	await _wait(24)
	_key(KEY_E)
	await _wait(37)
	if capture:
		await _capture("practice-tools")
	await _wait(35)
	_key(KEY_E, false)
	_key(KEY_SPACE, false)
	bout.time_left = 0.03
	await _wait(4)
	_check(bout.report.metrics[0].weapon_hits > 0 and bout.report.metrics[0].damage > 0.0,
		"Split Shift attacks an approaching CPU in the workshop's real Test arena")
	_tap(KEY_ESCAPE)
	await _wait(3)
	_check(editor.visible and editor.get_blueprint().to_dict() == before and BlueprintStore.load_slot(1).to_dict() == before,
		"exiting a damaging bout preserves both draft and saved slot")
