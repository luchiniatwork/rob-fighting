extends "res://tests/combat.gd"
## Stress quotes and contract arithmetic without touching a save. Real repair
## bills, actual wins and losses are logged separately in career_campaign.gd.


func _run() -> void:
	var offers := {}
	for division in CareerTour.CLASSES:
		var rules: Dictionary = CareerTour.CLASSES[division]
		var draft := CareerTour.kit(rules.kit, division)
		var cost: int = BlueprintValidator.check(draft).cost
		var clean := _service(draft, false)
		var wreck := _service(draft, true)
		var drives := ceili(float(wreck) / CareerTeam.LOAN_FEE)
		print("%s / %s: $%d kit, $%d fatigue, $%d total loss, %d loaners from zero" % [
			division, draft.display_name, cost, clean, wreck, drives])
		_check(clean <= 65 and wreck < cost and drives <= 4, division + ": ordinary loss covers fatigue; recovery stays bounded")
		if division == "antweight":
			_check(cost <= CareerTeam.START and cost + clean <= CareerTeam.START + 65, "first entry and retry need no sponsor")
		for id in rules.sponsors:
			if not offers.has(id):
				_contract(division, id)
				offers[id] = true
	_check(offers.size() == CareerDeals.OFFERS.size(), "all offers reachable")
	print("Economy: %d failed" % failed)
	quit(1 if failed else 0)


func _service(draft: RobotBlueprint, wreck: bool) -> int:
	var team := CareerTour.new_season(draft.division)
	var budget := {"cash": BlueprintValidator.check(draft).cost}
	for part in draft.parts:
		CareerGarage.buy(budget, team.stock, part.definition)
	var entry := CareerGarage.quote(draft.division, team)
	var damage := RobotCondition.new(CareerGarage.build(team, entry.serials)).snapshot()
	for part in damage.values():
		part.lost = wreck
	CareerGarage.wear(team, entry.serials, damage, false)
	var invoice := CareerGarage.quote(draft.division, team)
	_check(budget.cash == 0 and invoice.error.is_empty() != wreck, "only the wreck blocks re-entry")
	budget.cash = invoice.service
	for serial in invoice.worn:
		CareerGarage.repair(budget, team.stock, serial)
	_check(budget.cash == 0 and CareerGarage.quote(draft.division, team).error.is_empty(), "exact quote restores entry")
	return invoice.service


func _contract(division: String, id: String) -> void:
	var offer: Dictionary = CareerDeals.OFFERS[id]
	var kind: String = {"jack": "flipper", "rotor": "drum", "tow": "lifter"}.get(id, CareerTour.CLASSES[division].kit)
	var draft := CareerTour.kit(kind, division)
	var state := {"division": division, "deal": {}, "cooldown": {}, "cash": 0, "renew": ""}
	_check(CareerTour.entry_error(draft, division).is_empty() and CareerDeals.sign(state, id) and state.cash == offer.sign,
		id + ": legal build and signing amount")
	var damage := RobotCondition.new(RobotAssembly.build(draft)).snapshot()
	for part in damage.values():
		part.hits = 1
	var report := {"winner": 0, "method": "ko", "metrics": [{"attacks": 3, "control_s": 4.0}], "damage": [damage]}
	var receipts: int = state.cash
	for i in offer.term:
		receipts += CareerDeals.settle(state, draft, report).pay
	var upfront := CareerDeals.signing(state, id) + CareerDeals.fee(id, false)
	var performance := CareerDeals.signing(state, id, true) + CareerDeals.fee(id, true)
	_check(state.renew == id and receipts == offer.sign + offer.fee * offer.term and upfront > performance
		and upfront + CareerDeals.fee(id, false) < performance + CareerDeals.fee(id, true),
		"%s: $%d perfect term; performance renewal overtakes advance at two targets" % [id, receipts])
