extends "res://tests/combat.gd"


func _run() -> void:
	bout = SCENE.instantiate()
	bout.configure(RobotAssembly.build(RobotBlueprint.starter("hammer")),
		RobotAssembly.build(RobotBlueprint.starter("wedge")))
	root.add_child(bout)
	await _wait(31)
	_key(KEY_SPACE)
	await _wait(26)
	_key(KEY_SPACE, false)
	await _wait(53)
	var reader := bout._ai.read
	_check(reader._strokes > 0 and reader.cue.is_empty(), "one visible hammer sweep is not a pattern")
	var cpu := bout.fighters[1]
	var player := bout.fighters[0]
	_key(KEY_SPACE)
	for i in 48:
		await physics_frame
		if not reader.cue.is_empty():
			break
	_key(KEY_SPACE, false)
	_check("Tool read" in reader.cue and bout._hud._cue.text == reader.cue, "two real attacks: signal the counter")
	_check(cpu.command.steering > -0.95, "warning before commitment")
	await _wait(20)
	# Counterfactual: give a new Press driver the exact same two live poses
	# and velocities, without the earlier observations.
	var hardware := [cpu.mass, cpu.top_speed(), cpu.inertia, cpu.condition.power]
	var control := ArenaDriver.new()
	var ordinary := control.command(cpu, player, 1.0 / 60.0)
	var adapted := bout._ai.command(cpu, player, 1.0 / 60.0)
	print("Press on same frame: control steering %.3f throttle %.3f; learned %.3f %.3f; age %.3f" %
		[ordinary.steering, ordinary.throttle, adapted.steering, adapted.throttle, reader._age])
	_check(cpu.command.steering == -1.0 and adapted.steering == -1.0 and absf(ordinary.steering) < 0.9,
		"Press actually cuts left instead of holding the wall pin")
	_check(hardware == [cpu.mass, cpu.top_speed(), cpu.inertia, cpu.condition.power] and adapted.throttle == 0.65,
		"unchanged hardware and bounded throttle")
	if "--capture" in OS.get_cmdline_user_args():
		await _capture("read")
	await _wait(90)
	_check(reader.cue.is_empty(), "short commitment expires")
	bout.restart()
	_check(bout._ai.read != reader and bout._ai.read.cue.is_empty(), "fresh bout forgets old events")
	await _wait(15)
	# Closed-course observation test: distinct approaches, not one sustained
	# charge, nor unobservable trigger input. Test all four individual replies.
	cpu = bout.fighters[1]
	player = bout.fighters[0]
	for id: String in ["zip", "clamp", "tilt", "etch"]:
		reader = RivalRead.new()
		reader.reply = TourBook.RIVALS[id].reply
		player.command.primary = true
		player.linear_velocity = Vector3.RIGHT * 4
		for i in 2:
			player.position.x = -4
			reader.observe(cpu, player, 0.1)
			player.position.x = 0
			reader.observe(cpu, player, 0.1)
			reader.observe(cpu, player, 0.1)
			_check(reader.cue.is_empty() == (i == 0), "requires two separate charges: " + id)
		reader.observe(cpu, player, 0.2)
		var action := CombatCommand.new()
		reader.respond(action, cpu)
		_check("Rush read" in reader.cue and {"zip": action.steering > 0, "clamp": action.brake,
			"tilt": action.throttle < 0, "etch": action.steering < 0}[id], "scouted response: " + id)
	bout.free()
	await _wait(12)
	print("Rivals: %d failed" % failed)
	quit(1 if failed else 0)
