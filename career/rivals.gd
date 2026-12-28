class_name CareerRivals
extends RefCounted
## Off-camera contests use both assembled entrants, not a scheduled winner.
## Freeze each forecast at the bell; later refits never recalculate old points.
const COUNTERS := {
	"flipper": ["wedge", "vertical"], "vertical": ["wedge", "hammer"],
	"horizontal": ["vertical", "flipper"], "saw": ["horizontal", "hammer"],
	"hammer": ["lifter", "vertical"], "lifter": ["saw", "horizontal"],
	"wedge": ["horizontal", "hammer"],
}


static func roster(division: String) -> Dictionary:
	var builds := {}
	for id in TourBook.CLASSES[division].roster:
		var entry: Dictionary = TourBook.RIVALS[id]
		var plan := CareerTour.kit(entry.kit, division)
		plan.display_name = entry.name
		builds[id] = {"plan": plan.to_dict(), "tactic": entry.get("tactic", ArenaDriver.Tactic.PRESS),
			"reply": entry.reply, "mark": 1}
	return builds


static func simulate(team: Dictionary, pair: Array) -> Dictionary:
	var specs := []
	for id in pair:
		specs.append(RobotAssembly.build(RobotBlueprint.from_dict(team.rivals[id].plan)))
	var ratings := []
	for i in 2:
		var id: String = pair[i]
		ratings.append(_rating(specs[i], specs[1 - i], team.rivals[id].tactic, team.records[id]))
	return {"pair": pair, "ratings": ratings, "winner": verdict(ratings)}


static func verdict(ratings: Array) -> int:
	if ratings[0] == ratings[1]:
		return -1
	return 0 if ratings[0] > ratings[1] else 1


static func _rating(bot: RobotSpec, rival: RobotSpec, tactic: int, record: Array) -> int:
	var armor := 0.0
	var tools := 0
	for part in bot.parts:
		armor += part.armor
		tools += int(part.weapon != "")
	var score := roundi(bot.top_speed + bot.acceleration * 0.5 + armor / 28.0) + tools * 2
	if String(rival.weapon) in COUNTERS.get(String(bot.weapon), []):
		score += 9
	match tactic:
		ArenaDriver.Tactic.FLANK: score += 4 if bot.top_speed >= rival.top_speed else 1
		ArenaDriver.Tactic.COUNTER: score += 5 if rival.acceleration >= bot.acceleration else 2
		ArenaDriver.Tactic.CYCLE: score += 4 if bot.weapon in [&"hammer", &"vertical"] else 1
		ArenaDriver.Tactic.PRESS: score += 3 if bot.mass >= rival.mass else 1
	return score + clampi(record[0] - record[1], -3, 3)


# Refits retain the team's weapon identity. Change gearing and tyres on the
# real drive IDs; current limits can prohibit short gearing on a full deck.
static func refit(build: Dictionary, traction: bool, retrain: bool) -> void:
	var plan := RobotBlueprint.from_dict(build.plan)
	var tyre := "lug" if traction else "slick"
	var gear := "short" if traction else "tall"
	if not plan.tuning.is_empty() and plan.tuning.values().front().tyre == tyre:
		tyre = "slick" if traction else "lug"
		gear = "tall" if traction else "short"
	for part in plan.parts:
		if PartCatalog.PARTS[part.definition].function == "drive":
			plan.tuning[part.id] = {"gear": gear, "tyre": tyre}
	if not CareerTour.entry_error(plan, plan.division).is_empty():
		for setting in plan.tuning.values():
			setting.gear = "stock"
	if not CareerTour.entry_error(plan, plan.division).is_empty():
		return
	if retrain:
		_overhaul(plan)
	build.plan = plan.to_dict()
	build.mark += 1
	build.reply = (build.reply + 1) % RivalRead.Reply.size()
	if retrain:
		build.tactic = (build.tactic + 1) % ArenaDriver.Tactic.size()


# During a longer break, try one stock replacement as a complete set.
# Keep paired motors symmetric and preserve every instance and socket ID.
static func _overhaul(plan: RobotBlueprint) -> void:
	for original in TourBook.REFITS:
		var installed: Array = plan.parts.filter(func(part: Dictionary) -> bool: return part.definition == original)
		if installed.is_empty():
			continue
		for part in installed:
			part.definition = TourBook.REFITS[original]
		if CareerTour.entry_error(plan, plan.division).is_empty():
			return
		for part in installed:
			part.definition = original


static func valid(division: String, team: Dictionary) -> bool:
	var ids: Array = TourBook.CLASSES[division].roster
	if not team.get("rivals") is Dictionary or team.rivals.size() != ids.size():
		return false
	for id in ids:
		var build: Variant = team.rivals.get(id)
		if not build is Dictionary or not build.get("mark") is int or build.mark < 1 \
				or build.get("tactic") not in ArenaDriver.Tactic.values() or build.get("reply") not in RivalRead.Reply.values():
			return false
		var plan := RobotBlueprint.from_dict(build.get("plan"))
		if not plan or plan.finish.sponsor != "" or not CareerTour.entry_error(plan, division).is_empty():
			return false
	if not team.get("fixtures") is Array or team.fixtures.size() != team.league.size():
		return false
	for week in team.fixtures.size():
		var result: Variant = team.fixtures[week]
		if not result is Dictionary or result.get("pair") != CareerTour.side_fixture(division, team.season, week) \
				or not result.get("ratings") is Array or result.ratings.size() != 2:
			return false
		for score in result.ratings:
			if not score is int or score < 0 or score > 10000:
				return false
		if result.get("winner") != verdict(result.ratings):
			return false
	return true
