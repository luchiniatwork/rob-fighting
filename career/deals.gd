class_name CareerDeals
extends RefCounted
## Two team-wide seats. The first preserves v1/v2 deal and renewal fields.
## Eligibility uses actual equipment and P1 actions, never the painted badge.
const OFFERS := SponsorBook.OFFERS
const COOLDOWN := 2
const SEATS := {"deal": "renew", "partner": "extension"}


static func active(state: Dictionary) -> Array:
	var deals := []
	for seat in SEATS:
		if not state.get(seat, {}).is_empty():
			deals.append(state[seat])
	return deals


static func renewals(state: Dictionary) -> Array:
	var ids := []
	for key in SEATS.values():
		if state.get(key, "") != "":
			ids.append(state[key])
	return ids


static func sector(id: String) -> String:
	return "Technical" if id in SponsorBook.TECH else "Publicity"


static func available(state: Dictionary) -> Array:
	var ids: Array = CareerTour.CLASSES[state.division].sponsors.duplicate()
	var retained := renewals(state)
	for deal in active(state):
		retained.append(deal.id)
	for id in retained + SponsorBook.NATIONAL.keys():
		if id not in ids:
			ids.append(id)
	return ids


static func obstacle(state: Dictionary, id: String) -> String:
	if id not in available(state):
		return L10n.t("Not offered")
	for deal in active(state):
		if id == deal.id:
			return L10n.t("Signed")
		if sector(id) == sector(deal.id):
			return L10n.t("Conflicts: ") + OFFERS[deal.id].name
	if id in state.cooldown:
		return L10n.t("Lost / wait %d bouts") % state.cooldown[id]
	if id not in CareerTour.CLASSES[state.division].sponsors and id not in renewals(state):
		var needed: int = SponsorBook.NATIONAL[id]
		if state.get("rep", 0) < needed:
			return L10n.t("Unlock at %d REP") % needed
	return ""


static func signing(state: Dictionary, id: String, performance := false) -> int:
	return OFFERS[id].sign + (60 if id in renewals(state) else 0) - (60 if performance else 0)


static func fee(id: String, performance: bool) -> int:
	return OFFERS[id].fee + (45 if performance else 0)


static func renewal_for(state: Dictionary, id: String) -> String:
	for previous in renewals(state):
		if sector(previous) == sector(id):
			return previous
	return ""


static func sign(state: Dictionary, id: String, performance := false, counter := false) -> bool:
	if obstacle(state, id) != "" or (performance and id not in renewals(state)) or (counter and id in renewals(state)):
		return false
	# Only displace the renewal in this category. Preserve an unclaimed
	# renewal even when the first new deal takes the main seat.
	var by_target := performance or counter
	state.cash += signing(state, id, by_target)
	var seat := "deal"
	var previous := renewal_for(state, id)
	if not state.deal.is_empty() or (previous != "" and state.get("extension", "") == previous):
		seat = "partner"
	elif previous == "" and state.renew != "":
		state.extension = state.renew
	state[seat] = {"id": id, "played": 0, "met": 0, "performance": by_target}
	state[SEATS[seat]] = ""
	return true


static func progress(deal: Dictionary) -> String:
	if deal.is_empty():
		return L10n.t("Unsigned")
	var offer: Dictionary = OFFERS[deal.id]
	return L10n.t("%s   /   Targets  %d of %d   ·   Bouts  %d of %d") % [offer.name, deal.met, offer.target, deal.played, offer.term]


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
	if offer.has("ko") and (report.method not in ["ko", "pit_ko"] or report.winner != 0):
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
	var total := 0
	var notes := PackedStringArray()
	for seat in SEATS:
		var deal: Dictionary = state.get(seat, {})
		if deal.is_empty():
			continue
		var offer: Dictionary = OFFERS[deal.id]
		var eligible := _met(offer, draft, report)
		var paid := fee(deal.id, deal.get("performance", false)) if eligible else 0
		total += paid
		deal.played += 1
		deal.met += int(eligible)
		var note := L10n.t("%s  +$%d   ·   %d/%d targets   ·   %d/%d dates") % [
			offer.name, paid, deal.met, offer.target, deal.played, offer.term]
		if deal.played == offer.term:
			if deal.met >= offer.target:
				state[SEATS[seat]] = deal.id
				if state.has("badges") and deal.id not in state.badges:
					state.badges.append(deal.id)
				note += L10n.t("   ·   Renew")
			else:
				state.cooldown[deal.id] = COOLDOWN
				note += L10n.t("   ·   Lost for %d dates") % COOLDOWN
			state[seat] = {}
		notes.append(note)
	if notes.is_empty():
		notes.append(L10n.t("Unsigned. Compare offers at Sponsors."))
	return {"pay": total, "note": "\n".join(notes)}
