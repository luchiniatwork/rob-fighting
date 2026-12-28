class_name BoutScore
extends RefCounted
## Each judge ranks their own criterion first. Only ties consult the next
## preference. If every fact ties, all three use one fair pre-bout draw.
const ATTACK_GAP := 0.4
const JUDGES := ["Impact", "Aggression", "Control"]
const PRIORITY := [["damage", "attack", "control"], ["attack", "control", "damage"],
	["control", "damage", "attack"]]

var metrics: Array[Dictionary] = []
var _last_attack: Array[float] = [99.0, 99.0]
var _last_hit: Array[float] = [99.0, 99.0]
var _down: Array[float] = [0.0, 0.0]
var _coin := randi_range(0, 1)


func _init() -> void:
	for slot in 2:
		metrics.append({"damage": 0.0, "failures": 0, "breaches": 0, "hits": 0,
			"attacks": 0, "advance_s": 0.0, "control_s": 0.0, "knockdowns": 0,
			"glancing": 0, "weapon_hits": 0})


func record(slot: int, hit: CombatImpact, result: Dictionary) -> void:
	var facts := metrics[slot]
	facts.damage += result.damage
	facts.breaches += result.breaches
	facts.failures += result.failures
	facts.hits += 1
	facts.glancing += int(hit.glancing)
	facts.weapon_hits += int(hit.kind != "ram")
	# Simultaneous blades and repeated heat ticks aren't separate charges.
	if _last_hit[slot] >= ATTACK_GAP:
		facts.attacks += 1
	_last_hit[slot] = 0.0
	_last_attack[slot] = 0.0


func track(fighters: Array[Fighter], delta: float) -> void:
	for slot in 2:
		var driver := fighters[slot]
		var rival := fighters[1 - slot]
		var facts := metrics[slot]
		var offset := (rival.global_position - driver.global_position).slide(Vector3.UP)
		var line := offset.normalized()
		var closing := driver.linear_velocity.dot(line)
		var pressing := driver.mobile and not driver.command.brake \
			and -driver.global_basis.z.dot(line) * driver.command.throttle > 0.25
		var contact := driver.touching_rival()
		_last_hit[slot] += delta
		_last_attack[slot] += delta
		if pressing and closing > 0.75:
			facts.advance_s += delta
			if contact:
				_last_attack[slot] = 0.0
		var forced := rival.linear_velocity.dot(line) > 0.6
		var pos := rival.global_position.abs()
		var at_wall := pos.x > FoundryArena.LIMIT.x - 1.5 or pos.z > FoundryArena.LIMIT.y - 1.5
		if rival.mobile:
			_down[slot] = 0.0
		elif _last_attack[slot] < 1.0 or _down[slot] > 0.0:
			var previous := _down[slot]
			_down[slot] += delta
			if previous < 0.4 and _down[slot] >= 0.4:
				facts.knockdowns += 1
		if driver.mobile and (_down[slot] > 0.0 or (contact and pressing and (forced or at_wall))):
			facts.control_s += delta


func _value(facts: Dictionary, criterion: String) -> float:
	match criterion:
		"damage": return facts.damage + 36.0 * facts.failures + 18.0 * facts.breaches
		"attack": return facts.advance_s + 0.7 * facts.attacks
		_: return facts.control_s + 2.0 * facts.knockdowns


func _reason(facts: Dictionary, criterion: String) -> String:
	match criterion:
		"damage": return L10n.t("%.1f damage · Systems disabled: %d · Breaches: %d") % [facts.damage, facts.failures, facts.breaches]
		"attack": return L10n.t("%.1f s advancing · Attacks: %d") % [facts.advance_s, facts.attacks]
		_: return L10n.t("%.1f s in control · Knockdowns: %d") % [facts.control_s, facts.knockdowns]


func decision() -> Array[Dictionary]:
	var ballots: Array[Dictionary] = []
	for judge in 3:
		var vote := _coin
		var reason := L10n.t("exact tie · neutral draw of lots")
		for criterion: String in PRIORITY[judge]:
			var difference := _value(metrics[0], criterion) - _value(metrics[1], criterion)
			if absf(difference) > 0.00001:
				vote = 0 if difference > 0 else 1
				reason = _reason(metrics[vote], criterion)
				if criterion != PRIORITY[judge][0]:
					reason = L10n.t("Tiebreak: ") + reason
				break
		ballots.append({"judge": JUDGES[judge], "vote": vote, "reason": reason})
	return ballots
