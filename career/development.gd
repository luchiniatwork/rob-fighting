class_name CareerDevelopment
extends RefCounted
## Team-wide improvements, division-local production. No recurring expenses,
## passive healing or hidden combat modifiers. One specialist on payroll.
const PROJECTS := {
	"bench": {"name": "Build machine bay", "cost": 180, "effect": "Facility · Make one part per date after research."},
	"patterns": {"name": "Research tooling", "cost": 120, "requires": "bench", "effect": "R&D · Make plan parts for 65% of list."},
	"press": {"name": "Add a press", "cost": 260, "requires": "patterns", "effect": "Facility · Two parts per date instead of one."},
	"seals": {"name": "Research seals", "cost": 145, "effect": "R&D · Unlock service upgrades for owned parts."},
	"mechanic": {"name": "Recruit mechanic", "cost": 190, "staff": true, "effect": "Staff · Repairs 30% cheaper, all garages."},
	"maker": {"name": "Recruit machinist", "cost": 175, "staff": true, "effect": "Staff · Make parts for 45% instead of 65%."},
}
const SEAL_COST := 15


static func initial() -> Dictionary:
	return {"projects": [], "staff": "", "made": 0}


static func remaining(dev: Dictionary) -> int:
	return (2 if "press" in dev.projects else 1) - dev.made


static func valid(dev: Variant) -> bool:
	if not dev is Dictionary or not dev.get("projects") is Array or dev.get("staff") not in ["", "mechanic", "maker"] \
			or not dev.get("made") is int or dev.made < 0 or dev.made > 2:
		return false
	for id in dev.projects:
		if id not in PROJECTS or dev.projects.count(id) != 1 or PROJECTS[id].has("staff"):
			return false
		if PROJECTS[id].has("requires") and PROJECTS[id].requires not in dev.projects:
			return false
	return remaining(dev) >= 0 and (dev.made == 0 or "patterns" in dev.projects)


static func obstacle(dev: Dictionary, id: String) -> String:
	if id not in PROJECTS:
		return L10n.t("Unknown project")
	if dev.staff == id or id in dev.projects:
		return L10n.t("Active")
	var project: Dictionary = PROJECTS[id]
	if project.has("requires") and project.requires not in dev.projects:
		return L10n.t("Build bay first") if project.requires == "bench" else L10n.t("Need tooling")
	return ""


static func fund(state: Dictionary, id: String) -> bool:
	var dev: Dictionary = state.development
	if obstacle(dev, id) != "" or PROJECTS[id].cost > state.cash:
		return false
	state.cash -= PROJECTS[id].cost
	if PROJECTS[id].has("staff"):
		dev.staff = id
	else:
		dev.projects.append(id)
	return true


static func production_cost(dev: Dictionary, id: String) -> int:
	return ceili(CareerGarage.price(id) * (0.45 if dev.staff == "maker" else 0.65))


static func make(state: Dictionary, team: Dictionary, id: String) -> bool:
	var dev: Dictionary = state.development
	if "patterns" not in dev.projects or remaining(dev) <= 0 or id not in PartCatalog.PARTS \
			or CareerGarage.count(team.stock, id) >= CareerGarage.MAX_PER_PART:
		return false
	if not team.plan.parts.any(func(part: Dictionary) -> bool: return part.definition == id):
		return false
	var cost := production_cost(dev, id)
	if cost > state.cash:
		return false
	state.cash -= cost
	dev.made += 1
	team.stock.append({"part": id, "hp": 100})
	return true


static func upgrade_cost(team: Dictionary, invoice: Dictionary) -> int:
	var cost := 0
	for serial in invoice.serials.values():
		if not team.stock[serial].get("sealed", false):
			cost += SEAL_COST
	return cost


static func upgrade(state: Dictionary, team: Dictionary, invoice: Dictionary) -> bool:
	if "seals" not in state.development.projects or not invoice.error.is_empty():
		return false
	var cost := upgrade_cost(team, invoice)
	if cost <= 0 or cost > state.cash:
		return false
	state.cash -= cost
	for serial in invoice.serials.values():
		team.stock[serial].sealed = true
	return true
