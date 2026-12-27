extends "res://tests/combat.gd"
## Actual pointer, keyboard and simulated pad events, including a full official
## knockout. On a software display append -- --capture for PNGs in user://.
const CAREER := preload("res://career/career.tscn")
var host: Career
var capture := "--capture" in OS.get_cmdline_user_args()


func _run() -> void:
	if FileAccess.file_exists(CareerSave.PATH) or FileAccess.file_exists(CareerSave.MIRROR) \
			or FileAccess.file_exists("user://workshop_1.json"):
		push_error("Use a fresh XDG_DATA_HOME for career flow tests")
		quit(1)
		return
	var library := RobotBlueprint.starter("saw")
	_check(BlueprintStore.save_slot(1, library) == OK, "seed an isolated sandbox slot")
	await _open()
	await _screen("registration")
	host.view.title.text = "Nine Volt"
	_tap(KEY_ENTER)
	await _wait(4)
	_check(host.club.state.name == "Nine Volt", "register named team from keyboard")
	await _screen("team-hq")
	await _builder()
	_check(BlueprintStore.load_slot(1).to_dict() == library.to_dict(), "no library writes from career")
	await _choose("pagemarket")
	await _screen("supply")
	await _choose("kit")
	await _choose("index4")
	await _choose("buyskin")
	await _choose("index0")
	await _choose("buybrace")
	_check(host.club.state.cash == 0, "purchased a complete build and spent the last dollar")
	await _choose("pageloan")
	await _screen("loan")
	_click(host.view.buttons.exhibit)
	await _play(false)
	_check(host.club.state.cash == CareerTeam.LOAN_FEE and host.club.state.bouts == 0 and host.club.quote().service == 0,
		"bankrupt team recovered via a real loaner fight without record or wear")
	await _choose("pagesponsors")
	await _screen("sponsors")
	await _choose("signjack")
	await _screen("signed")
	_pad_tap(JOY_BUTTON_B)
	await _wait(4)
	_check(host.view.page == "home" and host.view.buttons.pagesponsors.has_focus(), "pad back returns to HQ with focus")
	_pad_tap(JOY_BUTTON_DPAD_DOWN)
	await _wait(2)
	_check(host.view.buttons.pagemarket.has_focus(), "D-pad moves between areas")
	_pad_tap(JOY_BUTTON_A)
	await _wait(4)
	_check(host.view.page == "market", "simulated pad selects focused destination")
	await _choose("pagescout")
	await _screen("scout")
	_click(host.view.buttons.fight)
	await _play(true)
	_check(host.view.page == "debrief" and host.club.state.last.fee == 85 and host.club.state.bouts == 1,
		"official purse, sponsor bonus and transition settled once")
	await _screen("debrief")
	var saved := host.club.state.duplicate(true)
	host.free()
	await _open()
	_check(host.club.state == saved and host.club.team().step == 1, "reopen scene resumes team, wear, targets and calendar")
	await _choose("pagecalendar")
	await _screen("calendar")
	await _choose("pagehangar")
	await _screen("hangar")
	await _choose("pageservice")
	await _screen("service")
	await _choose("index1")
	await _choose("repair_all")
	_check(host.club.quote().service == 0 and host.club.state.cash < saved.cash, "paid service restores plan")
	await _choose("pagescout")
	_click(host.view.buttons.fight)
	await _wait(10)
	host.bout.controls.assign([7], false)
	# Make a temporary file impossible to open for writing. A failed
	# settlement must retain its registration and allow a single retry.
	var temp := ProjectSettings.globalize_path(CareerSave.PATH + ".tmp")
	_check(DirAccess.make_dir_absolute(temp) == OK, "simulate unavailable save location")
	_pad_tap(JOY_BUTTON_Y)
	await _wait(4)
	_check(paused and host.prompt and host.prompt.ui.buttons.resume.has_focus(), "official exit pauses with resume focused")
	_pad_tap(JOY_BUTTON_DPAD_DOWN)
	_pad_tap(JOY_BUTTON_A)
	await _wait(4)
	_check(host._retry and not paused and host.bout != null and not host.club.idle() and host.club.state.bouts == 1, "failed write keeps registration and rolls back")
	DirAccess.remove_absolute(temp)
	_tap(KEY_ENTER)
	await _wait(4)
	_check(not host.bout and host.club.state.last.prize == 0 and host.club.team().league == [1] \
		and host.club.team().stock[0].hp == 90, "abandon via Y: recorded loss, penalty wear, no payment")
	await _screen("forfeit")
	await _choose("pagescout")
	_click(host.view.buttons.fight)
	await _wait(4)
	_check(host.bout.fighters[0].condition.modules.p1.remaining == 27.0, "persistent wear reduces actual armor on next entry")
	host.free()
	await _open()
	_check(host.view.page == "debrief" and host.club.team().league == [1, 1] and host.club.state.bouts == 3 \
		and host.club.state.cooldown.jack == 2, "interrupted official match forfeits on reload and sponsor walks")
	_tap(KEY_ESCAPE)
	await _wait(3)
	_tap(KEY_ESCAPE)
	_check(exits == 1, "Esc returns to HQ, then signals the main menu once")
	host.free()
	print("Career gameplay: %d failed" % failed)
	quit(1 if failed else 0)


func _open() -> void:
	host = CAREER.instantiate()
	host.exit_requested.connect(func() -> void: exits += 1)
	root.add_child(host)
	current_scene = host
	await _wait(5)


func _screen(id: String) -> void:
	await _wait(3)
	var viewport := root.get_visible_rect().grow(1.0)
	var fits := true
	for control in host.view.find_children("*", "Control", true, false):
		if control.is_visible_in_tree() and control.get_viewport() == root and not viewport.encloses(control.get_global_rect()):
			print(id, " overflow: ", control, " ", control.get_global_rect(), " within ", viewport)
			fits = false
	_check(fits, id + " controls fit viewport")
	if capture:
		await _capture("career-" + id)


func _pad_tap(code: JoyButton) -> void:
	_button(7, code)
	_button(7, code, false)


func _click(control: Control) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = control.get_global_rect().get_center()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)


func _choose(key: String) -> void:
	var target: Button = host.view.buttons.get(key)
	if not target or target.disabled:
		_check(false, "missing or disabled control: " + key)
		return
	_click(target)
	await _wait(5)


func _builder() -> void:
	var funds: int = host.club.state.cash
	await _choose("edit")
	var ui := host.practice.workshop.ui
	_check(not ui.slot.visible and not ui.save.visible and not ui.load_build.visible and ui.division.disabled,
		"editor isolates shared library and division selector")
	_pad_tap(JOY_BUTTON_B)
	_check(ui.inspect.has_focus(), "pad leaves deck for tool palette")
	_pad_tap(JOY_BUTTON_A)
	await _wait(2)
	_check(ui.deck.has_focus(), "pad activates palette control")
	_click(ui.palette.fin)
	for i in 4:
		_tap(KEY_DOWN)
	_tap(KEY_ENTER)
	await _wait(4)
	_check(host.practice.workshop.get_blueprint().parts.size() == 9, "fit a team fin on the production deck")
	if capture:
		await _capture("career-workshop")
	_click(ui.test)
	await _wait(4)
	_key(KEY_W)
	await _wait(32)
	_key(KEY_W, false)
	_check(host.practice.bout.fighters[0].position.x > -3.0, "drive the edited draft before buying")
	_tap(KEY_ESCAPE)
	await _wait(4)
	_click(ui.back)
	await _wait(5)
	_check(host.club.plan().parts.size() == 9 and host.club.state.cash == funds and host.club.team().stock.is_empty(),
		"test bench saves the plan only; risk-free wear and funds")
	await _choose("edit")
	for i in 4:
		_pad_tap(JOY_BUTTON_DPAD_DOWN)
	_pad_tap(JOY_BUTTON_X)
	_pad_tap(JOY_BUTTON_Y)
	await _wait(5)
	_check(host.club.plan().parts.size() == 8, "pad grid movement, remove and save")


func _play(official: bool) -> void:
	bout = host.bout
	var entrant := bout.fighters[0]
	await _wait(10)
	_tap(KEY_R)
	_tap(KEY_TAB)
	_check(is_instance_valid(entrant) and bout.managed_round and not bout.local_versus, "managed combat rejects resets and player swaps")
	_key(KEY_W)
	await _wait(40) # Catch the nose before the lighter wedge rides over the jack.
	_tap(KEY_SPACE)
	await _wait(7)
	_key(KEY_W, false)
	await _wait(20)
	if capture and official:
		await _capture("career-launch")
	# No timeout edits, teleports or result calls. Play the entire count.
	await _wait(650)
	_check(bout.report.get("method") == "ko" and bout.report.get("winner") == 0, "player's timed launch wins by genuine KO")
	if capture and official:
		await _capture("career-result")
	var committed := host.club.state.duplicate(true)
	if not bout.report.is_empty():
		bout.finished.emit(bout.report.duplicate(true))
	_tap(KEY_ESCAPE)
	await _wait(5)
	_check(not host.bout and host.club.state == committed, "exit from result and duplicate signal cannot pay again")
