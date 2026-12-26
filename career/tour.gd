class_name CareerTour
extends RefCounted
## The first seed is the gatekeeper. The other three race the player in a
## round-robin. Add divisions in promotion order, with their own kit and rules.
const CLASSES := {
	"antweight": {
		"circuit": "Wireworks Cup", "kit": "flipper", "rules": "Any legal build",
		"carbon": 0, "packs": 1, "powered": false, "purse": 180, "grant": 900,
		"roster": ["zip", "clamp", "tilt", "etch"],
		"sponsors": ["yard", "jack", "relay"],
	},
	"beetleweight": {
		"circuit": "Rivet Series", "kit": "drum", "rules": "2 carbon flanks, 2 packs and a powered weapon",
		"carbon": 2, "packs": 2, "powered": true, "purse": 255, "grant": 0,
		"roster": ["latch", "shear", "twin", "gale"],
		"sponsors": ["depot", "rotor", "radio"],
	},
}
const RIVALS := {
	"zip": {"name": "Zipline", "kit": "wedge", "scout": "Sprint wedge. Time the lift as it closes. It cannot self-right."},
	"clamp": {"name": "Lockjaw", "kit": "plow", "scout": "Slow tug drives win shoving matches. Outrun them and turn in from behind."},
	"tilt": {"name": "Tilt Shift", "kit": "flipper", "scout": "Wait for the jack to miss, then attack during its reload."},
	"etch": {"name": "Etch Lab", "kit": "drum", "scout": "The drum launches on contact. Dodge the narrow nose and cut inside."},
	"latch": {"name": "Latchkey", "kit": "flick", "scout": "Sprint flipper. Bait a charge, brake and turn into the exposed drives."},
	"shear": {"name": "Cold Shear", "kit": "bar", "scout": "Wide bar spinner. Rush before spin-up or strike from the rear."},
	"twin": {"name": "Double Cut", "kit": "saw", "scout": "Twin saws and a flame jet. Break contact before heat builds up."},
	"gale": {"name": "Gale Force", "kit": "turbine", "scout": "High-thrust drum. Keep moving across its nose and go for a wheel."},
}
const STAGES := ["Qualifier", "League 1 / 3", "League 2 / 3", "League 3 / 3", "Playoff", "Title bout", "Season closed"]
const PLAYER := "team"
const CLOSED := 6


static func kit(kind: String, division: String) -> RobotBlueprint:
	var draft := _design(kind, division)
	# The higher circuit requires redundant power. This is real hardware,
	# with mass, a price and an independent damageable supply in combat.
	if CLASSES[division].packs > 1:
		draft.place("cell", Vector2i(2, 6))
	return draft


static func _design(kind: String, division: String) -> RobotBlueprint:
	if kind in RobotBlueprint.PRESETS:
		return RobotBlueprint.starter(kind, division)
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
	var powered := false
	var carbon := 0
	var packs := 0
	for part in report.records:
		packs += int(part.function == "power")
		carbon += int(part.definition == "composite")
		powered = powered or (part.function == "weapon" and part.power_w > 0)
	var rules: Dictionary = CLASSES[division]
	if carbon < rules.carbon or (rules.powered and not powered):
		return "Requires " + rules.rules + "."
	if packs < rules.packs:
		return "Fit a second battery. Try a Mini pack on row 7."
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
