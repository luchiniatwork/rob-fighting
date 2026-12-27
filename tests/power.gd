extends "res://tests/damage.gd"
## Compare the workshop rating to real tool duty cycles and a wall stall.


func _run() -> void:
	_rated_load()
	await _packs()
	await _bursts()
	for division: String in PartCatalog.CAPS_KG:
		await _stall(division)
		# The optional endurance pass simulates over half an hour of fighting.
		if not capture and (division == "lightweight" or "--all-divisions" in OS.get_cmdline_user_args()):
			await _drain(division)
	bout.free()
	print("Power: %d failed" % failed)
	quit(1 if failed else 0)


func _rated_load() -> void:
	var report := RobotAssembly.preview(RobotBlueprint.starter("saw"))
	var bank := RobotCondition.new(report.spec)
	# A calibrated constant load on all circuits, independent of the drive controller.
	for item: RobotCondition.Module in bank.modules.values():
		item.load = 1.0
	var ticks := 0
	while bank.can_drive() and ticks < 60 * 300:
		bank.consume(1.0 / 60.0)
		ticks += 1
	print("MEASURE rated %.1f W: %.3f s predicted, %.3f s until empty" % [report.draw_w, report.endurance_s, ticks / 60.0])
	_check(absf(ticks / 60.0 - report.endurance_s) < 1.0 / 60.0 and bank.energy_wh == 0.0,
		"full draw agrees with workshop Wh rating to one physics tick")
	# Compare a damaged pack under the same request. Half capacity
	# and half maximum current do not mean half of the full-load time.
	bank = RobotCondition.new(report.spec)
	var pack := bank.modules.p2
	bank.strike(pack.pose.origin, Vector3.DOWN, 14.0, "hammer")
	for item: RobotCondition.Module in bank.modules.values():
		item.load = 1.0
	ticks = 0
	while bank.can_drive() and ticks < 60 * 300:
		bank.consume(1.0 / 60.0)
		ticks += 1
	print("MEASURE half pack, current limited to 460 W: %.3f s" % (ticks / 60.0))
	_check(absf(ticks / 60.0 - 26.0 * 3600.0 / 460.0) < 1.0 / 60.0 and bank.energy_wh == 0.0,
		"capacity and power ceiling independently affect time to empty")


func _packs() -> void:
	var draft := RobotBlueprint.starter()
	draft.place("cell", Vector2i(2, 6))
	await _arena(RobotAssembly.build(draft), _build("wedge"), 8.0, false)
	var body := bout.fighters[0]
	var pack := _part(body, "pack")
	var cell := _part(body, "cell")
	var state := body.condition
	var before := state.energy_wh
	await _wait(60)
	_check(absf((before - state.energy_wh) * 3600.0 - 20.0) < 0.02, "idle electronics account for 20 W, not 20 Wh per second")
	var charge := pack.charge_wh
	var reserve := cell.charge_wh
	_local_hit(body, pack.pose.origin, Vector3.DOWN, 14.0)
	_check(is_equal_approx(pack.charge_wh, 0.5 * charge) and cell.charge_wh == reserve and state.capacity_wh == 49,
		"damage loses half the remaining charge of only the struck pack")
	_local_hit(body, cell.pose.origin, Vector3.DOWN, 18.0)
	_check(is_equal_approx(pack.charge_wh, 0.5 * charge) and is_equal_approx(state.energy_wh, pack.charge_wh)
		and state.power < 1.0, "losing the reserve does not charge damage twice; available peak watts fall")
	_key(KEY_SPACE)
	await _wait(3)
	_key(KEY_SPACE, false)
	_check(state.draw_w > 300 and body.reloading > 0, "valve recharge consumes power after a tap")
	await _wait(200)
	_check(body.reloading <= 0 and state.draw_w < 21, "recharge ends at full pressure")


func _bursts() -> void:
	var consumption: Array[float] = []
	for steady in [true, false]:
		await _arena(_build("saw"), _build("wedge"), 8.0, false)
		var body := bout.fighters[0]
		var state := body.condition
		var before := state.energy_wh
		for i in 4:
			_key(KEY_SPACE)
			_key(KEY_E)
			await _wait(20)
			if not steady:
				_key(KEY_SPACE, false)
				_key(KEY_E, false)
			await _wait(100)
		_key(KEY_SPACE, false)
		_key(KEY_E, false)
		consumption.append(before - state.energy_wh)
	print("MEASURE 8s saw+jet steady vs 1/6 duty: ", consumption, " Wh")
	_check(consumption[0] > consumption[1] and consumption[1] > 20 * 8 / 3600.0,
		"actual saw, arm and burner demand varies by duty cycle")


func _wall(division: String) -> Fighter:
	var draft := RobotBlueprint.starter("flipper", division)
	for row in [0, 1]:
		draft.remove(draft.part_at(Vector2i(2, row)).id)
	draft.place("vertical", Vector2i(2, 0))
	await _arena(RobotAssembly.build(draft), _build("wedge"), 6.0, false)
	var body := bout.fighters[0]
	body.position.x = 7.0
	_key(KEY_W)
	_key(KEY_SPACE)
	return body


func _stall(division: String) -> void:
	var body := await _wall(division)
	var drum := _part(body, "vertical")
	await _wait(115)
	print("MEASURE ", division, " stalled wall load ", body.condition.draw_w, " W")
	_check(drum.blocked and drum.stalled and drum.spin == 0.0 and body.condition.draw_w >= 385.0
		and "STALL" in bout._hud._tool[0].text and "Wh" in bout._hud._energy[0].text,
		division + " drum stalls against the wall and draws current")
	if capture and division == "lightweight":
		await _capture("stall")
	_key(KEY_W, false)
	_key(KEY_SPACE, false)
	_key(KEY_S)
	await _wait(23)
	_key(KEY_S, false)
	_key(KEY_SPACE)
	await _wait(40)
	_key(KEY_SPACE, false)
	_check(not drum.stalled and drum.spin > 0.45 and not drum.blocked, "backing off restores rotation after release")


func _drain(division: String) -> void:
	var body := await _wall(division)
	# Run the real match and entire immobilization count, not a near-empty pack.
	bout.duration_s = 420
	bout.restart()
	body = bout.fighters[0]
	body.position.x = 7.0
	var state := body.condition
	var joules := 0.0
	var ticks := 0
	while state.energy_wh > 0 and bout.report.is_empty():
		await physics_frame
		joules += state.draw_w / 60.0
		ticks += 1
	_key(KEY_W, false)
	_key(KEY_SPACE, false)
	print("MEASURE %s actual drain: %.2f s, %.4f Wh, %.1f W mean" % [division, ticks / 60.0, joules / 3600.0, joules * 60.0 / ticks])
	_check(absf(joules / 3600.0 - 52.0) < 0.001 and state.energy_wh == 0 and not body.mobile
		and state.power == 0 and "Pack empty" in bout._hud._alert[0].text,
		"integrated wall load exhausts a full battery, disables drive and announces cause")
	await _wait(605)
	_check(bout.report.get("method") == "ko" and bout.report.winner == 1 and bout.report.ballots.is_empty(),
		"depletion gives a real mobility count and KO, not a judged result")
