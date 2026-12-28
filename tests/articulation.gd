extends "res://tests/combat.gd"
## Controlled poses for checking each link. No special combat commands.
var capture := "--capture" in OS.get_cmdline_user_args()
var contacts := 0
var pre_damage: Array[RobotVolume] = []
var target_damage := 0.0


func _run() -> void:
	for kind: String in RobotBlueprint.JAW_PLANS:
		_validation(kind)
		await _local(kind)
		await _ai(kind)
	if capture:
		# Let the mixer release the last grapple's impact voices before exit.
		await create_timer(0.4).timeout
	print("Articulation: %d failed" % failed)
	quit(1 if failed else 0)


func _validation(kind: String) -> void:
	var draft := RobotBlueprint.starter(kind)
	var mount := draft.part_at(Vector2i(2, 0))
	var tool := draft.occupant(mount.id, "pivot")
	var rated := RobotAssembly.preview(draft)
	_check(rated.errors.is_empty() and rated.spec.parts.size() == draft.parts.size(), kind + " fits an ordinary named pivot")
	var clean := draft.copy()
	clean.remove(tool.id)
	var empty := RobotAssembly.preview(clean)
	var part: Dictionary = PartCatalog.PARTS[tool.definition]
	_check(is_equal_approx(rated.mass_kg - empty.mass_kg, part.weight * 0.03) and rated.draw_w - empty.draw_w == part.watts
		and rated.cost - empty.cost == part.cost, kind + " accounts for one mechanism, not one per moving link")
	draft.outline = "open"
	mount.turns = 2
	_reject(draft, "edge")
	mount.turns = 0
	mount.definition = "port"
	tool.socket = "tip"
	_reject(draft, "incompatible")
	mount.definition = "mount"
	tool.socket = "pivot"
	var duplicate := draft.attach(tool.definition, mount.id, "pivot")
	_reject(draft, "occupied")
	draft.remove(duplicate)
	draft.part_at(Vector2i(2, 4)).definition = "cell"
	_reject(draft, "Power shortfall")
	draft.part_at(Vector2i(2, 4)).definition = "pack"
	# Both open poses clear one another. During the stroke the neighbouring
	# pincer swings across the overhead tooth / second pincer.
	var other := draft.place("mount", Vector2i(4, 0))
	draft.attach("pincer", other, "pivot", 2)
	_reject(draft, "No clearance")
	var record: Dictionary = rated.records.back()
	var sweep := JawMotion.sweep(record)
	var sizes := JawMotion.sizes(record)
	var covered := true
	for step in 121:
		var frames := JawMotion.poses(record, step / 120.0)
		for i in sizes.size():
			var box := AABB(-sizes[i] * 0.5, sizes[i])
			var span: AABB = sweep[mini(step / 5, 23) * sizes.size() + i]
			for corner in 8:
				covered = covered and span.has_point(frames[i] * box.get_endpoint(corner))
	_check(covered, kind + " full travel includes all beam and tooth corners, including between sample times")
	var rear := RobotBlueprint.starter("hammer")
	rear.remove(rear.part_at(Vector2i(2, 0)).id)
	var pivot := rear.place("mount", Vector2i(2, 6), 2)
	rear.attach(tool.definition, pivot, "pivot", 2)
	rear.parts.reverse()
	var report := RobotAssembly.preview(rear)
	_check(report.errors.is_empty() and report.records[1].pivot.origin.z > 0.94, kind + " inherits a reversed mount in an unordered file")


func _reject(draft: RobotBlueprint, reason: String) -> void:
	var report := BlueprintValidator.check(draft, false)
	_check(reason in str(report.fit_errors) and RobotAssembly.build(draft, false) == null, "reject even in no cap: %s (%s)" % [reason, report.fit_errors])


func _impact(slot: int, hit: CombatImpact, result: Dictionary) -> void:
	if slot != 0 or hit.kind not in RobotBlueprint.JAW_PLANS:
		return
	var victim := bout.fighters[1]
	var point := victim.to_local(hit.point)
	for module: RobotCondition.Module in victim.condition.modules.values():
		for volume in module.volumes:
			if volume.closest(point).distance_to(point) < 0.008:
				contacts += 1
				target_damage += result.damage
				return
	# Impact is emitted after receive(). A dent can already have moved the
	# struck surface. Test its actual pose from the start of the tick.
	for volume in pre_damage:
		if volume.closest(point).distance_to(point) < 0.008:
			contacts += 1
			target_damage += result.damage
			return


func _local(kind: String) -> void:
	var draft := RobotBlueprint.starter(kind)
	draft.parts.back().group = 2
	var spec := RobotAssembly.build(draft)
	bout = SCENE.instantiate()
	bout.configure(spec, RobotAssembly.build(RobotBlueprint.starter("wedge")), true)
	root.add_child(bout)
	bout.controls.assign([3, 7], true)
	await _wait(15)
	var actor := bout.fighters[0]
	var tool := actor.condition.tools[0]
	var idle := tool.frames.duplicate()
	_button(7, JOY_BUTTON_X)
	_key(KEY_SPACE)
	await _wait(8)
	_check(tool.stroke == 0 and not tool.firing, kind + " ignores P2 X and P1 primary")
	_key(KEY_SPACE, false)
	_button(7, JOY_BUTTON_X, false)
	_button(3, JOY_BUTTON_X)
	await _wait(40)
	_check(tool.stroke == 1 and tool.hits == 0 and not tool.gripping and tool.frames != idle,
		kind + " no hit, pull or grab in open space")
	var skin := bout._skins[0].layout
	await process_frame
	var aligned := true
	for piece in actor.hull.moving:
		if piece.item == tool:
			var link: Node3D = skin.by_id[tool.data.id].get_node("Link%d" % piece.link_index)
			aligned = aligned and piece.node.transform.is_equal_approx(tool.frames[piece.link_index]) \
				and piece.node.global_transform.is_equal_approx(link.global_transform)
	_check(aligned and tool.volumes.size() == tool.frames.size(), kind + " visible links follow their own compound shapes")
	_button(3, JOY_BUTTON_X, false)
	await _wait(41)
	_check(tool.stroke == 0 and tool.load == 0 and tool.frames == idle, kind + " release returns to exact parked links")
	if kind == "clamp":
		var hole := tool.pose.origin
		_check(actor.condition.strike(hole, Vector3.DOWN, 22, "hammer").damage == 0, "no invisible material inside the open jaws")
		var right: Transform3D = tool.frames[2]
		actor.condition.strike(right.origin + Vector3.UP * 0.11, Vector3.DOWN, 16, "hammer")
		await _wait(3)
		_check(tool.struck_shape == 2 and skin.by_id[tool.data.id].has_node("Link2/Tear"), "tear follows the actual struck finger")
	_key(KEY_E)
	await _wait(10)
	var pack := actor.condition.modules.p2
	actor.condition.strike(pack.pose.origin, Vector3.DOWN, pack.remaining, "hammer")
	_check(actor.condition.power == 0 and not tool.gripping and tool.frames == idle, kind + " power loss unloads and parks both links")
	_key(KEY_E, false)
	_tap(KEY_R)
	actor = bout.fighters[0]
	tool = actor.condition.tools[0]
	var target := bout.fighters[1]
	actor.position.x = -1.25
	target.position.x = 1.25
	await _wait(30)
	contacts = 0
	target_damage = 0.0
	bout.impact.connect(_impact)
	var start := target.position
	var held := 0
	var draw := 0.0
	_key(KEY_E)
	for tick in 55:
		pre_damage.clear()
		for item: RobotCondition.Module in target.condition.modules.values():
			if item.intact() and item.data.function in ["structure", "armor"]:
				var volume := RobotVolume.new(item.data.size)
				volume.place(item.pose)
				pre_damage.append(volume)
		await _wait(1)
		if tool.gripping:
			held += 1
		draw = maxf(draw, actor.condition.draw_w)
		if capture and tick == 23:
			await _capture(kind + "-contact")
	var shift := target.position - start
	print("JAW ", kind, " contacts=", contacts, " held=", held, " damage=", target_damage, " shift=", shift, " peak W=", draw)
	_check(held > 4 and contacts == tool.hits and contacts > 0 and target_damage > 0 and draw >= tool.data.power_w,
		kind + " actual contacts on victim volumes apply repeated pressure and damage under power")
	if kind == "grappler":
		_check(shift.x < -0.10, "grapple physically pulls the idle rival closer")
	elif kind == "clamp":
		_check(held > 25 and tool.stroke < 0.85, "both fingers stop around the rival, not through it")
	else:
		_check(shift.y < -0.005 and target_damage >= 20, "crusher loads suspension and pierces the top")
	_key(KEY_E, false)
	var hits := tool.hits
	await _wait(44)
	_check(not tool.gripping and not tool.firing and tool.hits == hits and tool.stroke == 0, kind + " trigger release ends damage")
	_key(KEY_E)
	await _wait(9)
	var mount := actor.condition.modules[tool.data.parent]
	actor.condition.strike(mount.pose.origin, Vector3.DOWN, mount.remaining, "hammer")
	await _wait(5)
	_check(not tool.intact() and not tool.firing and not tool.gripping and tool.disabled_by == mount.data.id
		and not bout._skins[0].layout.by_id[tool.data.id].visible,
		kind + " parent loss detaches all live jaws")
	_key(KEY_E, false)
	bout.free()


func _ai(kind: String) -> void:
	var draft := RobotBlueprint.starter(kind)
	draft.parts.back().group = 2
	bout = SCENE.instantiate()
	bout.configure(RobotAssembly.build(RobotBlueprint.starter("wedge")), RobotAssembly.build(draft))
	root.add_child(bout)
	var cpu := bout.fighters[1]
	var jaw := cpu.condition.tools[0]
	var fired := false
	for tick in 110:
		await _wait(1)
		fired = fired or (jaw.firing and cpu.command.secondary and not cpu.command.primary)
	_check(fired and jaw.hits > 0, kind + " CPU reaches contact using assigned group 2")
	bout.free()
