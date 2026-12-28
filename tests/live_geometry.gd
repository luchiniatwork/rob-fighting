extends "res://tests/damage.gd"
## Exercise contacts and breakage through CombatMatch. The isolated strikes
## below select a failure, not a launch velocity, score or match outcome.

class AfterMatch extends Node:
	signal sampled

	func _physics_process(_delta: float) -> void:
		sampled.emit()


func _run() -> void:
	for drum in [true, false]:
		await _sparse_hazard(drum)
	await _raised_blade()
	if not capture:
		await _stopped_flipper("wedge", 42, false)
		await _stopped_flipper("saw", 41, false)
		await _stopped_flipper("saw", 46, true)
		for kind in ["wedge", "flipper"]:
			await _ramp_contact(kind)
		await _survivors()
		await _queued_forces()
		for kind in ["hammer", "flipper", "lifter", "saw"]:
			await _balance(kind)
		for kind in ["hammer", "flipper", "lifter", "saw", "vertical", "horizontal"]:
			await _outage(kind)
	bout.free()
	print("Live geometry: %d failed" % failed)
	quit(1 if failed else 0)


# Brake just outside the sweep or under the saws. Use only production inputs.
func _stopped_flipper(kind: String, ticks: int, catch_expected: bool) -> void:
	await _arena(_build("flipper"), _build(kind), 8.0, false)
	await _wait(48)
	var actor := bout.fighters[0]
	var target := bout.fighters[1]
	_key(KEY_W)
	await _wait(ticks)
	_key(KEY_W, false)
	_key(KEY_F)
	await _wait(100)
	_key(KEY_F, false)
	await _wait(20)
	_check(events.is_empty() and not actor.touching_rival() and actor.linear_velocity.length() < 0.01,
		"braked without contact before firing at %s (%d ticks)" % [kind, ticks])
	_tap(KEY_SPACE)
	await _wait(25)
	_check(actor.reloading > 0.0, "flipper spends a charge even on a miss")
	if catch_expected:
		_check(actor.condition.ramp.hits == 1 and target.position.y > 1.0
			and bout._score.metrics[0].weapon_hits == 1, "genuine catch lifts the overhanging saws once")
	else:
		_check(events.is_empty() and actor.condition.ramp.hits == 0 and target.mobile
			and target.position.y < 0.4 and bout._score.metrics[0].damage == 0,
			"stationary flipper cannot launch or score across the gap to " + kind)
		if kind == "wedge":
			await _wait(650)
			_check(bout.report.is_empty() and bout.immobilized[1] == 0.0, "miss cannot cause a knockout")


func _ramp_contact(kind: String) -> void:
	await _arena(_build("horizontal"), _build(kind), 2.86, false)
	var target := bout.fighters[1]
	var ramp := target.condition.ramp
	_key(KEY_SPACE)
	await _wait(165)
	_key(KEY_SPACE, false)
	_check(events.is_empty() and ramp.integrity() == 1.0 and bout._score.metrics[0].damage == 0
		and target.linear_velocity.length() < 0.1, kind + " spinning above the lip earns no hit, damage or impulse")
	var size: Vector3 = ramp.data.size
	var edge := Vector3(-size.x * 0.5, 0, -size.z * 0.3)
	var miss := target.condition.strike(ramp.pose * edge, Vector3.RIGHT, 1.0, "saw")
	edge.y = -size.y * 0.4
	var bite := target.condition.strike(ramp.pose * edge, Vector3.RIGHT, 1.0, "saw")
	_check(miss.parts.is_empty() and bite.parts == [ramp.data.id] and bite.damage == 1.0,
		kind + " transverse rays distinguish the air from the metal below")

	await _arena(_build("horizontal"), _build(kind), 8.0, false)
	target = bout.fighters[1]
	ramp = target.condition.ramp
	var strikes: Array[Vector3] = []
	bout.impact.connect(func(_slot: int, hit: CombatImpact, result: Dictionary) -> void:
		if hit.kind == "horizontal" and ramp.data.id in result.parts:
			strikes.append(ramp.pose.inverse() * target.to_local(hit.point)))
	_key(KEY_SPACE)
	await _wait(76)
	_key(KEY_W)
	await _wait(88)
	_key(KEY_W, false)
	_key(KEY_SPACE, false)
	_check(not strikes.is_empty() and strikes[0].y <= strikes[0].z * size.y / size.z + 0.0001
		and ramp.integrity() < 1.0 and bout._score.metrics[0].damage > 30,
		kind + " full-speed attack bites the actual slope")


func _sparse_hazard(drum: bool) -> void:
	var plan := RobotBlueprint.new()
	plan.place("core", Vector2i(1, 4))
	plan.place("pack", Vector2i(3, 4))
	for x in [0, 5]:
		plan.place("drive", Vector2i(x, 4))
	plan.attach("flame", plan.place("port", Vector2i(2, 6), 2), "tip")
	if bout:
		bout.free()
	bout = SCENE.instantiate()
	bout.configure(RobotAssembly.build(plan), _build("wedge"), true)
	bout.drums = drum
	bout.hazards = not drum
	root.add_child(bout)
	var device := bout.arena.devices.back() as ArenaHazard
	var kind := "drum" if drum else "floor ram"
	var body := bout.fighters[0]
	body.position = device.global_position + Vector3(-1.97 if drum else -1.083, 0.38, 0)
	body.remember_motion()
	await _wait(65)
	var query := PhysicsShapeQueryParameters3D.new()
	var ring := CylinderShape3D.new()
	ring.radius = SideDrum.RADIUS if drum else LaunchPlate.RADIUS
	ring.height = 4.0
	query.shape = ring
	query.transform.origin = device.global_position
	query.collision_mask = Fighter.BOT_LAYER
	var space := body.get_world_3d().direct_space_state
	_key(KEY_W)
	await _wait(14 if drum else 4)
	_check(space.intersect_shape(query).is_empty() and device.cooldown == 0.0
		and body.linear_velocity.y < 1.0 and not device.contact(body), kind + " misses empty front rows without spending cooldown")
	if capture:
		await _capture(kind + "-miss")
	var occupied := false
	for tick in 60:
		var point: Variant = device._overlap(body)
		occupied = false
		if point != null and not space.intersect_shape(query).is_empty():
			var local := body.to_local(point)
			for piece in body.hull.pieces:
				if piece.volume.closest(local).distance_to(local) < 0.001:
					occupied = true
		await physics_frame
		if device.cooldown > 0:
			break
	_key(KEY_W, false)
	var damaged := false
	for item: RobotCondition.Module in body.condition.modules.values():
		damaged = damaged or item.damage_source == kind
	_check(occupied and device.cooldown > 0 and damaged and not device.contact(body)
		and bout._score.metrics[1].hits == 0, kind + " fires once against a real part, with no rival credit")


func _break_part(body: Fighter, item: RobotCondition.Module) -> void:
	body.condition.strike(item.pose.origin, Vector3.DOWN, item.remaining, "hammer")


func _survivors() -> void:
	var baseline := Vector3.ZERO
	for pair: String in ["", "sprint", "torque"]:
		var draft := RobotBlueprint.starter()
		for x in [1, 4]:
			draft.part_at(Vector2i(x, 2)).definition = "flex"
		for x in [0, 5]:
			draft.part_at(Vector2i(x, 2)).definition = "cleat"
			if pair != "":
				draft.place(pair, Vector2i(x, 4))
		draft.part_at(Vector2i(1, 0)).definition = "wedge"
		var spec := RobotAssembly.build(draft)
		bout.free()
		bout = SCENE.instantiate()
		bout.configure(spec, spec, true)
		root.add_child(bout)
		var body := bout.fighters[0]
		body.position.x = -7
		bout.fighters[1].position.z = 4
		var gear := body.running_gear
		for i in range(2, gear.wheels.size()):
			_break_part(body, gear.wheels[i])
		await _wait(90)
		var sag := gear.wheels[0].compression_m
		_key(KEY_W)
		await _wait(100)
		_key(KEY_W, false)
		var sample := Vector3(sag, body.linear_velocity.x, gear.turn_rate)
		if pair.is_empty():
			baseline = sample
		var removed := "none" if pair.is_empty() else pair
		print("MEASURE removed ", removed, " sag/vx/turn limit=", sample)
		_check(sample.distance_to(baseline) < 0.001 and body.axles.size() == 2 and sag > 0.02
			and sample.y > 7.0 and is_equal_approx(body.top_speed(), 7.4)
			and is_equal_approx(bout.fighters[1].top_speed(), spec.top_speed),
			"surviving Cleats match an original pair; removed: " + removed)
	var yaw := 0.0
	for motor: String in ["sprint", "torque"]:
		var draft := RobotBlueprint.starter()
		draft.part_at(Vector2i(0, 2)).definition = motor
		await _arena(RobotAssembly.build(draft), _build("wedge"), 8.0, false)
		var body := bout.fighters[0]
		_break_part(body, body.running_gear.wheels[0])
		body.position = Vector3(-4, 0.38, 0)
		body.rotation = Vector3.UP * -PI / 2
		body.linear_velocity = Vector3.ZERO
		body.angular_velocity = Vector3.ZERO
		await _wait(60)
		_key(KEY_D)
		await _wait(60)
		_key(KEY_D, false)
		if motor == "sprint":
			yaw = body.angular_velocity.y
		_check(yaw < -0.5 and absf(yaw - body.angular_velocity.y) < 0.001,
			"remaining Grip steers independently of removed " + motor)


func _queued_forces() -> void:
	var after := AfterMatch.new()
	after.process_physics_priority = 50
	root.add_child(after)
	for scenario: String in ["intact", "wheels", "idle", "drive", "turn", "impulse"]:
		await _arena(_build("flipper"), _build("wedge"), 8.0, false)
		var body := bout.fighters[0]
		await _wait(90)
		var key := KEY_D if scenario == "turn" else KEY_W
		if scenario != "idle":
			_key(key)
		await physics_frame
		await after.sampled
		var force := body.running_gear.wheels[0].force_n.length()
		if scenario == "impulse":
			body.apply_central_impulse(Vector3.RIGHT * body.mass * 2.0)
		if scenario != "intact":
			for item: RobotCondition.Module in body.condition.modules.values():
				if item.data.function == "drive" or (scenario != "wheels" and item.data.function != "control"):
					_break_part(body, item)
		_key(key, false)
		await physics_frame
		var velocity := body.linear_velocity
		print("MEASURE ", scenario, " queued N=", force, " mass=", body.mass, " v=", velocity, " omega=", body.angular_velocity)
		if scenario == "intact":
			_check(force > 100 and velocity.x > 0.2 and absf(velocity.y) < 0.01, "intact suspension and drive integrate")
		else:
			var expected := 2.0 if scenario == "impulse" else 0.0
			_check((scenario == "idle" or force > 1) and body.axles.is_empty() and velocity.y < 0.0
				and absf(velocity.x - expected) < 0.01 and body.angular_velocity.length() < 0.01,
				scenario + " no stale thrust, support or torque; retains external momentum")
	after.free()


func _balance(kind: String) -> void:
	await _arena(_build(kind), _build("wedge"), 8.0, false)
	var body := bout.fighters[0]
	var tool := _part(body, "fork" if kind == "saw" else kind)
	var guard := _part(body, "plate" if kind == "flipper" else "composite")
	var initial := body.center_of_mass
	var mass := body.mass
	_key(KEY_SPACE)
	await _wait(13 if kind == "hammer" else (10 if kind == "flipper" else 50))
	_key(KEY_SPACE, false)
	body.condition.strike(guard.pose.origin, Vector3.DOWN, guard.remaining * 0.3, "hammer")
	var center := body.center_of_mass
	var inertia := body.inertia
	_check(tool.stroke > 0.8 and guard.dented and not initial.is_equal_approx(center), kind + " dent during stroke shifts balance")
	await _wait(180)
	var expected := Vector3.ZERO
	var moments := Vector3.ZERO
	for item: RobotCondition.Module in body.condition.modules.values():
		expected += item.pose.origin * item.data.mass
	expected /= mass
	for item: RobotCondition.Module in body.condition.modules.values():
		moments += RobotAssembly.moment(item.data.mass, item.data.size, item.pose, expected)
	_check(tool.stroke == 0 and body.mass == mass and center.is_equal_approx(expected) and inertia.is_equal_approx(moments)
		and center == body.center_of_mass and inertia == body.inertia, kind + " balance uses parked poses plus lasting deformation")


func _raised_blade() -> void:
	await _arena(_build("flipper"), _build("wedge"), 8.0, false)
	var body := bout.fighters[0]
	var ramp := body.condition.ramp
	_tap(KEY_SPACE)
	await _wait(11)
	await process_frame
	var blade := _model(body).by_id[ramp.data.id].get_node("Blade") as Node3D
	var shape := body.hull.ramp
	var visual := blade.global_transform
	var physical := shape.global_transform
	_check(ramp.stroke > 0.8 and visual.origin.distance_to(physical.origin) < 0.06, "raised blade follows its shape")
	_break_part(body, ramp)
	var loose := body.debris.back() as LooseModule
	var copy := loose.get_node("Blade") as Node3D
	_check(visual.is_equal_approx(copy.global_transform) and physical.is_equal_approx(shape.global_transform)
		and shape.get_parent() == loose and not blade.is_visible_in_tree(), "blade release preserves both world poses")
	if capture:
		await _capture("blade-release")
	await _wait(6)
	_check(copy.global_position.distance_to(shape.global_position) < 0.06 and not copy.global_transform.is_equal_approx(visual),
		"blade and loose collider travel together")


func _outage(kind: String) -> void:
	await _arena(_build(kind), _build("wedge"), 8.0, false)
	var body := bout.fighters[0]
	var tool := _part(body, kind)
	_key(KEY_SPACE)
	_key(KEY_E)
	await _wait(12 if kind in ["flipper", "hammer"] else 80)
	_check((tool.stroke > 0.8 or tool.spin > 0.8) and body.condition.draw_w > 20, kind + " operates before power loss")
	_break_part(body, _part(body, "pack"))
	await _wait(2)
	var offline := body.condition.power == 0 and body.condition.draw_w == 0 and body.reloading == 0
	for item in body.condition.tools:
		var lifter: bool = item.data.weapon == "lifter"
		var pose: Transform3D = ToolMotion.lift_pose(item.data, item.stroke) if lifter else item.data.transform
		offline = offline and item.pose.is_equal_approx(pose) and (lifter or item.stroke == 0) \
			and not item.firing and item.load == 0 and item.spin == 0 and item.rotation_step == 0
	_check(offline, kind + " disabled strokes, poses and loads agree")
	await _wait(100)
	_key(KEY_SPACE, false)
	_key(KEY_E, false)
	_check(events.is_empty() and body.condition.tools.all(func(item: RobotCondition.Module) -> bool:
		return item.stroke == 0 and item.pose.is_equal_approx(item.data.transform) and not item.firing),
		kind + " held triggers cannot restart parked tools without power")
