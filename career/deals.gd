class_name CareerDeals
extends RefCounted
## A single team-wide contract. Eligibility for equipment and action bonuses is
## deliberately measured at settlement against the registered machine and P1.
const OFFERS := {
	"yard": {"name": "Yard Nine", "type": "Local shop", "goal": "Finish the bout",
		"sign": 80, "fee": 55, "term": 3, "target": 3},
	"jack": {"name": "Jack Works", "type": "Equipment", "goal": "Field a Jack flipper",
		"sign": 130, "fee": 85, "term": 3, "target": 2, "part": "flipper"},
	"relay": {"name": "Live Wire", "type": "Broadcast", "goal": "Land 2 attacks",
		"sign": 220, "fee": 145, "term": 4, "target": 3, "attacks": 2},
	"depot": {"name": "Dock Supply", "type": "Local shop", "goal": "Finish the bout",
		"sign": 115, "fee": 70, "term": 4, "target": 4},
	"rotor": {"name": "Axis Tools", "type": "Equipment", "goal": "Field a drum spinner",
		"sign": 170, "fee": 105, "term": 3, "target": 3, "part": "vertical"},
	"radio": {"name": "Redline FM", "type": "Broadcast", "goal": "Land 3 attacks",
		"sign": 280, "fee": 190, "term": 3, "target": 2, "attacks": 3},
}
const COOLDOWN := 2


static func available(state: Dictionary) -> Array:
	var ids: Array = CareerTour.CLASSES[state.division].sponsors.duplicate()
	var retained: String = state.deal.get("id", state.renew)
	if retained != "" and retained not in ids:
		ids.append(retained)
	return ids


static func signing(state: Dictionary, id: String) -> int:
	return OFFERS[id].sign + (60 if state.renew == id else 0)


static func sign(state: Dictionary, id: String) -> bool:
	if not state.deal.is_empty() or not id in available(state) or state.cooldown.has(id):
		return false
	state.cash += signing(state, id)
	state.deal = {"id": id, "played": 0, "met": 0}
	state.renew = ""
	return true


static func progress(deal: Dictionary) -> String:
	if deal.is_empty():
		return "Unsigned"
	var offer: Dictionary = OFFERS[deal.id]
	return "%s   /   Targets  %d of %d   ·   Bouts  %d of %d" % [offer.name, deal.met, offer.target, deal.played, offer.term]


static func equipped(offer: Dictionary, draft: RobotBlueprint) -> bool:
	return not offer.has("part") or draft.parts.any(func(part: Dictionary) -> bool: return part.definition == offer.part)


static func settle(state: Dictionary, draft: RobotBlueprint, attacks: int, forfeit: bool) -> Dictionary:
	for id in state.cooldown.keys():
		state.cooldown[id] -= 1
		if state.cooldown[id] == 0:
			state.cooldown.erase(id)
	var deal: Dictionary = state.deal
	if deal.is_empty():
		return {"pay": 0, "note": "Unsigned. Compare offers at Sponsors."}
	var offer: Dictionary = OFFERS[deal.id]
	var eligible: bool = not forfeit and equipped(offer, draft) and attacks >= offer.get("attacks", 0)
	deal.played += 1
	deal.met += int(eligible)
	var note := "This bout: target met. " if eligible else "This bout: missed target. "
	note += progress(deal)
	if deal.played >= offer.term:
		if deal.met >= offer.target:
			state.renew = deal.id
			note += "\nExpired. Renew at Sponsors for an extra $60 or switch."
		else:
			state.cooldown[deal.id] = COOLDOWN
			note += "\nContract lost. No new offer from this sponsor for %d bouts." % COOLDOWN
		state.deal = {}
	return {"pay": offer.fee if eligible else 0, "note": note}
