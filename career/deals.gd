class_name CareerDeals
extends RefCounted
## A single team-wide contract. Eligibility for equipment and action bonuses is
## deliberately measured at settlement against the registered machine and P1.
const OFFERS := SponsorBook.OFFERS
const COOLDOWN := 2


static func available(state: Dictionary) -> Array:
	var ids: Array = CareerTour.CLASSES[state.division].sponsors.duplicate()
	var retained: String = state.deal.get("id", state.renew)
	if retained != "" and retained not in ids:
		ids.append(retained)
	return ids


static func signing(state: Dictionary, id: String, performance := false) -> int:
	return OFFERS[id].sign + (60 if not performance and state.renew == id else 0)


static func fee(id: String, performance: bool) -> int:
	return OFFERS[id].fee + (45 if performance else 0)


static func sign(state: Dictionary, id: String, performance := false) -> bool:
	if performance and state.renew != id:
		return false
	if not state.deal.is_empty() or not id in available(state) or state.cooldown.has(id):
		return false
	state.cash += signing(state, id, performance)
	state.deal = {"id": id, "played": 0, "met": 0, "performance": performance}
	state.renew = ""
	return true


static func progress(deal: Dictionary) -> String:
	if deal.is_empty():
		return "Unsigned"
	var offer: Dictionary = OFFERS[deal.id]
	return "%s   /   Targets  %d of %d   ·   Bouts  %d of %d" % [offer.name, deal.met, offer.target, deal.played, offer.term]


static func equipped(offer: Dictionary, draft: RobotBlueprint) -> bool:
	if offer.has("both"):
		var groups := {}
		for part in draft.parts:
			var def: Dictionary = PartCatalog.PARTS[part.definition]
			if def.function == "weapon" and def.has("watts"):
				groups[part.group] = true
		return groups.size() == 2
	return not offer.has("part") or draft.parts.any(func(part: Dictionary) -> bool: return part.definition == offer.part)


static func _met(offer: Dictionary, draft: RobotBlueprint, report: Dictionary) -> bool:
	if report.is_empty() or not equipped(offer, draft):
		return false
	var facts: Dictionary = report.metrics[0]
	if facts.attacks < offer.get("attacks", 0) or facts.get("control_s", 0.0) < offer.get("control", 0):
		return false
	if offer.has("ko") and (report.method != "ko" or report.winner != 0):
		return false
	if offer.has("win") and report.winner != 0:
		return false
	var groups := {}
	for part in draft.parts:
		var entry: Dictionary = report.damage[0][part.id]
		if offer.has("intact") and entry.lost:
			return false
		if entry.get("hits", 0) > 0 and PartCatalog.PARTS[part.definition].function == "weapon":
			groups[part.group] = true
			if offer.has("hit") and part.definition == offer.part:
				return true
	return not offer.has("hit") and (not offer.has("both") or groups.size() == 2)


static func settle(state: Dictionary, draft: RobotBlueprint, report: Dictionary) -> Dictionary:
	for id in state.cooldown.keys():
		state.cooldown[id] -= 1
		if state.cooldown[id] == 0:
			state.cooldown.erase(id)
	var deal: Dictionary = state.deal
	if deal.is_empty():
		return {"pay": 0, "note": "Unsigned. Compare offers at Sponsors."}
	var offer: Dictionary = OFFERS[deal.id]
	var eligible := _met(offer, draft, report)
	deal.played += 1
	deal.met += int(eligible)
	var note := "This bout: target met. " if eligible else "This bout: missed target. "
	note += progress(deal)
	if deal.played >= offer.term:
		if deal.met >= offer.target:
			state.renew = deal.id
			note += "\nRenew: +$60 now or +$45 per target. Or switch."
		else:
			state.cooldown[deal.id] = COOLDOWN
			note += "\nContract lost. No new offer from this sponsor for %d bouts." % COOLDOWN
		state.deal = {}
	return {"pay": fee(deal.id, deal.get("performance", false)) if eligible else 0, "note": note}
