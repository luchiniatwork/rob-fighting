class_name FreeSetup
extends RefCounted
## One setup per mode. Keep choices after an early exit, but never carry
## damage or an unfinished score into a new fixture.
const CLOCKS := [180, 120, 60]
const COUNTS := [10, 5, 15]
const OBJECTIVES := ["Standard   /   KO or decision", "First blood   /   Damage", "King   /   Claim the centre"]
const HINTS := [
	"Keep moving. Disable your rival through the count for a knockout.",
	"First to damage a rival wins. Hazards don’t count. Same-tick trade: draw.",
	"Bank 5 s mobile and alone in the dotted ring. Chassis centres count.",
]
const FORMATS := ["Single game", "First to 2   /   Best of 3", "First to 3   /   Best of 5"]
var local: bool
var picks: Array[String] = ["flipper", "wedge"]
var format := 0
var skill := ArenaDriver.Skill.CLUB
var tactic := ArenaDriver.Tactic.PRESS
var venue := FoundryArena.Venue.FOUNDRY
var hazards := false
var drums := false
var pits := false
var gates := false
var objective := CombatMatch.Objective.STANDARD
var clock := 0
var count := 0


func _init(local_versus: bool) -> void:
	local = local_versus


func build(desk: FreeDesk, library: FreeLibrary, start: Callable) -> void:
	for side in 2:
		var tint: Color = FightHud.TEAM[side]
		var column := desk.column()
		var tag := L10n.t("01    /    PLAYER 1") if not side else (L10n.t("02    /    PLAYER 2") if local else "02    /    CPU")
		desk.label(column, tag, tint, 18)
		if not library.can_enter(picks[side]):
			picks[side] = "flipper" if not side else "wedge"
		var selector := desk.picker(column, library, "Robot%d" % side, picks[side], false, tint,
			func(id: String): picks[side] = id)
		if side == 0:
			selector.grab_focus()
			desk.option(column, "Terrain", [L10n.t("Track   /   Solid deck"), L10n.t("Track   /   End pits"),
				L10n.t("Track   /   Sliding gates"), L10n.t("Track   /   Pits + gates")], int(pits) + 2 * int(gates),
				func(value: int):
					pits = value in [1, 3]
					gates = value in [2, 3])
			desk.note(column, L10n.t("Both ends: a fall past the red lip is a KO. Striped gates push without scoring."))
		else:
			var hint := desk.note(column, L10n.t(HINTS[objective]))
			var selector_rules := desk.option(column, "Objective", L10n.choices(OBJECTIVES), objective,
				func(value: int):
					objective = value as CombatMatch.Objective
					hint.text = L10n.t(HINTS[value]))
			column.move_child(selector_rules, hint.get_index())
	var rules := desk.column(352)
	desk.label(rules, L10n.t("03    /    BOUT RULES"), WorkshopView.MINT, 18)
	if local:
		desk.note(rules, L10n.t("One pad drives P2. Two pads split P1 / P2. Both keyboard lanes stay live."))
	else:
		desk.option(rules, "Skill", [L10n.t("AI   /   Rookie"), L10n.t("AI   /   Club"), L10n.t("AI   /   Ace")], skill,
			func(value: int): skill = value as ArenaDriver.Skill)
		desk.option(rules, "Tactic", [L10n.t("Press   /   Chase"), L10n.t("Flank   /   Hunt drives"),
			L10n.t("Counter   /   Wait and rush"), L10n.t("Cycle   /   Hit and retreat")], tactic,
			func(value: int): tactic = value as ArenaDriver.Tactic)
	desk.option(rules, "Venue", [L10n.t("Foundry   /   Open floor"), L10n.t("Breakwater   /   Twin piers"), L10n.t("Switchyard   /   Raked corners")], venue,
		func(value: int): venue = value as FoundryArena.Venue)
	desk.option(rules, "Hazards", [L10n.t("Hazards   /   Off"), L10n.t("Hazards   /   Floor rams"),
			L10n.t("Hazards   /   Side drums"), L10n.t("Hazards   /   Rams + drums")], int(hazards) + 2 * int(drums),
		func(value: int):
			hazards = value in [1, 3]
			drums = value in [2, 3])
	desk.option(rules, "Clock", [L10n.t("Clock   /   3:00"), L10n.t("Clock   /   2:00"), L10n.t("Clock   /   1:00")], clock,
		func(value: int): clock = value)
	desk.option(rules, "Count", [L10n.t("Count-out   /   10 s"), L10n.t("Count-out   /   5 s"), L10n.t("Count-out   /   15 s")], count,
		func(value: int): count = value)
	desk.option(rules, "Format", L10n.choices(FORMATS), format, func(value: int): format = value)
	desk.space(rules)
	desk.action(rules, "Start", L10n.t("  Start bout   ›"), start, true)
	desk.footer.text = L10n.t("Gold rams launch. Red drums cut.   /   KO first, then objective, then 3 judges at time. Double KO: draw.")


func fixture(library: FreeLibrary) -> FreeSeries:
	if not library.can_enter(picks[0]) or not library.can_enter(picks[1]):
		return null
	return FreeSeries.new(library.copy(picks[0]), library.copy(picks[1]), local, format + 1)


func configure(bout: CombatMatch) -> void:
	bout.difficulty = skill
	bout.tactic = tactic
	bout.reply = [RivalRead.Reply.CUT_LEFT, RivalRead.Reply.CUT_RIGHT,
		RivalRead.Reply.BRACE, RivalRead.Reply.GIVE_GROUND][tactic]
	bout.venue = venue
	bout.hazards = hazards
	bout.drums = drums
	bout.pits = pits
	bout.gates = gates
	bout.objective = objective
	bout.duration_s = CLOCKS[clock]
	bout.count_s = COUNTS[count]
