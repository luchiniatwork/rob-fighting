class_name BoutScore
extends RefCounted
## Phase 1 facts only. Until components can break, the damage specialist
## looks at committed hits that take the opponent off its wheels.
const JUDGES := ["Impact", "Aggression", "Control"]
const REASONS := ["disabling hits", "committed advances", "control time"]
const PRIORITY := [[0, 2, 1], [1, 0, 2], [2, 1, 0]]

var _facts: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _down: Array[float] = [0.0, 0.0]
var _last_attack: Array[float] = [99.0, 99.0]
# Neutral fallback: a single fair coin drawn before the round, never a
# preference for the human, the higher-mass machine or the first slot.
var _coin := randi_range(0, 1)


func track(fighters: Array[Fighter], delta: float) -> void:
	for slot in 2:
		var driver := fighters[slot]
		var rival := fighters[1 - slot]
		var offset := (rival.global_position - driver.global_position).slide(Vector3.UP)
		var closing := driver.linear_velocity.dot(offset.normalized())
		var advancing := driver.mobile and closing > 0.75 and absf(driver.command.throttle) > 0.25
		var close := offset.length() < driver.nose_length + rival.nose_length + 0.45
		if advancing:
			_facts[slot].y += delta
		_last_attack[slot] += delta
		if close and (advancing or driver.reloading > Fighter.RELOAD - Fighter.SWING):
			_last_attack[slot] = 0.0
		if rival.mobile:
			_down[slot] = 0.0
		else:
			var was_down := _down[slot]
			_down[slot] += delta
			if was_down < 0.4 and _down[slot] >= 0.4 and _last_attack[slot] < 1.0:
				_facts[slot].x += 1.0
		if driver.mobile and (not rival.mobile or (close and advancing and closing > 1.5)):
			_facts[slot].z += delta


func decision() -> Array[Dictionary]:
	var ballots: Array[Dictionary] = []
	for judge in 3:
		var vote := _coin
		var reason := "exact tie · coin toss"
		for criterion: int in PRIORITY[judge]:
			var difference := _facts[0][criterion] - _facts[1][criterion]
			if absf(difference) > 0.01:
				vote = 0 if difference > 0 else 1
				reason = REASONS[criterion]
				break
		ballots.append({"judge": JUDGES[judge], "vote": vote, "reason": reason})
	return ballots
