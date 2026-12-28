extends "res://tests/combat.gd"
## Isolated legacy ladder, eligibility, and signed-target regressions.
## The full career route is driven separately in career_campaign.gd.


func _run() -> void:
	if FileAccess.file_exists(CareerSave.PATH) or FileAccess.file_exists(CareerSave.MIRROR) \
			or FileAccess.file_exists("user://workshop_1.json"):
		push_error("Use a fresh XDG_DATA_HOME for season rules")
		quit(1)
		return
	_classes()
	_contracts()
	_migration()
	print("Season rules: %d failed" % failed)
	quit(1 if failed else 0)


func _classes() -> void:
	_check(CareerTour.CLASSES.keys() == PartCatalog.CAPS_KG.keys(), "six ordered promotions")
	var previous: RobotBlueprint
	for id in CareerTour.CLASSES:
		var draft := CareerTour.kit(CareerTour.CLASSES[id].kit, id)
		var kit := BlueprintValidator.check(draft)
		print("%s: %s, %s, $%d, %d / %d W" % [id, draft.display_name,
			PartCatalog.weight_text(kit.mass_kg), kit.cost, kit.draw_w, kit.supply_w])
		_check(CareerTour.entry_error(draft, id).is_empty(), "legal starter " + id)
		if previous:
			previous.division = id
			_check(not CareerTour.entry_error(previous, id).is_empty(), "renaming prior kit cannot enter " + id)
		previous = draft
	var dual := CareerTour.kit("duet", "lightweight")
	for part in dual.parts:
		part.group = 1
	_check(not CareerTour.entry_error(dual, dual.division).is_empty(), "two sockets on one trigger fail inspection")
	var heavy := CareerTour.kit("lifter", "heavyweight")
	heavy.remove(heavy.part_at(Vector2i(0, 4)).id)
	_check(RobotAssembly.build(heavy) != null and not CareerTour.entry_error(heavy, heavy.division).is_empty(),
		"heavyweight needs a redundant drive on each side")
	_check(CareerTour.field("heavyweight", 1) != CareerTour.field("heavyweight", 2), "league rotates returning teams")


func _report(draft: RobotBlueprint) -> Dictionary:
	return {"winner": 0, "method": "ko", "damage": [RobotCondition.new(RobotAssembly.build(draft)).snapshot(), {}],
		"metrics": [{"attacks": 1, "control_s": 3.1}, {}]}


func _contracts() -> void:
	var state := {"division": "featherweight", "deal": {}, "cooldown": {}, "cash": 0, "renew": ""}
	var draft := CareerTour.kit("hammer", state.division)
	var report := _report(draft)
	_check(not CareerDeals.sign(state, "forge", true) and CareerDeals.sign(state, "forge"), "only returning sponsors offer performance terms")
	_check(CareerDeals.settle(state, draft, report).pay == 0, "hammer equipped but no strike")
	report.damage[0][draft.parts.back().id].hits = 1
	for i in 2:
		_check(CareerDeals.settle(state, draft, report).pay == 165, "actual hammer hit qualifies")
	state.division = "lightweight"
	var before: int = state.cash
	_check(state.renew == "forge" and CareerDeals.sign(state, "forge", true) and state.cash == before + 270,
		"travelling renewal skips the $60 up front")
	_check(CareerDeals.settle(state, draft, report).pay == 210 and CareerDeals.settle(state, draft, {}).pay == 0,
		"renewal adds $45 per hit target, never pays forfeits")
	draft = CareerTour.kit("duet", "lightweight")
	report = _report(draft)
	var both: Dictionary = CareerDeals.OFFERS.tandem
	var post: String = draft.part_at(Vector2i(2, 0)).id
	report.damage[0][draft.occupant(post, "left").id].hits = 2
	_check(not CareerDeals.equipped(both, RobotBlueprint.starter("hammer")), "single tool cannot make a two-group deal")
	_check(not CareerDeals._met(both, draft, report), "two hits from one group are not two groups")
	report.damage[0][draft.occupant(post, "right").id].hits = 1
	_check(CareerDeals._met(both, draft, report), "independent tool groups both landed")
	for id in ["buzzer", "green", "peak", "keel", "anchor"]:
		_check(CareerDeals._met(CareerDeals.OFFERS[id], draft, report), "qualifying record: " + id)
	report.method = "decision"
	report.damage[0].p1.lost = true
	report.metrics[0].control_s = 2.99
	for id in ["buzzer", "green", "keel", "anchor"]:
		_check(not CareerDeals._met(CareerDeals.OFFERS[id], draft, report), "missed target: " + id)
	report.winner = 1
	_check(not CareerDeals._met(CareerDeals.OFFERS.peak, draft, report), "loss misses the victory target")
	_check(not CareerDeals._met(CareerDeals.OFFERS.tow, draft, report), "no lift, no fee")
	draft = CareerTour.kit("lifter", "middleweight")
	_check(CareerDeals._met(CareerDeals.OFFERS.tow, draft, _report(draft)), "lift present on entry")


func _encode(data: Dictionary) -> String:
	var body := JSON.stringify(data)
	return JSON.stringify({"body": body, "checksum": body.sha256_text()})


func _migration() -> void:
	var legacy := {"version": 1, "revision": 33, "name": "Sparrow", "cash": 993, "rep": 130,
		"bouts": 12, "division": "beetleweight", "teams": {}, "cooldown": {"yard": 1}, "renew": "",
		"deal": {"id": "rotor", "played": 2, "met": 1}, "pending": {}, "last": {}}
	var expanded := {}
	for id in ["antweight", "beetleweight"]:
		# Freeze the v1 schedule: one win per idle rival by parity, every
		# player bout won. Do not run today's simulation to create old data.
		var team := CareerTour.new_season(id)
		if id == "antweight":
			team.plan.display_name = "My old machine"
		var field := CareerTour.field(id, 1)
		team.step = 6
		team.cups = 1
		team.league = [0, 0, 0]
		team.records.team = [6, 0, 0]
		team.records[field[0]] = [0, 1, 0]
		team.records[field[1]] = [1, 3, 0]
		team.records[field[2]] = [1, 3, 0]
		team.records[field[3]] = [1, 2, 0]
		for part in team.plan.parts:
			team.stock.append({"part": part.definition, "hp": 86})
		legacy.teams[id] = team.duplicate(true)
		for key in ["rivals", "fixtures", "format", "invite"]:
			legacy.teams[id].erase(key)
		team.fixtures = [
			{"pair": [field[2], field[3]], "winner": 0, "ratings": [1, 0]},
			{"pair": [field[1], field[3]], "winner": 1, "ratings": [0, 1]},
			{"pair": [field[1], field[2]], "winner": 0, "ratings": [1, 0]}]
		expanded[id] = team
	var raw := _encode(legacy)
	var earlier := legacy.duplicate(true)
	earlier.teams.beetleweight.cups = 0
	var expected_earlier := expanded.duplicate(true)
	expected_earlier.beetleweight.cups = 0
	_check(CareerSave.decode(_encode(earlier)).teams == expected_earlier, "no unearned promotion on a prior save")
	var registered := legacy.duplicate(true)
	var returning: Dictionary = registered.teams.beetleweight
	returning.season += 1
	returning.step = 0
	returning.league = []
	registered.pending = {"id": registered.revision, "rival": "latch",
		"serials": CareerGarage.quote("beetleweight", returning).serials}
	_check(CareerSave.decode(_encode(registered)).pending == registered.pending, "preserve a locked legacy qualifier for resume")
	registered.pending.rival = "nobody"
	_check(CareerSave.decode(_encode(registered)).is_empty(), "never migrate a forged registration")
	var bad := legacy.duplicate(true)
	bad.version = 2
	_check(CareerSave.decode(_encode(bad)).is_empty(), "a missing division in version 2 is corruption, not migration")
	bad = legacy.duplicate(true)
	bad.teams.antweight.cups = 0
	_check(CareerSave.decode(_encode(bad)).is_empty(), "broken legacy progression rejected")
	bad = legacy.duplicate(true)
	bad.teams.beetleweight.stock[0].hp = -2
	var invalid := _encode(bad)
	_check(CareerSave._replace(CareerSave.PATH, invalid), "stage invalid legacy file")
	var club := CareerTeam.new()
	club.resume()
	_check(club.store.blocked and not club.create("Oops") and CareerSave._read(CareerSave.PATH) == invalid,
		"invalid legacy stock blocks creation without changing file")
	var slot := RobotBlueprint.starter("saw")
	_check(BlueprintStore.save_slot(1, slot) == OK and CareerSave._replace(CareerSave.PATH, raw), "stage valid old files")
	club.resume()
	var expected := legacy.duplicate(true)
	expected.version = CareerSave.VERSION
	expected.slot = 1
	expected.partner = {}
	expected.extension = ""
	expected.development = {"projects": [], "staff": "", "made": 0}
	expected.badges = []
	expected.teams = expanded
	expected.teams.featherweight = CareerTour.new_season("featherweight")
	_check(club.state == expected and CareerSave._read(CareerSave.PATH) == raw,
		"exact legacy records, stock, plan, deal and balance plus one unlocked garage; no write on load")
	_check(club.switch_to("featherweight") and CareerSave._read(CareerSave.PATH) == CareerSave._read(CareerSave.MIRROR),
		"normal transaction upgrades both copies")
	club.resume()
	_check(club.state.teams == expected.teams and club.state.revision == 34 and club.state.deal == legacy.deal
		and BlueprintStore.load_slot(1).to_dict() == slot.to_dict(), "reload is idempotent and leaves workshop intact")
