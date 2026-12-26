extends "res://tests/combat.gd"
## Use a fresh XDG_DATA_HOME. These are deterministic receipt/season tests;
## career_flow.gd drives a real production bout through the UI.
var club := CareerTeam.new()


func _run() -> void:
	if FileAccess.file_exists(CareerSave.PATH) or FileAccess.file_exists(CareerSave.MIRROR):
		push_error("Use a fresh XDG_DATA_HOME for career tests")
		quit(1)
		return
	_catalog()
	club.resume()
	_check(not club.create("   ") and club.create("Mica Union") and not club.create("Again"), "one named team")
	_check(not club.register() and not club.switch_to("beetleweight"), "unowned starter and locked class blocked")
	_check(not club.save_plan(RobotBlueprint.starter()) and not club.buy("bad"), "reject wrong class and unknown SKU")
	_check(club.quote().missing.size() == 8 and club.buy_missing() and club.state.cash == 40, "buy both drives and plates, count once each")
	_check(not club.buy_missing() and not club.buy("drive") and club.buy("skin") and club.buy("brace") and club.state.cash == 0,
		"cannot overspend, bankruptcy possible")
	var serial: int = club.quote().serials.p5
	var id := club.register()
	var report := _receipt(1)
	report.damage[0].p5.lost = true
	_check(id > 0 and not club.sign("jack") and not club.save_plan(club.plan()) and not club.register(), "registered plan locked")
	_check(not club.settle(id + 1, report) and not club.settle(id, {"winner": 0}), "wrong event or invalid receipt ignored")
	var foreign := report.duplicate(true)
	foreign.damage[0].p5.definition = "core"
	_check(not club.settle(id, foreign), "wrong blueprint cannot settle against registered inventory")
	_check(club.settle(id, report) and club.team().stock[serial].hp == 0 and club.team().step == 0,
		"qualifier loss persists damage to the correct drive")
	_check(not club.settle(id, report) and not club.forfeit(id) and club.state.cash == 65, "no second settlement")
	var fresh := RobotBlueprint.starter("flipper", "antweight")
	_check(club.save_plan(fresh) and not club.register() and not club.repair(serial), "new plan cannot heal or bypass wear")
	var rev: int = club.state.revision
	_check(club.exhibition(rev, report) and not club.exhibition(rev, report) and club.state.cash == 465,
		"guest appearance pays once even on defeat")
	_check(club.repair(serial) and not club.repair(serial) and club.service_plan(), "individual and batch repair")
	_contracts()
	_seasons()
	_persistence()
	print("Career rules: %d failed" % failed)
	quit(1 if failed else 0)


func _catalog() -> void:
	for division in CareerTour.CLASSES:
		var rules: Dictionary = CareerTour.CLASSES[division]
		for kind in rules.roster:
			var draft := CareerTour.kit(CareerTour.RIVALS[kind].kit, division)
			_check(CareerTour.entry_error(draft, division).is_empty(), "%s: legal rival %s" % [division, kind])
		for offer in rules.sponsors:
			_check(offer in CareerDeals.OFFERS, "known sponsor " + offer)


func _receipt(winner: int, attacks := 0) -> Dictionary:
	var damage := RobotCondition.new(CareerGarage.build(club.team(), club.state.pending.serials)).snapshot()
	return {"winner": winner, "local_versus": false, "method": "double_ko" if winner == -1 else "ko",
		"damage": [damage, {}], "metrics": [{"attacks": attacks}, {}]}


func _fight(winner: int, attacks := 0) -> void:
	var id := club.register()
	_check(id > 0 and club.settle(id, _receipt(winner, attacks)), "settle official entry %d" % id)


func _contracts() -> void:
	_check(club.sign("relay") and not club.sign("yard"), "exclusive contract")
	_fight(1, 1)
	_check(club.state.last.fee == 0, "broadcast fee requires two attacks")
	_fight(-1, 2)
	_check(club.state.last.fee == 145 and club.team().step == 0, "double KO pays target but no progression")
	var id := club.register()
	var interrupted := CareerTeam.new()
	interrupted.resume()
	_check(interrupted.interrupted and interrupted.state.last.prize == 0 and interrupted.state.deal.played == 3,
		"interrupted match resumes as a counted forfeit")
	_check(not club.settle(id, _receipt(0)), "stale writer cannot undo interruption")
	club = interrupted
	club.resume()
	_check(not club.interrupted and club.state.deal.played == 3 and not club.forfeit(id), "reload cannot forfeit twice")
	_fight(1)
	_check(not club.sign("relay") and club.state.cooldown.relay == 2 and club.sign("jack"), "failed deal expires and loses offer")
	_fight(1)
	_check(club.state.last.fee == 85, "equipment deal reads fielded flipper")
	var draft := club.plan()
	draft.part("p8").definition = "wedge"
	_check(club.save_plan(draft) and club.buy_missing(), "swap to an owned wedge")
	_fight(1)
	_check(club.state.last.fee == 0 and not club.state.cooldown.has("relay"), "shelved flipper earns nothing; cooldown ends")
	_check(club.save_plan(RobotBlueprint.starter("flipper", "antweight")), "refit from inventory")
	_fight(1)
	var cash: int = club.state.cash
	_check(club.state.renew == "jack" and club.sign("jack") and club.state.cash == cash + 190,
		"threshold offers optional renewal, including bonus")
	_check(club.service_plan(), "service before the season")


func _seasons() -> void:
	for winner in [0, 1, 1, 1]:
		_fight(winner)
	_check(club.team().step == CareerTour.CLOSED and not club.register() and club.next_season(), "winless league closes, retry season")
	_check(club.sign("yard"), "can choose a different deal on expiry")
	for winner in [0, 0, 0, 1, 1]:
		_fight(winner)
	_check(club.team().step == CareerTour.CLOSED and club.state.renew == "yard" and club.next_season(), "playoff elimination; attendance earns renewal")
	for winner in [0, 0, 0, 0, 0, 1]:
		_fight(winner)
	_check(club.state.teams.size() == 1 and club.next_season(), "title defeat does not promote")
	for i in 6:
		_fight(0)
	_check(club.state.last.bonus == 900 and club.team().cups == 1, "antweight cup unlocks new division and grant")
	var history := club.team().duplicate(true)
	_check(club.switch_to("beetleweight") and club.team().stock.is_empty() and not club.register(), "new class needs new hardware")
	var kit := club.plan()
	_check(club.save_plan(RobotBlueprint.starter("flipper", "beetleweight")) and not club.buy_missing() and not club.register(),
		"rescaling antweight design fails carbon rule")
	_check(club.save_plan(RobotBlueprint.starter("saw", "beetleweight")) and not club.buy_missing(),
		"two carbon flanks alone cannot bypass the reserve battery rule")
	_check(club.save_plan(kit) and club.buy_missing() and club.sign("rotor"), "build beetle drum machine")
	for i in 6:
		_fight(0)
	_check(club.team().cups == 1 and club.state.last.bonus == 0 and club.state.rep > 100, "beetle champion and reputation")
	club.resume()
	_check(club.team().cups == 1 and club.switch_to("antweight") and club.team() == history and club.next_season(),
		"reload trophies, revisit old robot, stock, calendar and records")


func _persistence() -> void:
	var snapshot := club.state.duplicate(true)
	for field in ["deal", "teams", "cash", "pending", "last"]:
		var malformed := snapshot.duplicate(true)
		malformed[field] = null
		_check(not CareerSave.valid(malformed), "reject invalid " + field)
	var bad := snapshot.duplicate(true)
	bad.teams.antweight.stock[0].hp = 101
	_check(not CareerSave.valid(bad), "reject impossible durability")
	bad = snapshot.duplicate(true)
	bad.teams.antweight.plan.parts[0].definition = "bogus"
	_check(not CareerSave.valid(bad), "reject bad stored definition")
	var file := FileAccess.open(CareerSave.PATH + ".tmp", FileAccess.WRITE)
	file.store_string("partial")
	file.close()
	club.resume()
	_check(club.state == snapshot, "ignore torn temporary file")
	var newer := snapshot.duplicate(true)
	newer.version += 1
	var body := JSON.stringify(newer)
	var future := JSON.stringify({"body": body, "checksum": body.sha256_text()})
	file = FileAccess.open(CareerSave.PATH, FileAccess.WRITE)
	file.store_string(future)
	file.close()
	club.resume()
	_check(club.store.blocked and not club.create("Older") and FileAccess.get_file_as_string(CareerSave.PATH) == future,
		"protect a newer save even with a valid older backup")
	file = FileAccess.open(CareerSave.PATH, FileAccess.WRITE)
	file.store_string("{broken")
	file.close()
	club.resume()
	_check(club.state == snapshot and not club.store.warning.is_empty() and club.buy("skin"), "restore same-revision backup and resume writing")
	for path in [CareerSave.PATH, CareerSave.MIRROR]:
		file = FileAccess.open(path, FileAccess.WRITE)
		file.store_string("invalid")
		file.close()
	club.resume()
	_check(club.store.blocked and not club.create("Oops") and FileAccess.get_file_as_string(CareerSave.PATH) == "invalid",
		"two corrupt copies block creation, no overwrite")
