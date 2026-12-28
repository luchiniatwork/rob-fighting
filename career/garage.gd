class_name CareerGarage
extends RefCounted
## Stock is append-only within each division. A serial is its index, not a
## blueprint part ID. A rebuilt plan can never restore or clone hardware.
const MIN_HP := 50
const MAX_PER_PART := 42 # More than any one valid machine can require.


static func price(id: String) -> int:
	return PartCatalog.PARTS[id].cost


static func repair_cost(item: Dictionary, staff := "") -> int:
	var base: float = price(item.part) * (100 - item.hp) * 0.007
	return ceili(base * (0.70 if staff == "mechanic" else 1.0))


static func count(stock: Array, id: String) -> int:
	return stock.filter(func(item: Dictionary) -> bool: return item.part == id).size()


static func buy(state: Dictionary, stock: Array, id: String) -> bool:
	if id not in PartCatalog.PARTS or state.cash < price(id) or count(stock, id) >= MAX_PER_PART:
		return false
	stock.append({"part": id, "hp": 100})
	state.cash -= price(id)
	return true


static func repair(state: Dictionary, stock: Array, serial: int) -> bool:
	if serial < 0 or serial >= stock.size():
		return false
	var cost := repair_cost(stock[serial], state.get("development", {}).get("staff", ""))
	if cost == 0 or cost > state.cash:
		return false
	stock[serial].hp = 100
	state.cash -= cost
	return true


static func quote(division: String, team: Dictionary, staff := "") -> Dictionary:
	var draft := RobotBlueprint.from_dict(team.plan)
	var error := CareerTour.entry_error(draft, division)
	var stock: Array = team.stock
	var serials := {}
	var missing := []
	var worn := []
	var parts_cost := 0
	var service := 0
	var blocked := false
	var used := {}
	for part in draft.parts:
		var best := -1
		for i in stock.size():
			if not used.has(i) and stock[i].part == part.definition:
				if best < 0 or stock[i].hp > stock[best].hp or (stock[i].hp == stock[best].hp
						and stock[i].get("sealed", false) and not stock[best].get("sealed", false)):
					best = i
		if best < 0:
			missing.append(part.definition)
			parts_cost += price(part.definition)
			continue
		used[best] = true
		serials[part.id] = best
		if stock[best].hp < 100:
			worn.append(best)
			service += repair_cost(stock[best], staff)
			blocked = blocked or stock[best].hp < MIN_HP
	if error.is_empty() and not missing.is_empty():
		error = L10n.t("Buy %d missing parts in Supply ($%d).") % [missing.size(), parts_cost]
	if error.is_empty() and blocked:
		error = L10n.t("Repair parts below %d%% in Service.") % MIN_HP
	return {"error": error, "serials": serials, "missing": missing, "worn": worn,
		"parts_cost": parts_cost, "service": service, "hardware_ready": missing.is_empty() and not blocked}


static func build(team: Dictionary, serials: Dictionary, brands: Array = []) -> RobotSpec:
	var spec := RobotAssembly.build(RobotBlueprint.from_dict(team.plan))
	if not spec:
		return null
	if spec.finish.sponsor not in brands:
		spec.finish.sponsor = ""
	# Only the disposable match spec is derated. The definition, workshop
	# preview and any other copy of this part keep their original armor.
	for part in spec.parts:
		part.armor *= team.stock[serials[part.id]].hp / 100.0
	return spec


static func valid_damage(draft: RobotBlueprint, damage: Dictionary) -> bool:
	if damage.size() != draft.parts.size():
		return false
	for part in draft.parts:
		var hit: Variant = damage.get(part.id)
		if not hit is Dictionary or hit.get("definition") != part.definition or not hit.get("lost") is bool:
			return false
		if not hit.get("hits", 0) is int or hit.get("hits", 0) < 0:
			return false
		if not (hit.get("damage") is float or hit.get("damage") is int) or not is_finite(hit.damage) \
				or hit.damage < 0 or hit.damage > PartCatalog.PARTS[part.definition].armor + 0.001:
			return false
	return true


static func wear(team: Dictionary, serials: Dictionary, damage: Dictionary, forfeit: bool, staff := "") -> Array:
	var rows := []
	for id in serials:
		var serial: int = serials[id]
		var item: Dictionary = team.stock[serial]
		var before: int = item.hp
		var hit: Dictionary = damage.get(id, {})
		var lost: bool = hit.get("lost", false)
		var points := ceili(100.0 * hit.get("damage", 0.0) / PartCatalog.PARTS[item.part].armor)
		var fatigue := 10 if forfeit else (1 if item.get("sealed", false) else 2)
		item.hp = 0 if lost else maxi(0, before - points - fatigue)
		rows.append({"serial": serial, "before": before, "hp": item.hp,
			"cost": repair_cost(item, staff), "part": item.part})
	return rows
