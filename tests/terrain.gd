extends "res://tests/free_flow.gd"


func _run() -> void:
	menu = MainMenu.new()
	root.add_child(menu)
	await _wait(5)
	_click(_node("Exhibition"))
	await _wait(5)
	_select("Venue", 1)
	_select("Hazards", 3)
	_select("Terrain", 3)
	_select("Objective", CombatMatch.Objective.KING)
	await _screen("king")
	_click(_node("Start"))
	bout = menu.bout
	await _wait(30)
	_check(bout.arena.devices.size() == 6 and bout.arena.sliders.size() == 2 and bout.arena.pits,
		"combined arena in AI exhibition")
	if capture:
		_tap(KEY_V)
		await _wait(4)
		await _capture("terrain")
	await _wait(325)
	print("CPU bank ", bout.occupation, " at ", bout.report.get("elapsed"))
	_check(bout.report.get("method") == "king" and bout.report.winner == 1 and bout.report.ballots.is_empty(),
		"AI brakes and holds the circle for five seconds")
	_tap(KEY_ESCAPE)
	await _wait(5)
	_click(_node("Setup"))
	await _wait(5)
	_select("Objective", CombatMatch.Objective.FIRST_DAMAGE)
	_click(_node("Start"))
	bout = menu.bout
	await _wait(10)
	_key(KEY_W)
	await _wait(70)
	_key(KEY_W, false)
	_check(bout.report.get("method") == "trade" and bout.report.winner == -1 and menu.series.wins == [0, 0],
		"two incoming charges trade on one tick, neither gains a win")
	_tap(KEY_ESCAPE)
	await _wait(4)
	_click(_node("Menu"))
	await _wait(4)
	_click(_node("Local"))
	await _wait(5)
	_check((_node("Objective") as OptionButton).selected == 0 and (_node("Terrain") as OptionButton).selected == 0,
		"AI choices don't leak to local")
	_joy(JOY_BUTTON_DPAD_DOWN)
	_check(_node("Terrain").has_focus(), "D-pad reaches track below P1")
	_joy(JOY_BUTTON_DPAD_RIGHT)
	_check(_node("Objective").has_focus(), "D-pad reaches objective below P2")
	_select("Objective", CombatMatch.Objective.KING)
	_select("Format", 1)
	_click(_node("Start"))
	bout = menu.bout
	await _wait(10)
	_key(KEY_W)
	await _wait(35)
	_key(KEY_F)
	await _wait(320)
	_key(KEY_F, false)
	_key(KEY_W, false)
	_check(bout.report.get("method") == "king" and menu.series.wins == [1, 0], "drive and brake to win local King")
	_tap(KEY_ESCAPE)
	await _wait(4)
	_click(_node("Next"))
	bout = menu.bout
	_check(bout.occupation == [0.0, 0.0] and bout.objective == CombatMatch.Objective.KING, "new round, empty bank")
	_tap(KEY_ESCAPE)
	await _wait(4)
	_select("Objective", CombatMatch.Objective.FIRST_DAMAGE)
	_select("Terrain", 3)
	_select("Hazards", 3)
	_click(_node("Start"))
	bout = menu.bout
	await _strike()
	_check(bout.report.get("method") == "first_damage" and bout.report.winner == 0,
		"real blade hit wins local First blood before the count")
	menu.free()
	if not capture:
		await _geometry()
	await _wait(12)
	print("Terrain: %d failed" % failed)
	quit(1 if failed else 0)


func _geometry() -> void:
	bout = SCENE.instantiate()
	bout.pits = true
	bout.gates = true
	bout.drums = true
	bout.hazards = true
	bout.objective = CombatMatch.Objective.FIRST_DAMAGE
	bout.configure(RobotAssembly.build(RobotBlueprint.starter()), RobotAssembly.build(RobotBlueprint.starter("wedge")), true)
	root.add_child(bout)
	await _wait(15)
	var space := bout.get_world_3d().direct_space_state
	for x in [-8, 8]:
		for z in [0, 1.6, 1.8, -1.8]:
			var ray := PhysicsRayQueryParameters3D.create(Vector3(x, 1, z), Vector3(x, -3, z), Fighter.TRACK_LAYER)
			_check(space.intersect_ray(ray).is_empty() == (absf(z) < 1.72), "wheel support matches deck at %s" % Vector2(x, z))
	var gate := bout.arena.sliders[1]
	var body := bout.fighters[0]
	body.position = Vector3(gate.position.x, 0.35, 1.2)
	# A passing solid body displaces an idle chassis without a scripted hit.
	await _wait(95)
	print("Gate pushes to ", body.position, " at ", gate.position)
	_check(body.position.z < 0.6 and gate.position.z < 0.8 and bout.report.is_empty(), "moving gate pushes, no damage score")
	bout.restart()
	await _wait(6)
	_check(gate.position.z > 2.9, "gate restarts open")
	body = bout.fighters[0]
	body.position = Vector3(11, -2, 0)
	await _wait(5)
	_check(body.position.x < -3 and bout.report.is_empty(), "escape beyond pit wall is rescued")
	body.position = Vector3(-7.8, 1.3, 0)
	await _wait(20)
	_check(not body.mobile and body.position.y > 0.0 and bout.report.is_empty(), "no midair KO or invisible drive")
	await _wait(25)
	_check(bout.report.get("method") == "pit_ko" and bout.report.winner == 1 and bout.report.metrics[1].hits == 0,
		"unsupported physical fall is a neutral knockout")
	bout.restart()
	await _wait(10)
	body = bout.fighters[0]
	body.position = bout.arena.plates[0].position + Vector3.UP * 0.35
	await _wait(10)
	_check(bout.arena.plates[0].cooldown > 0 and bout.report.is_empty(), "floor ram cannot win first blood")
	for mixed in [false, true]:
		bout.restart()
		await _wait(10)
		bout.fighters[1].position.y = 2.0
		await _wait(3)
		bout.time_left = 0.01
		bout.fighters[0].position = Vector3(-8, -0.65, 0)
		if mixed:
			bout.immobilized[1] = bout.count_s - 0.005
		else:
			bout.fighters[1].position = Vector3(8, -0.65, 0)
		await _wait(3)
		_check(bout.report.get("method") == "double_ko" and bout.report.ballots.is_empty() and bout.report.fallen[1] != mixed,
			"simultaneous pit / %s on the horn bypasses judges" % ("count" if mixed else "pit"))
	bout.restart()
	bout.time_left = 0.01
	await _wait(3)
	_check(bout.report.get("method") == "decision" and bout.report.ballots.size() == 3, "unmet objective goes to three judges")
	bout.free()
