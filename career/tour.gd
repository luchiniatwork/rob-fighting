class_name CareerTour
extends RefCounted
## The first seed is the gatekeeper. The other three race the player in a
## round-robin. Add divisions in promotion order, with their own kit and rules.
const CLASSES := TourBook.CLASSES
const RIVALS := TourBook.RIVALS
const WORLD := "heavyweight"
const STAGES := ["Qualifier", "League 1 / 3", "League 2 / 3", "League 3 / 3", "Playoff", "Title bout", "Season closed"]
const PLAYER := "team"
const CLOSED := 6


static func kit(kind: String, division: String) -> RobotBlueprint:
	var draft := _design(kind, division)
	match division:
		"beetleweight":
			draft.place("cell", Vector2i(2, 6))
		"featherweight":
			_refit(draft, "cleat", "pulse")
		"lightweight":
			_refit(draft, "drive", "pack")
			draft.place("pulse", Vector2i(2, 6))
			if kind not in ["saw", "duet"]:
				# A separate post on the leading edge, not a fake second group.
				if draft.part_at(Vector2i(1, 0)).is_empty():
					draft.place("brace", Vector2i(1, 0))
				draft.attach("flame", draft.place("port", Vector2i.ZERO), "tip", 2)
		"middleweight":
			_refit(draft, "torque", "pack")
			draft.place("cage", Vector2i(2, 6))
		WORLD:
			_refit(draft, "cleat", "pulse")
			draft.place("cell", Vector2i(2, 5))
			for x in [0, 5]:
				draft.place("cleat", Vector2i(x, 4))
	return draft


static func _refit(draft: RobotBlueprint, drive: String, power: String) -> void:
	for part in draft.parts:
		match part.definition:
			"drive", "sprint", "torque": part.definition = drive
			"pack": part.definition = power
			"plate", "composite": part.definition = "flex"


static func _design(kind: String, division: String) -> RobotBlueprint:
	if kind in RobotBlueprint.PRESETS:
		return RobotBlueprint.starter(kind, division)
	if kind == "duet":
		var pair := RobotBlueprint.starter("hammer", division)
		pair.display_name = "Cross Talk"
		pair.remove(pair.part_at(Vector2i(2, 0)).id)
		var post := pair.place("duplex", Vector2i(2, 0))
		pair.attach("saw", post, "left")
		pair.attach("flame", post, "right", 2)
		return pair
	if kind == "plow":
		var plow := RobotBlueprint.starter("wedge", division)
		plow.display_name = "Towline"
		for part in plow.parts:
			if part.definition == "sprint":
				part.definition = "torque"
		return plow
	var draft := RobotBlueprint.starter("flipper", division)
	draft.display_name = {"drum": "Rivet", "flick": "Snapback", "bar": "Windmill", "turbine": "Typhoon"}[kind]
	for part in draft.parts:
		if part.definition == "plate":
			part.definition = "composite"
		if part.definition == "drive":
			if kind == "flick":
				part.definition = "sprint"
			elif kind == "turbine":
				part.definition = "torque"
	if kind != "flick":
		draft.remove(draft.part_at(Vector2i(2, 1)).id)
		draft.remove(draft.part_at(Vector2i(2, 0)).id)
		if kind == "bar":
			draft.place("horizontal", Vector2i(1, 0))
		else:
			draft.place("vertical", Vector2i(2, 0))
	return draft


static func entry_error(draft: RobotBlueprint, division: String) -> String:
	if draft.division != division:
		return "Wrong division."
	var report := BlueprintValidator.check(draft)
	if not report.errors.is_empty():
		return report.errors[0]
	var groups := {}
	var counts := {}
	var drives := Vector2i.ZERO
	var packs := 0
	for part in report.records:
		packs += int(part.function == "power")
		counts[part.definition] = counts.get(part.definition, 0) + 1
		if part.function == "drive":
			drives[0 if part.transform.origin.x < 0 else 1] += 1
		if part.function == "weapon" and part.power_w > 0:
			groups[part.group] = true
	var rules: Dictionary = CLASSES[division]
	for id in rules.get("fit", {}):
		if counts.get(id, 0) < rules.fit[id]:
			return "Requires " + rules.rules + "."
	if (division != "antweight" and groups.is_empty()) or (division == "lightweight" and groups.size() < 2) \
			or (division == WORLD and mini(drives.x, drives.y) < 2):
		return "Requires " + rules.rules + "."
	if packs < rules.packs:
		return "Fit a second battery on a free pair of cells."
	return ""


static func new_season(division: String) -> Dictionary:
	var records := {PLAYER: [0, 0, 0]}
	for id in CLASSES[division].roster:
		records[id] = [0, 0, 0]
	return {"plan": kit(CLASSES[division].kit, division).to_dict(), "stock": [],
		"season": 1, "step": 0, "league": [], "cups": 0, "records": records}


static func next_class(division: String) -> String:
	var index := CLASSES.keys().find(division) + 1
	return CLASSES.keys()[index] if index < CLASSES.size() else ""


# Longer rosters rotate through the three league seats year by year.
static func field(division: String, season: int) -> Array:
	var roster: Array = CLASSES[division].roster
	var first := ((season - 1) * 3) % (roster.size() - 1)
	var entrants := [roster.front()]
	for i in 3:
		entrants.append(roster[1 + (first + i) % (roster.size() - 1)])
	return entrants


# Each league week the two idle rivals meet as well. Rotation by season
# makes the background fixtures deterministic across loads, not re-rollable.
static func side_fixture(division: String, season: int, week: int) -> Array:
	var pair := field(division, season).slice(1)
	pair.remove_at(week)
	if (season + week) % 2 == 0:
		pair.reverse()
	return pair


static func table(division: String, team: Dictionary) -> Array:
	var points := {PLAYER: 0}
	var seeds := [PLAYER]
	for id in field(division, team.season).slice(1):
		points[id] = 0
		seeds.append(id)
	for week in team.league.size():
		var winner: int = team.league[week]
		points[PLAYER] += 1 if winner == -1 else 3 * int(winner == 0)
		points[seeds[week + 1]] += 1 if winner == -1 else 3 * int(winner == 1)
		points[side_fixture(division, team.season, week)[0]] += 3
	var rows := []
	for id in seeds:
		rows.append({"id": id, "points": points[id], "seed": seeds.find(id)})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.points > b.points if a.points != b.points else a.seed < b.seed)
	return rows


static func opponent(division: String, team: Dictionary, step: int) -> String:
	if step < 4:
		return field(division, team.season)[step]
	if step >= CLOSED or team.league.size() < 3:
		return ""
	var rivals := []
	for row in table(division, team):
		if row.id != PLAYER:
			rivals.append(row.id)
	return rivals[1] if step == 4 else rivals[0]


static func advance(division: String, team: Dictionary, winner: int) -> String:
	var step: int = team.step
	var rival := opponent(division, team, step)
	_record(team, PLAYER, rival, winner)
	if step in [1, 2, 3]:
		var pair := side_fixture(division, team.season, step - 1)
		_record(team, pair[0], pair[1], 0)
		team.league.append(winner)
		team.step += 1
		if step == 3:
			if 0 not in team.league or table(division, team).back().id == PLAYER:
				team.step = CLOSED
				return "Missed the cut. Start a new season."
			return "Playoff berth secured."
		return "%s beat %s in the other fixture." % [RIVALS[pair[0]].name, RIVALS[pair[1]].name]
	if winner == -1:
		return "Double KO. Replay this round."
	if winner == 1:
		if step == 0:
			return "Regroup and retry the qualifier."
		team.step = CLOSED
		return "Eliminated. Start a new season."
	team.step += 1
	if team.step == CLOSED:
		team.cups += 1
		return CLASSES[division].circuit + " champion!"
	return "Through to the league." if step == 0 else "Through to the title bout."


static func _record(team: Dictionary, left: String, right: String, winner: int) -> void:
	team.records[left][2 if winner == -1 else winner] += 1
	team.records[right][2 if winner == -1 else 1 - winner] += 1
