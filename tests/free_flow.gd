extends "res://tests/combat.gd"
## Run against fresh user:// data. The same path renders on a real display
## with -- --capture. Controller events are synthetic.
const PROFILE := CareerSave.PATH
var menu: MainMenu
var capture := "--capture" in OS.get_cmdline_user_args()


func _run() -> void:
	if FileAccess.file_exists(PROFILE) or FileAccess.file_exists(CareerSave.MIRROR) \
			or FileAccess.file_exists(FreeSettings.PATH) or FileAccess.file_exists("user://workshop_1.json"):
		push_error("Use fresh XDG_DATA_HOME")
		quit(1)
		return
	menu = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(menu)
	current_scene = menu
	await _screen("home")
	_check(_node("Library").has_focus(), "boots into keyboard/pad navigation")
	var saved := await _register_team()
	var primary := FileAccess.get_file_as_string(PROFILE)
	var backup := FileAccess.get_file_as_string(CareerSave.MIRROR)
	await _settings()
	await _sandbox()
	await _exhibition()
	await _local()
	if not capture:
		await _full_knockout()
	_check(FileAccess.get_file_as_string(PROFILE) == primary and FileAccess.get_file_as_string(CareerSave.MIRROR) == backup,
		"career profile and backup bytes unchanged")
	_click(_node("Career"))
	await _wait(5)
	var career := menu.get_node("Career") as Career
	_check(career.club.state == saved, "resume the same cash, contract, standings and component condition")
	_click(career.view.buttons.exit)
	await _wait(4)
	_check(BlueprintStore.load_slot(1).to_dict() == RobotBlueprint.starter("saw").to_dict(), "no wear or changes in slot")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PROFILE))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(CareerSave.MIRROR))
	menu.free()
	print("Free flow: %d failed" % failed)
	quit(1 if failed else 0)


func _screen(id: String) -> void:
	await _wait(4)
	if capture:
		await _capture("free-" + id)


func _node(id: String) -> Button:
	return menu.desk.find_child(id, true, false)


func _click(button: Button) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = button.get_global_rect().get_center()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		root.push_input(event, true)


func _select(id: String, index: int) -> void:
	var option := _node(id) as OptionButton
	_check(not option.is_item_disabled(index), id + " choice enabled")
	option.select(index)
	option.item_selected.emit(index)


func _joy(button: JoyButton, device := 3) -> void:
	_button(device, button)
	_button(device, button, false)


func _register_team() -> Dictionary:
	_click(_node("Career"))
	await _screen("register")
	var career := menu.get_node("Career") as Career
	career.view.title.text = "Isotope Racing"
	for action in ["create", "pagesponsors", "signjack", "pagemarket", "kit", "pagescout", "fight"]:
		_click(career.view.buttons[action])
		await _wait(4)
	bout = career.bout
	await _wait(6)
	_key(KEY_W)
	await _wait(40) # Catch the nose before the lighter wedge rides over the jack.
	_tap(KEY_SPACE)
	await _wait(7)
	_key(KEY_W, false)
	if capture:
		await _capture("free-qualifier")
		RenderingServer.render_loop_enabled = false
	await _wait(670)
	if capture:
		RenderingServer.render_loop_enabled = true
	_check(bout.report.get("method") == "ko" and bout.report.winner == 0, "win a qualifier from the main menu")
	_tap(KEY_ESCAPE)
	await _screen("receipt")
	var saved := career.club.state.duplicate(true)
	_check(saved.bouts == 1 and saved.deal.met == 1 and career.club.quote().service > 0
		and career.club.team().step == 1, "isolated career has real standings, sponsorship progress and repair costs")
	_click(career.view.buttons.exit)
	await _wait(5)
	_check(_node("Career").has_focus(), "return from career restores main menu focus")
	return saved


func _settings() -> void:
	_click(_node("Settings"))
	await _screen("settings")
	_select("Camera", 1)
	_select("Audio", 0)
	var loaded := FreeSettings.new()
	_check(loaded.steady and not loaded.sound, "preferences survive reload")
	_joy(JOY_BUTTON_B)
	await _wait(3)
	_check(_node("Settings").has_focus(), "B returns to originating menu button")


func _sandbox() -> void:
	_click(_node("Library"))
	await _wait(4)
	_select("Design", 2)
	_select("Weight", 1)
	await _screen("library")
	_click(_node("Edit"))
	await _screen("sandbox")
	var host := menu.get_node("Practice") as Practice
	var editor := host.workshop
	_check(editor.unrestricted_sandbox and editor.get_blueprint().display_name == "Split Shift", "library opens no-cap sandbox")
	var cursor := editor.ui.deck.cursor
	_joy(JOY_BUTTON_DPAD_RIGHT)
	_check(editor.ui.deck.cursor.x == cursor.x + 1, "pad moves deck cursor")
	_click(editor.ui.save)
	_joy(JOY_BUTTON_Y)
	await _wait(8)
	_check(host.bout.camera.reduced_motion and not host.bout.effects.sound_enabled, "practice applies presentation settings")
	_tap(KEY_R)
	_check(host.bout.time_left == 180, "repeatable practice restores time")
	_tap(KEY_ESCAPE)
	await _wait(3)
	_check(host.bout == null and editor.ui.deck.has_focus(), "test returns to draft")
	_joy(JOY_BUTTON_B)
	await _wait(4)
	_check(menu.library.copy("slot_1").display_name == "Split Shift", "library refreshes from workshop")
	_click(_node("Practice"))
	await _wait(6)
	host = menu.get_node("Practice")
	_check(host.bout != null, "practice shortcut launches real bout")
	_tap(KEY_ESCAPE)
	await _wait(3)
	_tap(KEY_ESCAPE)
	await _wait(3)
	_tap(KEY_ESCAPE)
	await _wait(4)


func _exhibition() -> void:
	_tap(KEY_DOWN)
	_check(_node("Exhibition").has_focus(), "keyboard moves focus")
	_tap(KEY_ENTER)
	await _wait(4)
	_select("Robot0", menu.library.designs.keys().find("slot_1"))
	_select("Robot1", 0)
	_select("Skill", 0)
	_select("Venue", 1)
	_select("Hazards", 1)
	_select("Clock", 2)
	_select("Count", 1)
	await _screen("exhibition")
	_click(_node("Start"))
	await _screen("breakwater")
	bout = menu.bout
	_check(bout.managed_round and not bout.local_versus and bout.difficulty == ArenaDriver.Skill.ROOKIE, "managed exhibition with selected AI")
	_check(bout.duration_s == 60 and bout.count_s == 5 and bout.arena.plates.size() == 2 and bout.venue == FoundryArena.Venue.BREAKWATER, "rules and venue applied")
	_check(bout.fighters[0].spec.display_name == "Split Shift" and bout.fighters[1].spec.display_name == "Kickstand", "independent selections")
	bout.controls.assign([3], false)
	var time := bout.time_left
	_tap(KEY_TAB)
	_tap(KEY_R)
	_joy(JOY_BUTTON_START)
	_joy(JOY_BUTTON_BACK)
	_check(bout.time_left == time and not bout.local_versus, "managed input cannot change mode or restart")
	_key(KEY_SPACE)
	_key(KEY_W)
	await _wait(64)
	_key(KEY_W, false)
	_key(KEY_SPACE, false)
	await _screen("contact")
	bout.time_left = 0.03
	await _screen("debrief")
	_check(bout.report.method == "decision" and menu.series.rounds == 1 and not menu.desk, "finished once; wait on damage debrief")
	_check(bout.report.metrics[0].damage > 0, "player deals real damage before debrief")
	_joy(JOY_BUTTON_Y)
	await _screen("result")
	_check(menu.series.complete() and "Rematch" in _node("Next").text, "single result offers rematch")
	_tap(KEY_ENTER)
	await _wait(6)
	_check(menu.bout.time_left > 59 and menu.series.rounds == 0 and menu.series.wins == [0, 0], "fresh rematch")
	_tap(KEY_ESCAPE)
	await _wait(4)
	_check(menu.series == null and menu.bout == null and _node("Start") != null, "early exit discards fixture, no result")
	_select("Tactic", 1)
	_select("Venue", 2)
	_select("Hazards", 3)
	_select("Robot0", menu.library.designs.keys().find("hammer"))
	_select("Robot1", menu.library.designs.keys().find("lifter"))
	await _screen("yard-setup")
	_click(_node("Start"))
	await _screen("switchyard")
	_check(menu.bout._ai.tactic == ArenaDriver.Tactic.FLANK, "exhibition can select rival driving style")
	_check(menu.bout.arena.devices.size() == 6 and menu.bout.venue == FoundryArena.Venue.SWITCHYARD,
		"Free Mode can combine side drums with floor rams")
	_tap(KEY_ESCAPE)
	await _wait(4)
	_click(_node("Back"))
	await _wait(4)


func _local() -> void:
	_joy(JOY_BUTTON_DPAD_DOWN)
	_check(_node("Local").has_focus(), "pad moves focus")
	_joy(JOY_BUTTON_A)
	await _screen("local")
	_check((_node("Venue") as OptionButton).selected == 0, "local choices isolated from exhibition")
	_joy(JOY_BUTTON_A)
	await _wait(3)
	var popup := (_node("Robot0") as OptionButton).get_popup()
	_check(popup.visible and popup.get_focused_item() == 0, "pad opens build selector")
	# PopupMenu samples joypad navigation on idle frames.
	await process_frame
	_button(3, JOY_BUTTON_DPAD_DOWN)
	await _wait(4)
	_button(3, JOY_BUTTON_DPAD_DOWN, false)
	await _wait(3)
	_joy(JOY_BUTTON_A)
	await _wait(3)
	_check((_node("Robot0") as OptionButton).selected == 1, "pad selects build in popup")
	_select("Robot1", menu.library.designs.keys().find("slot_1"))
	_select("Format", 1)
	for i in 2:
		_joy(JOY_BUTTON_DPAD_RIGHT)
	for i in 5:
		_joy(JOY_BUTTON_DPAD_DOWN)
	_check(_node("Start").has_focus(), "pad can navigate setup to Start")
	_joy(JOY_BUTTON_A)
	await _wait(10)
	bout = menu.bout
	_check(bout.local_versus and bout.fighters[0].spec.weapon == &"wedge" and bout.fighters[1].spec.display_name == "Split Shift", "local fixture lineup")
	bout.controls.assign([3, 7], true)
	_pad(3, JOY_AXIS_LEFT_Y, -1.0)
	_button(7, JOY_BUTTON_X)
	await _wait(7)
	_check(bout.fighters[0].command.throttle > 0.9 and not bout.fighters[0].command.secondary and bout.fighters[1].command.secondary and bout.fighters[1].command.throttle == 0.0, "pad isolation in local bout")
	_pad(3, JOY_AXIS_LEFT_Y, 0)
	_button(7, JOY_BUTTON_X, false)
	await _outcome(-1)
	_check(menu.series.wins == [0, 0] and not menu.series.complete(), "draw advances neither side")
	for winner in [0, 1, 1]:
		_joy(JOY_BUTTON_A)
		await _wait(10)
		await _outcome(winner)
	await _screen("series")
	_check(menu.series.complete() and menu.series.wins == [1, 2] and menu.series.rounds == 4, "first to two after drawn round")
	_click(_node("Next"))
	await _wait(4)
	_check(menu.series.rounds == 0 and menu.series.wins == [0, 0], "new series resets totals")
	_tap(KEY_ESCAPE)
	await _wait(4)
	_select("Format", 2)
	_click(_node("Start"))
	await _wait(8)
	for win in 3:
		if win:
			_click(_node("Next"))
			await _wait(8)
		await _outcome(0)
		_check(menu.series.complete() == (win == 2), "first to three after %d wins" % (win + 1))
	_click(_node("Menu"))
	await _wait(4)
	_check(_node("Local").has_focus() and not menu.series, "back to main menu")
	var controls := CombatInput.new()
	controls.resume([3, 7], true, [7, 3])
	_check(controls.pads == [7, 3], "series keeps pad ownership after enumeration order changes")


func _full_knockout() -> void:
	# No clock, pose or score manipulation. Drive from spawn to a real KO.
	_tap(KEY_ENTER)
	await _wait(4)
	_select("Robot0", 0)
	_select("Robot1", 1)
	_select("Format", 0)
	_select("Count", 1)
	_click(_node("Start"))
	bout = menu.bout
	await _strike()
	await _wait(320)
	_check(bout.report.get("method") == "ko" and bout.report.winner == 0, "flipper wins complete game from the menu")
	_tap(KEY_ESCAPE)
	await _wait(4)
	_check(menu.series.complete() and menu.series.wins == [1, 0], "single KO recorded once")
	_click(_node("Next"))
	await _wait(10)
	await _outcome(-1)
	_check(menu.series.complete() and menu.series.wins == [0, 0] and "Rematch" in _node("Next").text, "single draw offers fresh rematch")
	_click(_node("Menu"))
	await _wait(4)


func _outcome(winner: int) -> void:
	bout = menu.bout
	for slot in 2:
		if slot != winner:
			_invert(bout.fighters[slot])
	await _wait(6)
	for slot in 2:
		if slot != winner:
			bout.immobilized[slot] = bout.count_s - 0.03
	await _wait(5)
	_check(bout.report.get("winner", -2) == winner, "physical knockout winner %d" % winner)
	_tap(KEY_ESCAPE)
	await _wait(5)
