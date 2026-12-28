extends "res://tests/combat.gd"
## Synthetic valid damage reports isolate season behaviour from driving skill.
## The real campaign and management flow separately drive the production scene.


func _run() -> void:
	for number in [1, 2]:
		var store := CareerSave.new(number)
		if FileAccess.file_exists(store.path) or FileAccess.file_exists(store.mirror):
			push_error("Use a fresh XDG_DATA_HOME for tour tests")
			quit(1)
			return
	_rosters()
	var a := CareerTeam.new()
	var b := CareerTeam.new(2)
	_check(a.create("Jet") and b.create("Dust") and a.buy_missing() and b.buy_missing(), "two funded garages")
	_check(a.register(true) == 0, "reputation gates invitations")
	_play(a)
	var receipt := a.register(true)
	var invalid := _report(a, 0)
	_check(receipt > 0 and not a.settle(receipt, invalid), "no standard receipt against an invitation")
	invalid.method = "king"
	invalid.objective = CombatMatch.Objective.KING
	_check(a.settle(receipt, invalid) and not a.settle(receipt, invalid) and a.register(true) == 0
		and a.team().step == 1 and a.state.last.prize == TourBook.EVENTS.ring.purse, "one ring event outside standings")
	_check(a.team().rivals.zip.mark == 2 and a.team().rivals.zip.tactic != ArenaDriver.Tactic.PRESS, "guest changes tactics")
	for step in 5:
		_play(a)
		_play(b, 1 if step in [1, 2, 3] else 0)
		if step == 3:
			_check(b.team().step == CareerTour.CLOSED and b.next_season(), "elimination opens ladder season")
		var saved := a.state.duplicate(true)
		var standings := CareerTour.table(a.state.division, a.team())
		a.resume()
		b.resume()
		_check(a.state == saved and standings == CareerTour.table(a.state.division, a.team()), "no reroll %d" % step)
	_check(a.team().cups == 1 and a.state.teams.has("beetleweight") and a.team().fixtures.size() == 3
		and b.team().cups == 0 and b.team().season == 2 and not b.state.teams.has("beetleweight"), "independent promotion and seasons")
	var damaged := a.state.duplicate(true)
	damaged.teams.antweight.fixtures[0].winner = 8
	_check(not CareerSave.valid(damaged), "reject invented verdict")
	damaged = a.state.duplicate(true)
	damaged.teams.antweight.rivals.etch.reply = -2
	_check(not CareerSave.valid(damaged), "reject unknown counter")
	damaged = a.state.duplicate(true)
	damaged.teams.antweight.rivals.tilt.plan = RobotBlueprint.new().to_dict()
	_check(not CareerSave.valid(damaged), "reject illegal stored rival")
	_check(b.team().format == "ladder" and CareerTour.event_id("antweight", b.team()) == "edge", "alternate format and objective")
	for step in 4:
		_play(b)
	_check(b.rival_id() == "zip", "second season title challenges the refitted gatekeeper")
	_play(b)
	_check(b.team().cups == 1 and b.team().invite.is_empty(), "ladder title promotes independently")
	var id := b.register(true)
	var hit := _report(b, -1)
	hit.method = "trade"
	hit.objective = CombatMatch.Objective.FIRST_DAMAGE
	_check(id > 0 and b.settle(id, hit) and b.team().step == CareerTour.CLOSED and b.state.last.prize == 65
		and b.team().invite.winner == -1, "trade draw after the cup cannot re-award title")
	_check(b.next_season() and b.team().invite.is_empty() and b.register(true) > 0, "new invitation per season")
	b.resume()
	_check(b.interrupted and b.team().invite.winner == 1 and b.team().step == 0 and b.state.last.prize == 0,
		"interrupted invitation consumes only its own date")
	print("Career tour: %d failed" % failed)
	quit(1 if failed else 0)


func _rosters() -> void:
	for division in CareerTour.CLASSES:
		var team := CareerTour.new_season(division)
		for id in team.rivals:
			var build: Dictionary = team.rivals[id]
			var initial := build.duplicate(true)
			CareerRivals.refit(build, true, true)
			_check(not build.plan.tuning.is_empty() and build.reply != initial.reply and build.tactic != initial.tactic
				and CareerTour.entry_error(RobotBlueprint.from_dict(build.plan), division).is_empty(), division + " refit " + id)
			if division == "antweight" and id == "tilt":
				_check(build.plan.parts != initial.plan.parts, "full overhaul replaces legal hardware, not only tuning")
			CareerRivals.refit(build, false, true)
			_check(build.mark == 3 and CareerTour.entry_error(RobotBlueprint.from_dict(build.plan), division).is_empty(),
				division + " alternate " + id)
	var team := CareerTour.new_season("antweight")
	var pair := ["tilt", "etch"]
	var forward := CareerRivals.simulate(team, pair)
	_check(forward.winner >= 0 and CareerRivals.simulate(team, ["etch", "tilt"]).winner == 1 - forward.winner,
		"who wins does not depend on ordering")
	var temp: Dictionary = team.rivals.tilt
	team.rivals.tilt = team.rivals.etch
	team.rivals.etch = temp
	_check(CareerRivals.simulate(team, pair).winner == 1 - forward.winner, "swapping entrants alone reverses the result")


func _report(club: CareerTeam, outcome: int) -> Dictionary:
	return {"winner": outcome, "method": "ko", "local_versus": false, "metrics": [{"attacks": 3}, {}],
		"damage": [RobotCondition.new(RobotAssembly.build(club.plan())).snapshot(), {}]}


func _play(club: CareerTeam, outcome := 0) -> void:
	var id := club.register()
	_check(id > 0 and club.settle(id, _report(club, outcome)), "date %d" % id)
