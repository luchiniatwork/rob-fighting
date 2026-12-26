extends "res://tests/career_flow.gd"
## A longer gameplay check: reach each title through the same match and editor
## as the player. No forged result signals, shortened rounds or physics edits.


func _run() -> void:
	if FileAccess.file_exists(CareerSave.PATH) or FileAccess.file_exists(CareerSave.MIRROR):
		push_error("Use a fresh XDG_DATA_HOME for career campaign tests")
		quit(1)
		return
	await _open()
	await _choose("create")
	await _choose("pagesponsors")
	await _choose("signjack")
	await _choose("pagemarket")
	await _choose("kit")
	await _season()
	if not failed:
		await _choose("pagehangar")
		await _screen("promotion")
		await _choose("switchbeetleweight")
		await _choose("pagesponsors")
		await _screen("cross-class-deals")
		await _choose("signradio")
		await _build_saw()
		await _season()
	if not failed:
		host.free()
		await _open()
		await _choose("pagehangar")
		await _screen("trophies")
		await _choose("switchantweight")
		await _choose("season")
		_check(host.club.team().season == 2 and host.club.team().cups == 1, "return to the old class after both championships")
	host.free()
	print("Career campaign: %d failed" % failed)
	quit(1 if failed else 0)


func _season() -> void:
	for i in 6:
		if host.club.team().step != i:
			break
		if i > 0:
			await _choose("pageservice")
			await _choose("repair_all")
		if i == 3:
			await _choose("pagesponsors")
			if host.club.state.renew != "":
				var sponsor: String = host.club.state.renew
				await _choose("sign" + sponsor)
				_check(host.club.state.deal.id == sponsor and host.club.state.deal.played == 0, "renewed " + sponsor)
		if i == 5 and host.club.state.division == "antweight":
			await _build_saw()
		await _choose("pagescout")
		if i == 5:
			await _screen("title-" + host.club.state.division)
		if not host.view.buttons.has("fight"):
			break
		_click(host.view.buttons.fight)
		bout = host.bout
		var rival := host.club.rival_id()
		await _drive_round()
		print("%s: %s vs %s after %.2fs   /   %s" % [host.club.state.division, host.club.state.last.headline,
			rival, bout.report.elapsed, host.club.state.last.news])
		_tap(KEY_ESCAPE)
		await _wait(4)
		if i == 5:
			await _screen("champion-" + host.club.state.division)
	_check(host.club.team().cups == 1, "win the " + host.club.state.division + " title")


func _build_saw() -> void:
	await _choose("pagehome")
	await _choose("edit")
	var ui := host.practice.workshop.ui
	ui.preset.item_selected.emit(3)
	if host.club.state.division == "beetleweight":
		# A rescaled machine isn't enough: carry a second battery on C7.
		_click(ui.categories[1])
		await _wait(4)
		_click(ui.palette.cell)
		for i in 4:
			_tap(KEY_DOWN)
		_tap(KEY_ENTER)
		await _wait(4)
	_click(ui.back)
	await _wait(4)
	await _choose("pagemarket")
	await _choose("kit")


func _drive_round() -> void:
	# In capture mode render the office and receipts only. career_flow.gd
	# separately renders both complete fights, including a launch and KO.
	if capture:
		RenderingServer.render_loop_enabled = false
	# Rush the high-torque drum before it can spin up.
	if host.club.rival_id() != "gale":
		await _wait(10)
	_key(KEY_W)
	if bout.fighters[0].spec.weapon == &"flipper":
		await _wait(42)
		_tap(KEY_SPACE)
		await _wait(7)
		_key(KEY_W, false)
	else:
		_key(KEY_SPACE)
		_key(KEY_E)
	while bout.report.is_empty():
		await _wait(10)
	_key(KEY_W, false)
	_key(KEY_SPACE, false)
	_key(KEY_E, false)
	if capture:
		RenderingServer.render_loop_enabled = true
