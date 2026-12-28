extends "res://tests/combat.gd"
## Pure accounting receipts backed by isolated files. Real drives in
## career_flow, career_events and career_campaign use the same transactions.


func _run() -> void:
	for number in range(1, CareerSave.SLOTS + 1):
		var store := CareerSave.new(number)
		if FileAccess.file_exists(store.path) or FileAccess.file_exists(store.mirror):
			push_error("Use a fresh XDG_DATA_HOME for career business tests")
			quit(1)
			return
	_terms()
	_works()
	print("Career business: %d failed" % failed)
	quit(1 if failed else 0)


func _receipt(team: CareerTeam) -> Dictionary:
	return {"method": "ko", "winner": 0, "metrics": [{"attacks": 2}, {}], "local_versus": false,
		"damage": [RobotCondition.new(RobotAssembly.build(team.plan())).snapshot(), {}]}


func _terms() -> void:
	var team := CareerTeam.new()
	_check(team.create("Carousel") and not team.sign("green") and not team.sign("unlisted"), "no national deal below threshold")
	_check(team.sign("yard") and not team.sign("yard") and not team.sign("relay")
		and CareerDeals.obstacle(team.state, "relay").contains("Yard Nine"), "named publicity conflict")
	_check(team.sign("jack", false, true) and team.state.cash == CareerTeam.START + 80 + 70
		and team.brands() == ["yard", "jack"] and team.buy_missing(), "trade $60 now for $45 per target")
	var draft := team.plan()
	draft.finish.sponsor = "jack"
	_check(team.save_plan(draft) and CareerGarage.build(team.team(), team.quote().serials, team.brands()).finish.sponsor == "jack",
		"second sponsor reaches actual assembly")
	for i in 3:
		var id := team.register()
		var report := _receipt(team)
		_check(not team.fund("bench") and not team.upgrade() and not team.manufacture("core") and not team.sign("relay"),
			"registered entry freezes all spending and contracts")
		_check(team.settle(id, report) and not team.settle(id, report) and team.state.last.fee == 55 + 130, "two independent fees once")
		var committed := team.state.duplicate(true)
		team.resume()
		_check(committed == team.state, "reload both negotiated terms and progress")
	_check(team.state.badges == ["yard", "jack"] and team.state.renew == "yard" and team.state.extension == "jack"
		and team.plan().finish.sponsor == "" and team.team().plan.finish.sponsor == "jack", "renewals and earned badges survive expiry")
	var swapped := team.state.duplicate(true)
	_check(CareerDeals.renewal_for(swapped, "relay") == "yard" and CareerDeals.sign(swapped, "relay")
		and CareerDeals.renewals(swapped) == ["jack"] and CareerDeals.sign(swapped, "jack", true),
		"switching publicity preserves the technical renewal")
	var pit := _receipt(team)
	pit.method = "pit_ko"
	_check(CareerDeals._met(CareerDeals.OFFERS.buzzer, draft, pit), "pit knockout qualifies for knockout terms")
	var before: int = team.state.cash
	_check(team.sign("jack", true) and team.sign("yard") and team.state.cash == before + 130 + 140
		and team.plan().finish.sponsor == "jack", "independently choose renewal advance and incentive")
	var bad := team.state.duplicate(true)
	bad.partner.id = "relay"
	_check(not CareerSave.valid(bad), "reject checksummed conflicting deals")
	for i in 3:
		_check(team.forfeit(team.register(i == 2)) and team.state.last.fee == 0, "forfeit burns both dates, no pay")
	team.resume()
	_check(team.state.cooldown == {"jack": 2, "yard": 2} and team.state.badges == ["yard", "jack"]
		and team.sign("green"), "independent cooldowns, earned national opportunity and preserved honours")


func _works() -> void:
	var team := CareerTeam.new(2)
	_check(team.create("Press") and not team.fund("press") and not team.fund("patterns")
		and not team.manufacture("core") and not team.upgrade(), "block unmet dependencies")
	_check(team.fund("bench") and team.fund("patterns") and not team.fund("bench")
		and team.fund("maker") and not team.fund("maker"), "buy lab once and recruit")
	var cost := CareerDevelopment.production_cost(team.state.development, "core")
	var cash: int = team.state.cash
	_check(not team.manufacture("bogus") and not team.manufacture("hammer") and team.manufacture("core")
		and cash - team.state.cash == cost and cost < CareerGarage.price("core") and team.quote().missing.size() == 7,
		"machinist makes working stock at discount")
	team.resume()
	_check(not team.manufacture("drive") and not team.buy_missing() and team.state.cash >= 0, "one run, no overdraft")
	_check(team.fund("press") and team.manufacture("drive") and not team.manufacture("drive")
		and not team.fund("seals"), "facility adds one run, insufficient funds reject further work")
	for i in 4:
		var revision := team.receipt_id()
		_check(team.exhibition(revision, _receipt(team)) and not team.exhibition(revision, _receipt(team)), "earn recovery fee once")
	_check(not team.manufacture("drive") and team.buy_missing() and team.fund("seals") and team.upgrade() and not team.upgrade(),
		"guest drives do not reset production; upgrade existing serials once")
	_check(team.forfeit(team.register()) and not team.manufacture("core") and team.team().stock[0].hp == 90,
		"no forfeit farming; seals do not reduce penalties")
	var bill: int = team.quote().service
	_check(team.fund("mechanic") and team.state.development.staff == "mechanic" and team.quote().service < bill, "switch staff, repair benefit")
	var repaired: int = team.state.cash - team.quote().service
	_check(team.service_plan() and team.state.cash == repaired, "quote matches discounted debit")
	var id := team.register()
	var report := _receipt(team)
	report.damage[0].p1.lost = true
	_check(team.settle(id, report) and team.team().stock[0].hp == 0 and team.team().stock[1].hp == 99,
		"lower ordinary fatigue, real losses remain")
	team.resume()
	_check(team.manufacture("core") and not team.team().stock.back().has("sealed") and team.quote().serials.p1 == 8,
		"completed date restores capacity; independent unupgraded spare installed")
	var bad := team.state.duplicate(true)
	bad.development.made = 3
	_check(not CareerSave.valid(bad), "reject excess production")
	bad = team.state.duplicate(true)
	bad.development.projects.erase("patterns")
	_check(not CareerSave.valid(bad), "reject forged project tree")
	bad = team.state.duplicate(true)
	bad.development = null
	_check(not CareerSave.valid(bad), "reject damaged development ledger")
