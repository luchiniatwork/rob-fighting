extends "res://tests/career_flow.gd"
## Use real controls and a disposable XDG directory. Capture mode renders the
## office, not the two complete loaner fights used to finance the projects.


func _run() -> void:
	for number in range(1, CareerSave.SLOTS + 1):
		var store := CareerSave.new(number)
		if FileAccess.file_exists(store.path) or FileAccess.file_exists(store.mirror):
			push_error("Use a fresh XDG_DATA_HOME for career office")
			quit(1)
			return
	await _open()
	await _choose("create")
	await _choose("pagemarket")
	await _choose("kit")
	var first := host.club.store
	var old := _copies(first)
	await _choose("pageslots")
	await _screen("slot-picker")
	_check(host.view.buttons.slot1.has_focus(), "picker focuses current slot")
	_pad_tap(JOY_BUTTON_DPAD_RIGHT)
	await _wait(3)
	_check(host.view.buttons.slot2.has_focus(), "D-pad reaches the second slot")
	_pad_tap(JOY_BUTTON_A)
	await _wait(5)
	_check(host.club.store.slot == 2 and host.view.buttons.create.has_focus(), "A selects a fresh team, not another save")
	host.view.title.text = "Cinder Engineering"
	_tap(KEY_ENTER)
	await _wait(5)
	await _choose("pagesponsors")
	await _screen("negotiation")
	await _choose("counterjack")
	await _choose("signyard")
	_check(host.club.state.cash == 1075 and host.club.state.deal.performance and host.view.buttons.signrelay.disabled
		and host.club.brands() == ["jack", "yard"], "choose incentive, add backer and block conflicting publicity")
	await _screen("two-backers")
	await _choose("index1")
	await _screen("national")
	_check(host.view.buttons.signgreen.disabled, "national offer visibly locked")
	for i in 2:
		await _choose("pageloan")
		if capture:
			RenderingServer.render_loop_enabled = false
		_click(host.view.buttons.exhibit)
		await _play(false)
		if capture:
			RenderingServer.render_loop_enabled = true
	await _choose("pageworks")
	await _screen("development")
	_check(host.view.buttons.fundpatterns.disabled and host.view.buttons.index0.has_focus(), "facility requirement and keyboard focus")
	for project in ["bench", "patterns", "maker", "seals"]:
		await _choose("fund" + project)
	await _screen("staff")
	await _choose("index1")
	await _screen("factory")
	await _choose("makecore")
	_check(host.club.team().stock.size() == 1 and host.view.buttons.makedrive.disabled, "single production run")
	await _choose("pagemarket")
	await _choose("kit")
	await _choose("pageworks")
	await _choose("index1")
	await _choose("upgrade")
	await _screen("upgraded")
	_check(host.club.team().stock[0].sealed and host.view.buttons.upgrade.disabled, "paid upgrade reaches stock")
	await _choose("pageservice")
	await _screen("sealed")
	await _choose("pagescout")
	await _screen("dual-scout")
	await _choose("pagehome")
	await _screen("dual-hq")
	var second := host.club.store
	var save := _copies(second)
	await _choose("edit")
	_check(host.practice.workshop.brands == ["jack", "yard"], "both stamps authorized in editor")
	_tap(KEY_D)
	await _wait(35)
	_check(host.practice.bout.trial != null, "road test running")
	_tap(KEY_ESCAPE)
	await _wait(5)
	_check(_copies(second) == save and _copies(first) == old, "road test leaves four files unchanged")
	_click(host.practice.workshop.ui.back)
	await _wait(5)
	await _choose("pagescout")
	_click(host.view.buttons.fight)
	await _wait(5)
	var ticket := host._ticket
	host._open_slot(1)
	_check(host.club.store.slot == 2 and host.club.state.pending.id == ticket, "in-flight slot switch refused")
	save = _copies(second)
	host.free()
	await _open()
	await _screen("interrupted")
	_check(host.view.page == "slots" and _copies(second) == save, "listing multiple saves cannot forfeit")
	await _choose("slot1")
	_check(host.club.store.slot == 1 and host.club.state.cash == 40 and _copies(second) == save, "resume the other slot")
	await _choose("pageslots")
	await _choose("slot2")
	await _screen("forfeited")
	_check(host.club.interrupted and host.club.state.bouts == 1 and host.club.state.partner.played == 1
		and host.club.team().stock[0].hp == 90 and not host.club.forfeit(ticket), "only the selected slot forfeits once")
	await _choose("pagecalendar")
	await _screen("office-calendar")
	save = _copies(second)
	await _choose("pageslots")
	await _choose("slot2")
	_check(not host.club.interrupted and _copies(first) == old and _copies(second) == save, "no extra save or forfeit on reopening")
	host.free()
	print("Career office: %d failed" % failed)
	quit(1 if failed else 0)


# A mouse can hide unreachable actions. Follow only directional focus edges,
# starting at the actual focused control on each page (no Tab shortcut).
func _screen(id: String) -> void:
	await super._screen(id)
	var queue := [root.gui_get_focus_owner()]
	var seen := []
	while not queue.is_empty():
		var at: Control = queue.pop_front()
		if not at or at in seen:
			continue
		seen.append(at)
		for side in [SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM, SIDE_LEFT]:
			var next := at.find_valid_focus_neighbor(side)
			if next and next not in seen:
				queue.append(next)
	var missing := []
	for key in host.view.buttons:
		var button: Button = host.view.buttons[key]
		if not button.disabled and button not in seen:
			missing.append(key)
	_check(missing.is_empty(), id + " unreachable buttons: " + str(missing))


func _copies(store: CareerSave) -> Array:
	return [FileAccess.get_file_as_bytes(store.path), FileAccess.get_file_as_bytes(store.mirror)]
