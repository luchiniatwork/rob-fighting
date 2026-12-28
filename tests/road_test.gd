extends "res://tests/combat.gd"
## The headless pass measures full charge to depletion, not just a projection.
## The rendered pass captures the short sample, not ten minutes of wall load.
var capture := "--capture" in OS.get_cmdline_user_args()
var host: Practice
var editor: Workshop


func _run() -> void:
	for i in [1, 2]:
		if FileAccess.file_exists("user://workshop_%d.json" % i):
			push_error("Use a fresh XDG_DATA_HOME for road tests")
			quit(1)
			return
	host = load("res://core/practice.tscn").instantiate()
	root.add_child(host)
	current_scene = host
	editor = host.workshop
	await _wait(5)
	var ui := editor.ui
	_tap(KEY_T)
	await _wait(3)
	_check(ui.config.fields.outline.has_focus(), "T opens setup with visible outline focus")
	_choose("outline", "kite")
	_check(editor.get_blueprint().outline == "open" and "outline" in ui.message.text, "refuse clipping an installed flipper")
	_choose("scope", "p5")
	_choose("gear", "tall")
	_check(editor.get_blueprint().tuning == {"p5": {"gear": "tall", "tyre": "stock"}}, "change a single motor by stable ID")
	_choose("scope", "")
	_choose("gear", "tall")
	await _wait(3)
	_check(ui.config.fields.gear.has_focus() and root.get_visible_rect().encloses(ui.config.get_global_rect()), "gear control retains focus after the rebuild")
	if capture:
		await _capture("setup")
	_click(ui.save)
	ui.slot.select(1)
	_choose("gear", "short")
	_click(ui.save)
	var slow := BlueprintStore.load_slot(2)
	var fast := BlueprintStore.load_slot(1)
	_check(slow != null and fast != null and slow.tuning != fast.tuning and slow.parts == fast.parts,
		"save and reload two otherwise identical designs")
	_tap(KEY_ESCAPE)
	await _wait(3)
	var tall := await _run_slot(1)
	var short := await _run_slot(2)
	_check(short.accel > tall.accel + 3 and short.turn > tall.turn + 0.6 and short.force > tall.force + 80,
		"lower gearing increases launch acceleration, yaw and stalled push")
	_check(short.stall_pct > 90 and tall.stall_pct > 90 and short.watts > tall.watts + 30,
		"both drives stall and the short gear draws more under load")
	if not capture:
		_check(short.runtime + 65 < tall.runtime, "full packs last longer with the tall gear")
		var slide := slow.copy()
		for settings: Dictionary in slide.tuning.values():
			settings.tyre = "slick"
		editor.set_blueprint(slide)
		var slick := await _measure(false)
		_check(slick.accel < short.accel - 2 and slick.force < short.force - 50 and slick.watts < short.watts,
			"low rolling resistance trades traction and wall draw for speed")
		var armored := slow.copy()
		for part in armored.parts:
			if part.definition == "plate":
				part.definition = "steel_heavy"
		editor.set_blueprint(armored)
		var heavy := await _measure(false)
		_check(heavy.accel < short.accel and heavy.turn < short.turn and heavy.force > 350, "thicker flanks slow launch and turning, not rated thrust")
		editor.set_blueprint(slow)
		var repeat := await _measure(false)
		_check(absf(repeat.accel - short.accel) < 0.03 and absf(repeat.turn - short.turn) < 0.03 and absf(repeat.watts - short.watts) < 1.0,
			"repeat test agrees after changing tyres and armor")
	for i in [1, 2]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://workshop_%d.json" % i))
	host.free()
	print("Road test: %d failed" % failed)
	quit(1 if failed else 0)


func _choose(field: String, value: String) -> void:
	var option := editor.ui.config.fields[field]
	for i in option.item_count:
		if option.get_item_metadata(i) == value:
			option.select(i)
			option.item_selected.emit(i)
			return
	_check(false, "missing %s option: %s" % [field, value])


func _click(button: Button) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = button.get_global_rect().get_center()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		root.push_input(event, true)


func _run_slot(slot: int) -> Dictionary:
	editor.ui.slot.select(slot - 1)
	_click(editor.ui.load_build)
	await _wait(3)
	var before := editor.get_blueprint().to_dict()
	var reading := await _measure(not capture)
	_check(before == BlueprintStore.load_slot(slot).to_dict() and before == editor.get_blueprint().to_dict(),
		"no damage to draft or slot after the run")
	return reading


func _measure(drain: bool) -> Dictionary:
	var before := host.previous_trial.duplicate()
	_click(editor.ui.trial)
	bout = host.bout
	var trial := bout.trial
	_check(trial.previous == before, "retain previous sample for side-by-side comparison")
	if before.is_empty():
		await _wait(25)
		_tap(KEY_R)
		_tap(KEY_TAB)
		_check(trial.turning and trial.elapsed == 0 and not bout.local_versus, "repeat resets trial, mode switch cannot replace it")
	_key(KEY_W)
	_key(KEY_SPACE)
	await _wait(460)
	var body := bout.fighters[0]
	_check(body.command.throttle < 0 and not body.command.primary and trial.measured.has("projected") and not trial.measured.has("runtime"),
		"fixed reverse command and idle tools; quick estimate is not time to empty")
	_key(KEY_W, false)
	_key(KEY_SPACE, false)
	if capture and not before.is_empty():
		await _capture("road-test")
	if drain:
		while not trial.done and trial.elapsed < 720.0:
			await physics_frame
		_check(trial.done and body.condition.energy_wh == 0 and body.condition.power == 0 and bout.report.is_empty(),
			"actual full charge to depletion, no match result")
		# A steady-load estimate differs from a real run with launch, yaw
		# and intermittent wall contact. Require exact energy accounting.
		_check(absf(trial.measured.get("energy_wh", 0) - body.condition.capacity_wh) < 0.001,
			"integrated actual power accounts for the entire charge")
		_check(absf(trial.measured.get("runtime", 0) / trial.predicted.runtime - 1.0) < 0.02,
			"steady stall prediction within 2% of variable-contact runtime")
		_check(absf(trial.measured.mean_w * trial.measured.runtime - 52.0 * 3600) < 0.01,
			"elapsed time at run mean power equals 52 Wh")
	print("ROAD ", editor.get_blueprint().tuning, " mass=", body.mass, " predicted=", trial.predicted, " measured=", trial.measured)
	_tap(KEY_ESCAPE)
	await _wait(4)
	_check(host.bout == null and editor.ui.deck.has_focus(), "escape restores the editor and deck focus")
	return trial.measured
