extends "res://tests/combat.gd"
## Drive a real compound fighter around a 7 cm bollard, then repeat with armor.
var capture := "--capture" in OS.get_cmdline_user_args()
var contacts: Array[String] = []


func _run() -> void:
	await _geometry()
	await _destruction()
	await _four_drives()
	await _handling("offset")
	var previous_speed := INF
	var previous_kick := INF
	for division: String in PartCatalog.CAPS_KG:
		if capture and division != "lightweight":
			continue
		await _corner(false, division)
		await _corner(true, division)
		var speed := await _handling("symmetric", division)
		await _handling("missing", division)
		var kick := await _impact(division)
		_check(speed < previous_speed and kick < previous_kick, division + " mass affects acceleration and impact")
		previous_speed = speed
		previous_kick = kick
		await _fight(division)
	print("Chassis: %d failed" % failed)
	quit(1 if failed else 0)


func _start(draft: RobotBlueprint) -> Fighter:
	bout = SCENE.instantiate()
	bout.configure(RobotAssembly.build(draft), RobotAssembly.build(RobotBlueprint.starter("wedge", draft.division)), true)
	root.add_child(bout)
	await _wait(24)
	return bout.fighters[0]


func _corner(filled: bool, division: String) -> void:
	var draft := RobotBlueprint.starter("flipper", division)
	var tile := draft.place("skin", Vector2i(5, 0)) if filled else ""
	var body := await _start(draft)
	var peg := StaticBody3D.new()
	peg.collision_layer = 2
	peg.collision_mask = Fighter.BOT_LAYER
	var size := Vector3(0.07, 0.75, 0.07)
	var box := BoxShape3D.new()
	box.size = size
	var shape := CollisionShape3D.new()
	shape.shape = box
	peg.add_child(shape)
	var metal := preload("res://combat/metal.gd")
	metal.box(peg, size, Vector3.ZERO, metal.paint(Color.YELLOW))
	peg.position = Vector3(-2.69, 0.375, 0.738)
	bout.add_child(peg)
	contacts.clear()
	body.contact_monitor = true
	body.body_shape_entered.connect(func(_rid: RID, other: Node, _remote: int, local: int) -> void:
		if other == peg:
			var owner := body.shape_owner_get_owner(body.shape_find_owner(local))
			contacts.append(owner.get_meta("part_id", "unassigned")))
	var entered := false
	var points := PackedVector3Array()
	_key(KEY_W)
	# Turn left while coasting, clearing the drive behind the vacant cell.
	for i in 54:
		if i == 8:
			_key(KEY_A)
			_key(KEY_W, false)
		if i == 19:
			_key(KEY_A, false)
			_key(KEY_W)
		await physics_frame
		if points.is_empty() and not contacts.is_empty():
			var state := PhysicsServer3D.body_get_direct_state(body.get_rid())
			for index in state.get_contact_count():
				if state.get_contact_collider_object(index) == peg:
					points.append(state.get_contact_local_position(index))
		var point := body.to_local(peg.position)
		if point.x > 0.54 and point.x < 0.81 and point.z > -0.945 and point.z < -0.675:
			entered = true
		if capture and i == 16:
			await _capture("corner-" + str(filled))
	_key(KEY_W, false)
	print("MEASURE ", division, " corner filled=", filled, " entered=", entered, " finish=", body.position,
		" contacts=", contacts, " at=", points)
	if filled:
		_check(tile in contacts and not points.is_empty(), "same path hits the fitted tile by stable ID")
	else:
		_check(entered and contacts.is_empty() and body.position.x > peg.position.x + 1.0,
			"bollard traverses the vacant corner without contact")
	bout.free()


func _geometry() -> void:
	var draft := RobotBlueprint.starter("saw")
	var rail := draft.place("flex", Vector2i(2, 6), 1)
	var body := await _start(draft)
	var node: CollisionShape3D = body.hull.pieces.back().node
	_check(node.get_meta("part_id") == rail and node.transform.is_equal_approx(body.condition.modules[rail].pose)
		and node.shape.size.z > node.shape.size.x, "rotated footprint uses the part frame")
	_key(KEY_SPACE)
	await _wait(26)
	_key(KEY_SPACE, false)
	var blades := 0
	for piece in body.hull.pieces:
		if piece.item.data.weapon == "saw" and piece.item.pose.origin.y < piece.item.data.transform.origin.y - 0.19:
			if piece.node.transform.is_equal_approx(piece.item.pose):
				blades += 1
	_check(blades == 2, "both saw colliders follow the lowered fork")
	bout.free()
	body = await _start(RobotBlueprint.starter())
	_invert(body)
	await _wait(75)
	var core := body.condition.modules.p1
	var ray := PhysicsRayQueryParameters3D.create(body.to_global(core.pose.origin + Vector3.DOWN),
		body.to_global(core.pose.origin), Fighter.BOT_LAYER)
	var hit := body.get_world_3d().direct_space_state.intersect_ray(ray)
	_check(not body.mobile and not hit.is_empty() and body.shape_owner_get_owner(
		body.shape_find_owner(hit.shape)).get_meta("part_id") == core.data.id, "overturned chassis exposes core underside")
	if capture:
		await _capture("underside")
	bout.free()


func _destruction() -> void:
	var draft := RobotBlueprint.starter("saw")
	var body := await _start(draft)
	var guard := body.condition.modules[draft.part_at(Vector2i(1, 2)).id]
	var original := guard.bounds()
	var strike := CombatImpact.new("hammer", body.to_global(guard.pose.origin), -body.global_basis.y, 24.0)
	body.receive(strike)
	var dent := guard.bounds()
	_check(guard.dented and not guard.bent and dent.end.y < original.end.y, "dent lowers the contact edge")
	body.receive(strike)
	await _wait(5)
	var model := body.find_child("Build", true, false) as RobotVisuals
	var shape: RobotHull.Piece
	for piece in body.hull.pieces:
		if piece.item == guard:
			shape = piece
	_check(guard.bent and guard.bounds().position.y < dent.position.y and guard.pose != guard.data.transform
		and shape.node.transform.is_equal_approx(guard.pose) and model.by_id[guard.data.id].transform.is_equal_approx(guard.pose),
		"bent armor hangs lower on the actual compound and the skin")
	var mount := body.condition.modules[draft.part_at(Vector2i(2, 0)).id]
	var initial := body.mass
	var center := body.center_of_mass
	var inertia := body.inertia
	_break(body, mount)
	var surviving := 0.0
	for item: RobotCondition.Module in body.condition.modules.values():
		if item.intact():
			surviving += item.data.mass
	var released := 0.0
	for scrap in body.debris:
		released += scrap.mass
	_check(body.debris.size() == 4 and is_equal_approx(surviving, body.mass)
		and is_equal_approx(initial, body.mass + released) and not body.inertia.is_equal_approx(inertia)
		and not center.is_equal_approx(body.center_of_mass), "mount, fork and both payload masses transferred once")
	_check(body.hull.pieces.all(func(p: RobotHull.Piece) -> bool: return p.item.intact() and p.node.get_parent() == body),
		"no lost module retains a chassis collider")
	var dropped := body.debris[0]
	var start := dropped.position
	await _wait(12)
	_check(dropped.get_shape_owners().size() > 0 and dropped.position.distance_to(start) > 0.15,
		"loose module travels independently with real collision shapes")
	_break(body, body.running_gear.wheels[0])
	_check(is_equal_approx(body.mass, surviving - body.running_gear.wheels[0].data.mass)
		and body.debris.size() == 5, "a second hit does not charge the subtree again")
	if capture:
		await _capture("breakage")
	await _wait(75)
	_check(dropped.position.y > 0.0 and dropped.position.y < 0.5, "detached module lands on physical floor")
	await _wait(180)
	_check(body.debris.is_empty() and not is_instance_valid(dropped), "debris expires during the fight")
	_break(body, body.running_gear.wheels[1])
	dropped = body.debris[0]
	_tap(KEY_R)
	_check(not is_instance_valid(dropped) and bout.fighters[0].debris.is_empty()
		and not bout.fighters[0].condition.modules[guard.data.id].dented, "restart clears debris and deformation")
	body = bout.fighters[0]
	for item: RobotCondition.Module in body.condition.modules.values():
		if item.intact() and item.data.function != "control":
			_break(body, item)
	_check(body.debris.size() == LooseModule.LIMIT and body.get_shape_owners().size() == 1,
		"many concurrent losses keep only bounded debris and the surviving core")
	bout.free()


func _handling(setup: String, division := "lightweight") -> float:
	var draft := RobotBlueprint.starter("flipper", division)
	if setup == "offset":
		draft.part_at(Vector2i(0, 2)).y += 2
	var body := await _start(draft)
	var wheels := body.running_gear.wheels
	var left := wheels[0]
	var right := wheels[1]
	_check(wheels.size() == 2 and left.grounded and right.grounded and left.compression_m > 0
		and absf(body.to_local(left.contact).z - left.pose.origin.z) < 0.01, setup + " springs use actual drive positions")
	if setup == "missing":
		_break(body, left)
	_key(KEY_W)
	await _wait(24)
	var yaw := body.angular_velocity.y
	var speed := body.linear_velocity.x
	print("MEASURE ", division, " ", setup, " 0.4s vx=", speed, " yaw=", yaw,
		" sag=", left.compression_m, "/", right.compression_m, " kg=", body.mass, " I=", body.inertia)
	_key(KEY_W, false)
	match setup:
		"symmetric":
			_check(absf(yaw) < 0.05 and speed > 4.0, "balanced drives run straight")
		"offset":
			_check(absf(left.compression_m - right.compression_m) > 0.001 and speed > 2.0,
				"offset cassette changes the suspension load")
		"missing":
			_check(not left.grounded and left.force_n.is_zero_approx() and body.mobile and yaw > 0.3,
				"loss removes support and thrust; the survivor turns under throttle")
	_key(KEY_D)
	await _wait(36)
	_key(KEY_D, false)
	_check(body.angular_velocity.y < -0.4, setup + " counter-steers using installed drives")
	bout.free()
	return speed


func _four_drives() -> void:
	var body := await _start(CareerTour.kit("flick", "heavyweight"))
	var wheels := body.running_gear.wheels
	var front := wheels[0]
	var back := wheels[2]
	_check(wheels.size() == 4 and front.grounded and back.grounded
		and front.contact.distance_to(back.contact) > 0.5, "four-drive kit has separate front and rear contacts")
	_break(body, front)
	_key(KEY_W)
	await _wait(12)
	_key(KEY_W, false)
	_check(body.axles.size() == 3 and is_equal_approx(body.condition.drive.x, 0.5) and not front.grounded
		and back.grounded and back.force_n.length() > 0 and body.mobile,
		"losing one of two left drives preserves thrust at the surviving axle")
	bout.free()


func _impact(division: String) -> float:
	var body := await _start(RobotBlueprint.starter("flipper", division))
	body.receive(CombatImpact.new("ram", body.to_global(Vector3(0.5, 0, -0.7)), body.global_basis.z,
		1.0, 60.0 * body.global_basis.z))
	await _wait(2)
	var yaw := absf(body.angular_velocity.y)
	print("MEASURE ", division, " oblique 60 Ns yaw=", yaw)
	_check(body.position.is_finite() and yaw > 0.5 and yaw < 5.0, "bounded off-axis response")
	bout.free()
	return yaw


func _fight(division: String) -> void:
	var body := await _start(RobotBlueprint.starter("flipper", division))
	_invert(body)
	await _wait(90)
	_tap(KEY_SPACE)
	await _wait(140)
	_check(body.mobile and bout.immobilized[0] == 0, division + " self-right and recover")
	_tap(KEY_R)
	var target := bout.fighters[1]
	await _wait(10)
	_key(KEY_W)
	while bout.fighters[0].position.x < 0.65 and bout.time_left > 178.0:
		await physics_frame
	_tap(KEY_SPACE)
	await _wait(6)
	_key(KEY_W, false)
	await _wait(24)
	_check(target.position.y > 1 and not target.mobile, division + " contact launch")
	await _wait(600)
	_check(bout.report.get("method") == "ko" and bout.report.winner == 0 and bout.report.ballots.is_empty(),
		division + " actual count-out, no judging")
	bout.duration_s = 1.0
	_tap(KEY_R)
	await _wait(65)
	_check(bout.report.get("method") == "decision" and bout.report.ballots.size() == 3,
		division + " three ballots at timeout")
	bout.free()


func _break(body: Fighter, item: RobotCondition.Module) -> void:
	body.receive(CombatImpact.new("hammer", body.to_global(item.pose.origin), -body.global_basis.y, item.remaining))
