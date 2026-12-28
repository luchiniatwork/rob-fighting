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
	var opening: Dictionary = host.club.state.teams.antweight.duplicate(true)
	for division in ["featherweight", "lightweight", "middleweight", "heavyweight"]:
		if failed:
			break
		await _promote(division)
		if not failed:
			await _season()
	if not failed:
		_check(host.club.state.last.get("world", false), "world crown celebration")
		var final_state := host.club.state.duplicate(true)
		host.free()
		await _open()
		await _choose("pagehangar")
		await _screen("trophies")
		_check(host.club.state == final_state and host.club.state.teams.antweight == opening, "reload all titles, opening garage and contract intact")
		await _choose("index1")
		await _choose("index2")
		await _screen("world-trophies")
		await _choose("index1")
		await _choose("index0")
		await _choose("switchantweight")
		await _choose("season")
		_check(host.club.team().season == 2 and host.club.team().cups == 1, "start another season after all six championships")
		await _choose("pageservice")
		await _choose("repair_all")
		await _choose("pagescout")
		_click(host.view.buttons.fight)
		bout = host.bout
		await _drive_round()
		print("New season   /   ", host.club.state.last.headline, " vs Zipline after ", bout.report.elapsed)
		_tap(KEY_ESCAPE)
		await _wait(4)
		_check(host.club.team().step == 1 and host.club.state.teams.heavyweight.cups == 1, "drive the original plan in a new qualifier after the world title")
	host.free()
	print("Career campaign: %d failed" % failed)
	quit(1 if failed else 0)


func _promote(division: String) -> void:
	await _choose("pagehome")
	await _choose("switch" + division)
	await _screen(division + "-hq")
	_check(host.club.state.division == division and host.club.team().stock.is_empty(), "enter fresh " + division + " garage")
	await _choose("pagecalendar")
	await _screen(division + "-calendar")
	await _choose("pagesponsors")
	await _screen(division + "-offers")
	if host.club.state.deal.is_empty():
		var id: String = {"featherweight": "forge", "lightweight": "tandem", "middleweight": "anchor", "heavyweight": "peak"}[division]
		await _choose("sign" + id)
	await _choose("pagehome")
	await _choose("edit")
	var editor := host.practice.workshop
	_check(editor.extra_plans.front().to_dict() == host.club.plan().to_dict(), division + " kit available in New build")
	_click(editor.ui.back)
	await _wait(5)
	await _choose("pagemarket")
	await _screen(division + "-supply")
	await _choose("kit")
	_check(host.club.quote().error.is_empty(), division + " legal and funded")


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
				await _screen("renew-" + host.club.state.division)
				var performance := sponsor != "jack"
				await _choose(("performance" if performance else "sign") + sponsor)
				_check(host.club.state.deal.id == sponsor and host.club.state.deal.played == 0, "renewed " + sponsor)
		# Refit against scouted opponents, using the selectable class plans.
		match host.club.state.division:
			"beetleweight":
				if i > 0:
					await _refit("flick" if host.club.rival_id() == "gale" else "saw")
			"featherweight":
				await _refit("flick" if host.club.rival_id() == "etch" else "drum")
			"lightweight":
				await _refit("flick")
			"heavyweight":
				await _refit("flick")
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
		var rules: Dictionary = CareerTour.CLASSES[host.club.state.division]
		var rival_build: Dictionary = host.club.team().rivals[rival]
		var scouted := RobotAssembly.build(host.club.rival_plan())
		_check(bout.venue == rules.venue and bout.drums == rules.get("drums", false)
			and bout.hazards == rules.get("rams", false) and bout.tactic == CareerTour.RIVALS[rival].get("tactic", ArenaDriver.Tactic.PRESS)
			and bout.reply == rival_build.reply and bout.tactic == rival_build.tactic
			and is_equal_approx(bout.fighters[1].spec.top_speed, scouted.top_speed), "scouted settings vs " + rival)
		await _drive_round()
		print("%s: %s vs %s after %.2fs   /   %s" % [host.club.state.division, host.club.state.last.headline,
			rival, bout.report.elapsed, host.club.state.last.news])
		print("Ledger / %s / %s: prize $%d + sponsor $%d, service $%d, cash $%d" % [
			host.club.state.division, host.club.plan().display_name, host.club.state.last.prize,
			host.club.state.last.fee, host.club.quote().service, host.club.state.cash])
		_tap(KEY_ESCAPE)
		await _wait(4)
		if i == 5:
			await _screen("champion-" + host.club.state.division)
	_check(host.club.team().cups == 1, "win the " + host.club.state.division + " title")


func _refit(kind: String) -> void:
	var target := CareerTour.kit(kind, host.club.state.division)
	if host.club.plan().to_dict() == target.to_dict():
		return
	await _choose("pagehome")
	await _choose("edit")
	var editor := host.practice.workshop
	for i in editor.extra_plans.size():
		if editor.extra_plans[i].to_dict() == target.to_dict():
			var index := RobotBlueprint.PRESETS.size() + 2 + i
			editor.ui.preset.select(index)
			editor.ui.preset.item_selected.emit(index)
			break
	_click(editor.ui.back)
	await _wait(4)
	_check(host.club.plan().to_dict() == target.to_dict(), "class refit: " + kind)
	if not host.club.quote().missing.is_empty():
		await _choose("pagemarket")
		await _choose("kit")
	if host.club.quote().service:
		await _choose("pageservice")
		await _choose("repair_all")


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
	var rival := host.club.rival_id()
	var division: String = host.club.state.division
	if division == "antweight" and rival in ["zip", "etch"] and bout.fighters[0].spec.weapon == &"flipper":
		await _wait(10)
		_key(KEY_W)
		# Catch the drum before it rides up the blade. Let the lower wedge close further.
		# Refitted drums run shorter gearing; time the catch for the actual approach.
		var tuned := not host.club.rival_plan().tuning.is_empty()
		await _wait((36 if tuned else 34) if rival == "etch" else 40)
		_tap(KEY_SPACE)
		await _wait(7)
		_key(KEY_W, false)
		while bout.report.is_empty():
			await _wait(10)
	elif division == "antweight" and rival == "clamp" and bout.fighters[0].spec.weapon == &"saw":
		await _wait(10)
		_key(KEY_W)
		_key(KEY_SPACE)
		_key(KEY_E)
		while bout.report.is_empty():
			await _wait(10)
		_key(KEY_W, false)
		_key(KEY_SPACE, false)
		_key(KEY_E, false)
	else:
		# Let the rival commit before closing. On a mirror match, wind
		# up the saws immediately rather than meeting a full-speed pair cold.
		var refitted := not host.club.rival_plan().tuning.is_empty()
		var delay: Dictionary = {
			"antweight": {"zip": 10, "tilt": 12 if bout.fighters[0].spec.weapon == &"saw" else 0},
			"beetleweight": {"latch": 8, "shear": 12 if refitted else 16},
			"featherweight": {"hoist": 6},
			"lightweight": {"hoist": 4, "twin": 16, "chisel": 12, "torch": 4 if refitted else 0},
			# Let Line Punch commit to its flank before starting the title approach.
			"middleweight": {"morse": 6, "ballast": 12 if refitted else 6,
				"punch": 7 if host.club.team().step == 5 else 0},
			"heavyweight": {"arc": 6, "ballast": 16, "crown": 16, "punch": 12},
		}
		await _wait(delay.get(division, {}).get(rival, 0))
		if division == "beetleweight" and rival == "twin":
			_key(KEY_W)
			_key(KEY_SPACE)
			await _wait(18)
			_key(KEY_SPACE, false)
			_key(KEY_W, false)
		await _pursue()
	if capture:
		RenderingServer.render_loop_enabled = true


# Steer from the visible positions; all motion and weapon input still go
# through CombatInput. No access to the AI's decisions or physics overrides.
func _pursue() -> void:
	var player := bout.fighters[0]
	var rival := bout.fighters[1]
	# Fire early into the opposing jack’s charge; hold through the sweep.
	var reach := 4.2 if host.club.rival_id() == "tilt" else 2.75
	var keys := [KEY_W, KEY_A, KEY_D, KEY_SPACE, KEY_E]
	var held := {}
	while bout.report.is_empty():
		var gap := rival.position - player.position
		var aim := player.global_basis.inverse() * (gap + rival.linear_velocity * 0.13)
		var angle := atan2(aim.x, -aim.z) + player.angular_velocity.y * 0.17
		var fire := true
		if player.spec.weapon == &"flipper":
			fire = player.global_basis.y.y < 0 or (gap.length() < reach and absf(angle) < 0.52)
		if player.spec.weapon == &"hammer":
			fire = gap.length() < 3.35 and absf(angle) < 0.38
		if player.spec.weapon == &"lifter":
			fire = gap.length() < 2.28 and absf(angle) < 0.45
		var input := [absf(angle) < 1.05, angle < -0.09, angle > 0.09, fire, gap.length() < 3.0]
		for i in keys.size():
			if held.get(keys[i], false) != input[i]:
				_key(keys[i], input[i])
				held[keys[i]] = input[i]
		await _wait(4)
	for key in keys:
		_key(key, false)
