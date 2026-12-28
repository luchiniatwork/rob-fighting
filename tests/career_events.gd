extends "res://tests/career_flow.gd"
## Drive from the season opener through an invitation and replay.
## No manual result, clock or position overrides.


func _run() -> void:
	for number in range(1, CareerSave.SLOTS + 1):
		var store := CareerSave.new(number)
		if FileAccess.file_exists(store.path) or FileAccess.file_exists(store.mirror):
			push_error("Use a fresh XDG_DATA_HOME for career events")
			quit(1)
			return
	await _open()
	for action in ["create", "pagesponsors", "signjack", "pagemarket", "kit", "pageevents"]:
		await _choose(action)
	_check(not host.view.buttons.has("invite"), "locked invitation shows reputation requirement")
	await _screen("locked")
	await _choose("pagescout")
	_click(host.view.buttons.fight)
	var previous := host._ticket
	var source := host.bout.get_instance_id()
	await _play(true)
	var old_receipt: Dictionary = host.club.state.last.duplicate(true)
	await _choose("pageevents")
	await _screen("invited")
	_click(host.view.buttons.invite)
	bout = host.bout
	_check(bout.gates and not bout.pits and bout.objective == CombatMatch.Objective.KING and bout.managed_round,
		"invitation starts with moving gates and King objective")
	var entry := host.club.state.duplicate(true)
	host._request_leave(previous, source)
	_check(not host.prompt and entry.last == old_receipt, "a departed match cannot close this event")
	# Approach the ring, then brake. The running CPU can contest the centre.
	_key(KEY_W)
	await _wait(33)
	_key(KEY_W, false)
	_key(KEY_F)
	await _wait(35)
	_key(KEY_F, false)
	_key(KEY_SPACE)
	await _wait(12)
	_key(KEY_SPACE, false)
	while bout.report.is_empty():
		await _wait(10)
	print("Invitation: ", bout.report.method, " winner ", bout.report.winner, " after ", bout.report.elapsed)
	var done := host.club.state.duplicate(true)
	_check(done.bouts == 2 and done.deal.played == 2 and done.last.fee == 85 and done.teams.antweight.step == 1
		and done.teams.antweight.invite.winner == bout.report.winner and done.teams.antweight.rivals.zip.mark == 2,
		"one invitation payout and guest refit, no cup points")
	var primary := FileAccess.get_file_as_bytes(CareerSave.PATH)
	_tap(KEY_P)
	await _wait(10)
	_check(bout.viewer != null, "watch event replay")
	_tap(KEY_ESCAPE)
	await _wait(4)
	bout.finished.emit(bout.report.duplicate(true))
	_tap(KEY_ESCAPE)
	await _wait(5)
	_check(host.bout == null and host.club.state == done and FileAccess.get_file_as_bytes(CareerSave.PATH) == primary,
		"replay, duplicate signal and exit cannot repay")
	host.free()
	await _open()
	await _choose("pageevents")
	await _screen("complete")
	_check(not host.view.buttons.has("invite") and host.club.state == done, "completed invitation survives reload")
	await _choose("pagecalendar")
	await _screen("table")
	host.free()
	print("Career events: %d failed" % failed)
	quit(1 if failed else 0)
