class_name FreeSetup
extends RefCounted
## One setup per mode. Keep choices after an early exit, but never carry
## damage or an unfinished score into a new fixture.
const CLOCKS := [180, 120, 60]
const COUNTS := [10, 5, 15]
const FORMATS := ["Single game", "First to 2   /   Best of 3", "First to 3   /   Best of 5"]
var local: bool
var picks: Array[String] = ["flipper", "wedge"]
var format := 0
var skill := ArenaDriver.Skill.CLUB
var venue := FoundryArena.Venue.FOUNDRY
var hazards := false
var clock := 0
var count := 0


func _init(local_versus: bool) -> void:
	local = local_versus


func build(desk: FreeDesk, library: FreeLibrary, start: Callable) -> void:
	for side in 2:
		var tint: Color = FightHud.TEAM[side]
		var column := desk.column()
		var tag := "01    /    PLAYER 1" if not side else ("02    /    PLAYER 2" if local else "02    /    CPU")
		desk.label(column, tag, tint, 18)
		if library.copy(picks[side]) == null:
			picks[side] = "flipper" if not side else "wedge"
		var selector := desk.picker(column, library, "Robot%d" % side, picks[side], false, tint,
			func(id: String): picks[side] = id)
		if side == 0:
			selector.grab_focus()
	var rules := desk.column(352)
	desk.label(rules, "03    /    BOUT RULES", WorkshopView.MINT, 18)
	if local:
		desk.note(rules, "One pad drives P2. Two pads split P1 / P2. Both keyboard lanes stay live.")
	else:
		desk.option(rules, "Skill", ["AI   /   Rookie", "AI   /   Club", "AI   /   Ace"], skill,
			func(value: int): skill = value as ArenaDriver.Skill)
	desk.option(rules, "Venue", ["Foundry   /   Open floor", "Breakwater   /   Twin piers"], venue,
		func(value: int): venue = value as FoundryArena.Venue)
	desk.option(rules, "Hazards", ["Hazards   /   Off", "Hazards   /   Floor rams"], int(hazards),
		func(value: int): hazards = bool(value))
	desk.option(rules, "Clock", ["Clock   /   3:00", "Clock   /   2:00", "Clock   /   1:00"], clock,
		func(value: int): clock = value)
	desk.option(rules, "Count", ["Count-out   /   10 s", "Count-out   /   5 s", "Count-out   /   15 s"], count,
		func(value: int): count = value)
	desk.option(rules, "Format", FORMATS, format, func(value: int): format = value)
	desk.space(rules)
	desk.action(rules, "Start", "  Start bout   ›", start, true)
	desk.footer.text = "Division caps apply.   /   Gold floor rams launch on contact.   /   Three judges decide at the horn."


func fixture(library: FreeLibrary) -> FreeSeries:
	return FreeSeries.new(library.copy(picks[0]), library.copy(picks[1]), local, format + 1)


func configure(bout: CombatMatch) -> void:
	bout.difficulty = skill
	bout.venue = venue
	bout.hazards = hazards
	bout.duration_s = CLOCKS[clock]
	bout.count_s = COUNTS[count]
