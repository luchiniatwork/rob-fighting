extends "res://tests/combat.gd"


func _run() -> void:
	bout = SCENE.instantiate()
	bout.venue = FoundryArena.Venue.BREAKWATER
	bout.hazards = true
	bout.duration_s = 60
	bout.count_s = 5
	bout.configure(RobotAssembly.build(RobotBlueprint.starter()), RobotAssembly.build(RobotBlueprint.starter("wedge")), true)
	root.add_child(bout)
	await _wait(10)
	_check(bout.arena.plates.size() == 2 and bout.time_left < 60.0, "Breakwater builds two floor rams")
	if bout.arena.plates.size() == 2:
		var plate := bout.arena.plates[0]
		var victim := bout.fighters[0]
		victim.position = plate.position + Vector3.UP * 0.38
		await _wait(18)
		_check(plate.cooldown > 0 and victim.position.y > 1, "floor ram launches a fighter")
		_check(plate.contact(victim) == null, "ram must recharge")
		_check(bout._score.metrics[1].hits == 0, "environment awards no attacks")
		bout.restart()
		_check(plate.cooldown == 0.0, "ram resets with bout")
		await _wait(12)
		_invert(bout.fighters[1])
		await _wait(285)
		_check(bout.report.is_empty(), "no early count")
		await _wait(25)
		_check(bout.report.get("method") == "ko" and absf(bout.report.elapsed - 5.2) < 0.1, "custom count and duration in report")
	bout.free()
	bout = SCENE.instantiate()
	bout.venue = FoundryArena.Venue.BREAKWATER
	bout.configure(RobotAssembly.build(RobotBlueprint.starter()), RobotAssembly.build(RobotBlueprint.starter("wedge")), true)
	root.add_child(bout)
	await _wait(12)
	_check(bout.arena.plates.is_empty(), "hazards off leaves open floor")
	var driver := bout.fighters[1]
	var target := bout.fighters[0]
	var ai := ArenaDriver.new()
	target.linear_velocity.z = 3.0
	var club := ai.command(driver, target, 0.016)
	ai.skill = ArenaDriver.Skill.ROOKIE
	var rookie := ai.command(driver, target, 0.016)
	ai.skill = ArenaDriver.Skill.ACE
	var ace := ai.command(driver, target, 0.016)
	_check(rookie.throttle < club.throttle and absf(rookie.steering) < 0.05 and absf(ace.steering) > absf(club.steering),
		"rookie coasts, club leads, ace anticipates intercept")
	driver.global_transform = Transform3D(Basis.IDENTITY, Vector3(0, 0.4, 1.2))
	driver.linear_velocity = Vector3.ZERO
	driver.angular_velocity = Vector3.ZERO
	target.linear_velocity = Vector3.ZERO
	await _wait(10)
	_key(KEY_DOWN)
	await _wait(50)
	_key(KEY_DOWN, false)
	print("Pier stop: ", driver.position)
	_check(driver.mobile and absf(driver.position.z + driver.spec.hull_size.z * 0.5 - 3.8) < 0.15, "solid piers block the route with rams off")
	bout.free()
	bout = SCENE.instantiate()
	bout.difficulty = ArenaDriver.Skill.ROOKIE
	root.add_child(bout)
	await _wait(30)
	_check(bout.fighters[1].command.throttle < 0.7 and is_equal_approx(bout.fighters[1].mass, RobotAssembly.build(RobotBlueprint.starter("wedge")).mass),
		"difficulty reaches the actual driver without changing mass")
	_check(bout.venue == FoundryArena.Venue.FOUNDRY and bout.count_s == 10 and bout.duration_s == 180 and not bout.hazards, "defaults isolated")
	bout.free()
	print("Free arenas: %d failed" % failed)
	quit(1 if failed else 0)
