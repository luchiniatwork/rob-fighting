extends "res://tests/free_flow.gd"
## Local, from spawn to impact. Submit both keyboard taps between physics ticks.


func _run() -> void:
	menu = load("res://core/main_menu.tscn").instantiate()
	root.add_child(menu)
	current_scene = menu
	await _wait(6)
	_click(_node("Local"))
	await _wait(5)
	_select("Robot1", 0) # Kickstand vs Kickstand
	_select("Format", 1)
	for objective in [CombatMatch.Objective.FIRST_DAMAGE, CombatMatch.Objective.STANDARD]:
		_select("Objective", objective)
		for taps in [[0], [1], [0, 1], [1, 0]]:
			await _approach(objective, taps, 37)
		# Both blades are already part-way through extension when they meet.
		await _approach(objective, [1, 0], 33)
	menu.free()
	await create_timer(0.4).timeout
	print("Simultaneous contacts: %d failed" % failed)
	quit(1 if failed else 0)


func _approach(objective: int, taps: Array, ticks: int) -> void:
	var label := "%s / %s at %d ticks" % [CombatMatch.Objective.keys()[objective], taps, ticks]
	_click(_node("Start"))
	bout = menu.bout
	var hits: Array[int] = []
	var points: Array[Vector3] = []
	reports.clear()
	bout.finished.connect(func(report: Dictionary) -> void: reports.append(report))
	bout.impact.connect(func(slot: int, hit: CombatImpact, result: Dictionary) -> void:
		if hit.kind == "flipper":
			var target := bout.fighters[1 - slot].condition.ramp
			_check(result.damage > 0 and result.parts == [target.data.id], label + " damages opposing blade")
			hits.append(slot)
			points.append(hit.point))
	await _wait(60)
	_key(KEY_W)
	_key(KEY_UP)
	await _wait(ticks)
	for slot in taps:
		_tap(KEY_SPACE if slot == 0 else KEY_ENTER)
	await _wait(1)
	if ticks < 37:
		_check(hits.is_empty(), label + " no remote hit on trigger")
		for step in 8:
			await physics_frame
			if not hits.is_empty():
				break
	_key(KEY_W, false)
	_key(KEY_UP, false)
	_check(bout.objective == objective and hits.size() == taps.size(), label + " all contacts in one step")
	for slot in 2:
		var actor := bout.fighters[slot]
		var fired := slot in taps
		_check(hits.count(slot) == int(fired) and actor.condition.ramp.hits == int(fired)
			and actor.hull.ramp.disabled == fired and (actor.reloading > 0) == fired,
			label + " P%d spends only its own catch" % (slot + 1))
	if taps.size() == 2:
		_check(points.size() == 2 and points[0].distance_to(points[1] * Vector3(-1, 1, 1)) < 0.001,
			label + " mirrored physical contacts")
	await _wait(12)
	_check(hits.size() == taps.size(), label + " no duplicate hit during the stroke")
	if objective == CombatMatch.Objective.STANDARD:
		_check(reports.is_empty() and menu.series.rounds == 0, label + " Standard continues")
	else:
		var trade := taps.size() == 2
		var winner: int = -1 if trade else taps[0]
		var wins := [int(winner == 0), int(winner == 1)]
		_check(reports.size() == 1 and reports[0].method == ("trade" if trade else "first_damage")
			and reports[0].winner == winner and menu.series.rounds == 1 and menu.series.wins == wins,
			label + " one verdict, series wins %s" % [wins])
	_tap(KEY_ESCAPE)
	await _wait(5)
	if _node("Setup"):
		_click(_node("Setup"))
		await _wait(5)
