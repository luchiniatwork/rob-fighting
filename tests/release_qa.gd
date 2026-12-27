extends "res://tests/free_flow.gd"
## A real qualifier won while the autosave is unavailable. Run only with a
## fresh XDG_DATA_HOME: the test deliberately truncates its own primary save.


func _run() -> void:
	for path in [PROFILE, CareerSave.MIRROR, PROFILE + ".tmp", CareerSave.MIRROR + ".tmp"]:
		if FileAccess.file_exists(path) or DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(path)):
			push_error("Use a fresh XDG_DATA_HOME for release QA")
			quit(1)
			return
	menu = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(menu)
	current_scene = menu
	await _wait(5)
	await _win_and_recover()
	menu.free()
	print("Release QA: %d failed" % failed)
	quit(1 if failed else 0)


func _open_career() -> Career:
	_click(_node("Career"))
	await _wait(5)
	return menu.get_node("Career") as Career


func _win_and_recover() -> void:
	var host := await _open_career()
	for action in ["create", "pagesponsors", "signjack", "pagemarket", "kit", "pagescout"]:
		_click(host.view.buttons[action])
		await _wait(5)
	var cash: int = host.club.state.cash
	_click(host.view.buttons.fight)
	bout = host.bout
	var registration := host.club.state.duplicate(true)
	var temp := ProjectSettings.globalize_path(PROFILE + ".tmp")
	if DirAccess.make_dir_absolute(temp) != OK:
		_check(false, "block the primary save after registration")
		return
	await _wait(10)
	_key(KEY_W)
	await _wait(40) # Catch the nose before the lighter wedge rides over the jack.
	_tap(KEY_SPACE)
	await _wait(7)
	_key(KEY_W, false)
	await _wait(670)
	_check(bout.report.get("method") == "ko" and bout.report.get("winner") == 0, "win by a timed flipper launch")
	_tap(KEY_ESCAPE)
	await _wait(5)
	_check(host._retry != null and host._retry.buttons.retry.has_focus(), "retry focused after failed settlement")
	_check(host.club.state == registration and _mirrored(registration), "no partial payout; both saves still registered")
	_check(DirAccess.remove_absolute(temp) == OK, "unblock save")
	if failed:
		return
	_tap(KEY_ENTER)
	await _wait(5)
	var won := host.club.state.duplicate(true)
	_check(host.bout == null and host.view.page == "debrief" and host.club.idle() and won.bouts == 1
		and won.cash == cash + 180 + 85 and won.deal.met == 1 and won.teams.antweight.step == 1
		and won.revision == registration.revision + 1 and _mirrored(won), "retry pays one win and sponsor fee")
	if failed:
		return
	_click(host.view.buttons.exit)
	await _wait(5)
	_check(menu.desk != null and _node("Career").has_focus(), "return to Career button before recovery")
	if failed:
		return
	var file := FileAccess.open(PROFILE, FileAccess.WRITE)
	if not file or not file.store_string("{torn"):
		_check(false, "simulate a torn primary save")
		return
	file.close()
	host = await _open_career()
	_check(host.club.state == won and not host.club.interrupted and FileAccess.get_file_as_string(PROFILE) == "{torn",
		"backup resumes the win without another settlement or a write on load")
	if failed:
		return
	var bill: int = host.club.quote().service
	_click(host.view.buttons.pageservice)
	await _wait(5)
	_click(host.view.buttons.repair_all)
	await _wait(5)
	_check(bill > 0 and host.club.quote().service == 0 and host.club.state.cash == won.cash - bill
		and host.club.state.bouts == 1 and _mirrored(host.club.state), "paid repairs restore both copies")
	await _workshop_navigation(host)


func _workshop_navigation(host: Career) -> void:
	_click(host.view.buttons.pagehome)
	await _wait(4)
	_click(host.view.buttons.edit)
	await _wait(5)
	var ui := host.practice.workshop.ui
	for i in 3:
		_joy(JOY_BUTTON_DPAD_UP)
		await _wait(4)
	_check(ui.deck.cursor.y == 0 and not ui.deck.has_focus(), "D-pad leaves the deck at its top edge")
	_joy(JOY_BUTTON_LEFT_SHOULDER)
	await _wait(4)
	_check(ui.back.has_focus(), "LB focuses Save plan")
	_joy(JOY_BUTTON_DPAD_RIGHT)
	await _wait(4)
	_check(ui.preset.has_focus(), "New build is reachable from Save plan")
	_joy(JOY_BUTTON_DPAD_RIGHT)
	await _wait(4)
	_check(ui.test.has_focus(), "Test arena is reachable from New build")
	if not ui.test.has_focus():
		return
	_joy(JOY_BUTTON_DPAD_LEFT)
	await _wait(4)
	_check(ui.preset.has_focus(), "return from Test arena to the preset picker")
	_joy(JOY_BUTTON_A)
	await _wait(4)
	_check(ui.preset.get_popup().visible, "pad opens the career build picker")
	_joy(JOY_BUTTON_B)
	await _wait(4)
	_joy(JOY_BUTTON_DPAD_LEFT)
	await _wait(4)
	_check(ui.back.has_focus(), "picker returns to Save plan")
	_joy(JOY_BUTTON_DPAD_RIGHT)
	_joy(JOY_BUTTON_DPAD_RIGHT)
	await _wait(4)
	_joy(JOY_BUTTON_A)
	await _wait(5)
	_check(host.practice.bout != null, "pad enters career practice without saving or spending")
	if host.practice.bout:
		_tap(KEY_ESCAPE)
		await _wait(4)
		_check(ui.deck.has_focus(), "leaving practice returns to the deck")


func _mirrored(state: Dictionary) -> bool:
	var raw := FileAccess.get_file_as_string(PROFILE)
	return raw == FileAccess.get_file_as_string(CareerSave.MIRROR) and CareerSave.decode(raw) == state
