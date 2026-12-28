class_name CareerTeam
extends RefCounted
## The only writer of career data. A rejected transaction restores the last
## committed snapshot. No nodes, controls, physics objects or reports are saved.
const START := 925
const LOAN_FEE := 400
var store: CareerSave
var state := {}
var interrupted := false


func _init(slot := 1) -> void:
	store = CareerSave.new(slot)


func receipt_id() -> int:
	return CareerSave.ticket(store.slot, state.revision)


func resume() -> void:
	state = store.read_team()
	interrupted = not state.is_empty() and not state.pending.is_empty()
	if interrupted:
		forfeit(state.pending.id)


func create(title: String) -> bool:
	title = title.strip_edges()
	if not state.is_empty() or store.blocked or title.is_empty() or title.length() > 22:
		return false
	var first: String = CareerTour.CLASSES.keys().front()
	state = {"version": CareerSave.VERSION, "slot": store.slot, "revision": 0, "name": title, "cash": START,
		"rep": 0, "bouts": 0, "division": first, "teams": {first: CareerTour.new_season(first)},
		"deal": {}, "renew": "", "partner": {}, "extension": "", "badges": [], "cooldown": {},
		"development": CareerDevelopment.initial(), "last": {}, "pending": {}}
	return _commit()


func _commit() -> bool:
	if store.commit(state):
		return true
	state = store.snapshot.duplicate(true)
	return false


func team() -> Dictionary:
	return state.teams[state.division]


func brands() -> Array:
	var ids := []
	for deal in CareerDeals.active(state):
		ids.append(deal.id)
	return ids


func plan() -> RobotBlueprint:
	var draft := RobotBlueprint.from_dict(team().plan)
	# Expiration suppresses the old badge without rewriting a stored plan.
	if draft.finish.sponsor not in brands():
		draft.finish.sponsor = ""
	return draft


func quote() -> Dictionary:
	return CareerGarage.quote(state.division, team(), state.development.staff)


func idle() -> bool:
	return not state.is_empty() and state.pending.is_empty()


func save_plan(draft: RobotBlueprint) -> bool:
	if not idle() or not draft or draft.division != state.division or not RobotBlueprint.from_dict(draft.to_dict()):
		return false
	if draft.finish.sponsor != "" and draft.finish.sponsor not in brands():
		return false
	team().plan = draft.to_dict()
	return _commit()


func switch_to(division: String) -> bool:
	if not idle() or division not in state.teams or division == state.division:
		return false
	state.division = division
	return _commit()


func next_season() -> bool:
	if not idle() or team().step != CareerTour.CLOSED:
		return false
	CareerTour.restart(team())
	return _commit()


func sign(id: String, performance := false, counter := false) -> bool:
	return idle() and CareerDeals.sign(state, id, performance, counter) and _commit()


func fund(id: String) -> bool:
	return idle() and CareerDevelopment.fund(state, id) and _commit()


func manufacture(id: String) -> bool:
	return idle() and CareerDevelopment.make(state, team(), id) and _commit()


func upgrade() -> bool:
	return idle() and CareerDevelopment.upgrade(state, team(), quote()) and _commit()


func buy(id: String) -> bool:
	return idle() and CareerGarage.buy(state, team().stock, id) and _commit()


func repair(serial: int) -> bool:
	return idle() and CareerGarage.repair(state, team().stock, serial) and _commit()


func buy_missing() -> bool:
	if not idle() or not CareerTour.entry_error(plan(), state.division).is_empty():
		return false
	var invoice := quote()
	if invoice.missing.is_empty() or state.cash < invoice.parts_cost:
		return false
	for id in invoice.missing:
		if not CareerGarage.buy(state, team().stock, id):
			state = store.snapshot.duplicate(true)
			return false
	return _commit()


func service_plan() -> bool:
	if not idle():
		return false
	var invoice := quote()
	if invoice.worn.is_empty() or state.cash < invoice.service:
		return false
	for serial in invoice.worn:
		CareerGarage.repair(state, team().stock, serial)
	return _commit()


func rival_id() -> String:
	if not state.pending.is_empty():
		return state.pending.rival
	return CareerTour.opponent(state.division, team(), team().step)


func rival_record() -> Array[int]:
	var id := rival_id()
	var tally: Array[int] = [0, 0, 0]
	for division in state.teams:
		if id in CareerTour.CLASSES[division].roster:
			for i in 3:
				tally[i] += state.teams[division].records[id][i]
	return tally


func rival_plan() -> RobotBlueprint:
	return RobotBlueprint.from_dict(team().rivals[rival_id()].plan)


func register(invitation := false) -> int:
	if not idle() or (not CareerTour.invited(state) if invitation else team().step == CareerTour.CLOSED):
		return 0
	var invoice := quote()
	if not invoice.error.is_empty():
		return 0
	# Plan, opponent, serials and contract are now frozen until settlement.
	var rival := CareerTour.guest(state.division, team()) if invitation else rival_id()
	state.pending = {"id": receipt_id() + 1, "rival": rival, "serials": invoice.serials}
	if invitation:
		state.pending.event = CareerTour.event_id(state.division, team())
	return state.pending.id if _commit() else 0


func settle(id: int, report: Dictionary) -> bool:
	if not _registered(id) or not quote().error.is_empty():
		return false
	var event: Dictionary = TourBook.EVENTS.get(state.pending.get("event", ""), {})
	if not _valid_report(report, event) or not CareerGarage.valid_damage(plan(), report.damage[0]):
		return false
	return _result(report.winner, report.method, report.damage[0], report)


func forfeit(id: int, damage: Dictionary = {}) -> bool:
	if not _registered(id) or (not damage.is_empty() and not CareerGarage.valid_damage(plan(), damage)):
		return false
	return _result(1, "forfeit", damage, {})


func _registered(id: int) -> bool:
	return id > 0 and not state.is_empty() and state.pending.get("id") == id


static func _valid_report(report: Dictionary, event := {}) -> bool:
	if report.get("local_versus") != false or not report.get("winner") is int \
			or not report.get("damage") is Array or report.damage.size() != 2 or not report.damage[0] is Dictionary \
			or not report.get("metrics") is Array or report.metrics.size() != 2 or not report.metrics[0] is Dictionary \
			or not report.metrics[0].get("attacks") is int or report.metrics[0].attacks < 0:
		return false
	var control: Variant = report.metrics[0].get("control_s", 0.0)
	if not (control is int or control is float) or not is_finite(control) or control < 0:
		return false
	var objective: int = event.get("objective", CombatMatch.Objective.STANDARD)
	if report.get("objective", CombatMatch.Objective.STANDARD) != objective:
		return false
	match report.get("method"):
		"double_ko": return report.winner == -1
		"trade": return objective == CombatMatch.Objective.FIRST_DAMAGE and report.winner == -1
		"first_damage": return objective == CombatMatch.Objective.FIRST_DAMAGE and report.winner in [0, 1]
		"king": return objective == CombatMatch.Objective.KING and report.winner in [0, 1]
		"pit_ko": return event.get("pits", false) and report.winner in [0, 1]
		"ko", "decision": return report.winner in [0, 1]
	return false


func _result(winner: int, method: String, damage: Dictionary, report: Dictionary) -> bool:
	var division: String = state.division
	var rules: Dictionary = CareerTour.CLASSES[division]
	var step: int = team().step
	var retired := method == "forfeit"
	var wear := CareerGarage.wear(team(), state.pending.serials, damage, retired, state.development.staff)
	if not retired:
		state.development.made = 0
	var deal := CareerDeals.settle(state, plan(), report)
	var attacks: int = 0 if retired else report.metrics[0].attacks
	var event: Dictionary = TourBook.EVENTS.get(state.pending.get("event", ""), {})
	var title := event.is_empty() and step == 5 and winner == 0
	var bonus := 0
	var prize: int = event.get("purse", rules.purse) if winner == 0 else 65
	if retired:
		prize = 0
	var change := 8 if winner == 0 else (-2 if winner == 1 else 1)
	change = maxi(change, -state.rep)
	var rival: String = state.pending.rival
	var fixture := "%s   /   %s   vs   %s" % [L10n.t(division.capitalize()), L10n.t(event.get("name", CareerTour.STAGES[step])), CareerTour.RIVALS[rival].name]
	var news: String
	if event.is_empty():
		news = CareerTour.advance(division, team(), winner)
	else:
		team().invite = {"event": state.pending.event, "rival": rival, "winner": winner}
		CareerRivals.refit(team().rivals[rival], winner == 0, true)
		news = L10n.t("Invitation complete. Cup unchanged. %s changed setup and tactics.") % CareerTour.RIVALS[rival].name
	if title:
		change += 20
		prize += 350
		var next := CareerTour.next_class(division)
		if next != "" and next not in state.teams:
			state.teams[next] = CareerTour.new_season(next)
			bonus = rules.grant
			news += L10n.t(" %s unlocked in Hangar.") % L10n.t(next.capitalize())
	state.bouts += 1
	state.rep += change
	state.cash += prize + deal.pay + bonus
	var outcome := L10n.t("Victory") if winner == 0 else (L10n.t("Defeat") if winner == 1 else L10n.t("Draw"))
	state.last = {"headline": outcome + "   /   " + L10n.t(method.replace("_", " ").to_upper()),
		"news": news, "contract": deal.note, "fixture": fixture, "attacks": attacks,
		"prize": prize, "fee": deal.pay, "bonus": bonus, "rep": change, "wear": wear}
	if title and division == CareerTour.WORLD:
		state.last.world = true
		state.last.headline = L10n.t("WORLD CHAMPION")
		state.last.news = L10n.t("Heavyweight crown secured. Defend your title or race an earlier class from Hangar.")
	state.pending = {}
	return _commit()


# Exhibitions have no entry lock or interruption penalty. Tying a receipt to
# the starting revision prevents a repeated finished signal from paying twice.
func exhibition(revision: int, report: Dictionary) -> bool:
	if not idle() or revision != receipt_id() or not _valid_report(report):
		return false
	state.cash += LOAN_FEE
	state.last = {"headline": L10n.t("Loaner exhibition"), "fixture": L10n.t("Guest drive   /   Foundry"),
		"news": L10n.t("Appearance paid. Team parts and standings unchanged."),
		"contract": L10n.t("Exhibitions do not use an official contract date."), "attacks": report.metrics[0].attacks,
		"prize": LOAN_FEE, "fee": 0, "bonus": 0, "rep": 0, "wear": []}
	return _commit()
