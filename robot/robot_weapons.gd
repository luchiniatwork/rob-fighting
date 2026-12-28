class_name RobotWeapons
extends RefCounted
## Physical poses are hull-local. The skin consumes these exact actuator poses;
## combat never queries a render frame, an animation player or a monitor area.
const HAMMER_RESET := 1.65
const HAMMER_SWING := 0.20
const REACH := 1.85
const SPREAD := 0.32
const MAX_BURST := 1.6
const COOLING := 2.4
const HOT_AFTER := 0.2
const ARC_STEP := 0.32
const ROTOR_SPEED := {"saw": 107.0, "vertical": 85.0, "horizontal": 65.0}


static func advance(body: Fighter, delta: float) -> void:
	var condition := body.condition
	for item in condition.tools:
		if not item.intact():
			continue
		var part := item.data
		var held := body.command.held(part.group)
		var power := condition.power * item.integrity()
		item.load = 0.0
		item.previous_pose = item.pose
		item.pose = part.transform
		item.cooldown = maxf(0.0, item.cooldown - delta)
		if part.weapon == "lifter":
			item.stroke = move_toward(item.stroke, 1.0 if held and power > 0 else 0.0,
				delta * (1.65 * power if held and power > 0 else 2.0))
			item.pose = ToolMotion.lift_pose(part, item.stroke)
			if power > 0:
				item.load = _stroke_load(item, held)
			continue
		if power <= 0.0:
			continue
		if part.has("link"):
			item.firing = held
			if not held or not item.gripping:
				item.stroke = move_toward(item.stroke, float(held), part.link.rate * delta * power)
			item.frames = JawMotion.poses(part, item.stroke)
			item.pose = JawMotion.center(part, item.frames)
			item.load = 1.0 if item.gripping and held else _stroke_load(item, held)
			continue
		if part.function == "arm":
			item.stroke = move_toward(item.stroke, float(held), delta * 3.2 * power)
			item.pose = ToolMotion.arm_pose(part, item.stroke)
			item.load = _stroke_load(item, held)
			continue
		if part.parent != "":
			var parent := condition.modules[part.parent]
			item.pose = parent.pose * parent.data.transform.affine_inverse() * part.transform
			if part.weapon == "saw" and parent.data.function != "arm":
				item.stroke = move_toward(item.stroke, float(held), delta * 4.0 * power)
				item.pose.origin.y -= item.stroke * ToolMotion.SAW_DROP
		if part.weapon == "hammer":
			if held and item.cooldown <= 0.0:
				item.cooldown = HAMMER_RESET
				item.firing = true
			var elapsed := HAMMER_RESET - item.cooldown
			item.stroke = clampf(minf(elapsed / HAMMER_SWING, (0.87 - elapsed) / 0.6), 0.0, 1.0)
			item.pose = ToolMotion.hammer_pose(part.pivot, item.stroke)
			item.load = 1.0 if item.firing else (0.45 if item.cooldown > 0 else 0.0)
			if elapsed > HAMMER_SWING + delta:
				item.firing = false
		elif part.weapon == "flame":
			_fire(item, held, delta)
			item.load = float(item.firing)
		elif ROTOR_SPEED.has(part.weapon):
			_rotor(item, held, power, delta)


static func _stroke_load(item: RobotCondition.Module, held: bool) -> float:
	if not item.pose.is_equal_approx(item.previous_pose):
		return 1.0 if held else 0.4
	return 0.22 if held else 0.0


static func _rotor(item: RobotCondition.Module, held: bool, power: float, delta: float) -> void:
	# A trapped disk builds opposing torque; a real bite also adds load
	# (see _cut). Release unloads the clutch faster than waiting it out.
	if held and item.blocked:
		item.resistance = minf(1.0, item.resistance + delta * 1.15)
	else:
		item.resistance = maxf(0.0, item.resistance - delta * (0.75 if held else 3.5))
	if item.resistance >= power:
		item.stalled = true
	elif item.resistance < power * 0.12:
		item.stalled = false
	var windup := 0.32 if item.data.weapon == "saw" else 1.12
	if item.stalled:
		item.spin = 0.0
		item.load = float(held)
	else:
		var torque := power - item.resistance
		var target := sqrt(power) if held else 0.0
		item.load = (1.0 if item.spin < target else 0.25 + item.resistance * 0.75) if held else 0.0
		item.spin = move_toward(item.spin, target, delta * (torque / windup if held else 1.7))
	item.rotation_step = item.spin * ROTOR_SPEED[item.data.weapon] * delta
	item.angle = fposmod(item.angle + item.rotation_step, TAU)


static func _fire(item: RobotCondition.Module, held: bool, delta: float) -> void:
	item.firing = held and item.cooldown <= 0.0 and item.fuel > 0.0
	if not item.firing:
		item.burst = maxf(0.0, item.burst - delta * 0.65)
		return
	item.burst += delta
	item.fuel = maxf(0.0, item.fuel - delta)
	if item.burst >= MAX_BURST or item.fuel <= 0.0:
		item.cooldown = COOLING


static func contacts(body: Fighter, rival: Fighter, delta: float) -> Array[CombatImpact]:
	var hits: Array[CombatImpact] = []
	if body.condition.tools.is_empty() or (body.condition.tools.size() == 1 and body.condition.ramp):
		return hits
	var now := rival.global_transform.affine_inverse() * body.global_transform
	var before := rival.last_transform.affine_inverse() * body.last_transform
	# Cull only if the entire relative path misses the combined reaches.
	var path := now.origin - before.origin
	var nearest := clampf(-before.origin.dot(path) / maxf(0.00001, path.length_squared()), 0.0, 1.0)
	var close := (before.origin + path * nearest).length_squared() < 36.0
	var volumes: Array[RobotVolume] = []
	if close:
		for module in rival.condition.modules.values():
			if module.intact():
				volumes.append_array(module.volumes)
		if not rival.spec.has_layout():
			var deck := RobotVolume.new(rival.spec.hull_size)
			deck.place(Transform3D.IDENTITY)
			volumes.append(deck)
	for item in body.condition.tools:
		if not item.intact():
			continue
		var hit: CombatImpact
		if item.data.has("link"):
			item.gripping = false
			if close and item.firing:
				hit = _squeeze(item, body, rival)
		elif item.data.weapon == "flame":
			hit = _heat(item, now * item.pose, rival, volumes, delta)
		elif close and item.data.weapon == "hammer" and item.firing:
			hit = _smash(item, body, rival, before, now, volumes)
		elif close and item.spin > 0.32 and item.cooldown <= 0.0:
			var contact: Variant = _sweep(item, before * item.previous_pose, now * item.pose, volumes)
			if contact != null:
				hit = _cut(item, body, rival, contact)
		if hit:
			item.hits += 1
			hits.append(hit)
	return hits


# Query the live tooth boxes only. The beams can push physically, but
# cannot grip through an opening. No joint, stored target or remote damage:
# losing overlap, power, the parent, or the trigger releases pressure.
static func _squeeze(item: RobotCondition.Module, body: Fighter, rival: Fighter) -> CombatImpact:
	var query := PhysicsShapeQueryParameters3D.new()
	query.collision_mask = Fighter.BOT_LAYER
	query.exclude = [body.get_rid()]
	var space := body.get_world_3d().direct_space_state
	var frame: Basis = body.global_basis * item.data.pivot.basis
	var output := body.condition.power * item.integrity()
	var strike: CombatImpact
	for piece in body.hull.moving:
		if piece.item != item or piece.link_index % 2 != 0:
			continue
		query.shape = piece.node.shape
		query.transform = piece.node.global_transform
		var hit := space.get_rest_info(query)
		if hit.is_empty() or hit.rid != rival.get_rid():
			continue
		item.gripping = true
		var point: Vector3 = hit.point
		var pressure := -frame.y
		match item.data.weapon:
			"clamp": pressure = frame.x * (1.0 if piece.link_index == 0 else -1.0)
			"grappler": pressure = (frame.z + frame.y * 0.22).normalized()
		var limit: float = item.data.link.force * output
		var slip := (body.linear_velocity - rival.linear_velocity).slide(pressure)
		var force := pressure * limit + (slip * 45.0).limit_length(limit * 0.8)
		rival.apply_force(force, point - rival.global_position)
		body.apply_force(-force, point - body.global_position)
		if item.cooldown <= 0.0:
			item.cooldown = 0.20
			strike = CombatImpact.new(item.data.weapon, point, -hit.normal,
				item.data.link.damage * output, Vector3.ZERO, item.data.id)
	return strike


# Commit to one arc, even on a tap. Sweep the hammer face between physical
# frames in the rival's coordinates. The return stroke cannot score.
static func _smash(item: RobotCondition.Module, body: Fighter, rival: Fighter,
		before: Transform3D, now: Transform3D, volumes: Array[RobotVolume]) -> CombatImpact:
	var first := INF
	var contact := Vector3.ZERO
	for lane in [-0.14, 0.0, 0.14]:
		var toe := Vector3(lane, -item.data.size.y * 0.5, 0.0)
		var start := before * (item.previous_pose * toe)
		var end := now * (item.pose * toe)
		for volume in volumes:
			var point: Variant = volume.cast(start, end, 0.04)
			if point != null and start.distance_squared_to(point) < first:
				contact = point
				first = start.distance_squared_to(point)
	if first == INF:
		return null
	item.firing = false
	var direction := -body.global_basis.y
	var output := body.condition.power * item.integrity()
	return CombatImpact.new("hammer", rival.to_global(contact), direction, 26.0 * output,
		direction * minf(body.mass, rival.mass) * 1.6 * output, item.data.id)


static func nozzle(item: RobotCondition.Module) -> Transform3D:
	return nozzle_pose(item.data)


static func nozzle_pose(part: Dictionary) -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, -0.16), Vector3.FORWARD * part.size.z * 0.5)


static func _heat(item: RobotCondition.Module, pose: Transform3D, rival: Fighter,
		volumes: Array[RobotVolume], delta: float) -> CombatImpact:
	var jet := pose * nozzle(item)
	var contact := Vector3.ZERO
	var depth := INF
	if item.firing:
		# Cross sections of the visible cone, clipped to the target volumes.
		for step in range(1, 25):
			var distance := REACH * step / 24.0
			var axis := jet.origin - jet.basis.z * distance
			for volume in volumes:
				var point := volume.closest(axis)
				var offset := point - jet.origin
				var along := -offset.dot(jet.basis.z)
				if along <= 0 or along > REACH or along >= depth:
					continue
				if offset.slide(jet.basis.z).length() <= along * SPREAD + 0.035:
					depth = along
					contact = point
	item.tick = maxf(0.0, item.tick - delta)
	if depth == INF:
		item.exposure = maxf(0.0, item.exposure - delta * 2.0)
		return null
	item.exposure = minf(1.0, item.exposure + delta)
	if item.exposure < HOT_AFTER or item.tick > 0.0:
		return null
	item.tick = 0.13
	var strength := (2.0 + 3.0 * item.exposure) * (1.0 - 0.3 * depth / REACH)
	return CombatImpact.new("flame", rival.to_global(contact), rival.global_basis * -jet.basis.z,
		strength, Vector3.ZERO, item.data.id)


# Trace individual teeth in rival space, including both chassis' travel, arm
# motion and the actual angular distance (not the shortest wrapped angle).
# The largest bar chord misses its arc by < 7 mm at this subdivision.
static func _sweep(item: RobotCondition.Module, before: Transform3D, now: Transform3D,
		volumes: Array[RobotVolume]) -> Variant:
	var kind: String = item.data.weapon
	var teeth := 2 if kind == "horizontal" else 8
	var axis := Vector3.RIGHT if kind == "vertical" else Vector3.UP
	var steps := maxi(1, ceili(item.rotation_step / ARC_STEP))
	var radius: float = item.data.size.x * 0.5
	if kind == "vertical":
		radius = item.data.size.y * 0.5
	# A section has two cutting ends on the bar, three lanes on the drum,
	# or a ring of perimeter teeth on the saw. Sample the bar's inner edge too.
	var edges: Array[Vector3] = []
	for i in teeth:
		var angle := TAU * i / teeth
		if kind == "vertical":
			for x in [-0.21, 0.0, 0.21]:
				edges.append(Vector3(x, radius, 0).rotated(axis, angle))
		elif kind == "horizontal":
			for fraction in [0.45, 0.72, 1.0]:
				edges.append(Vector3.RIGHT.rotated(axis, angle) * radius * fraction)
		else:
			edges.append(Vector3.FORWARD.rotated(axis, angle) * radius)
	var hub := Vector3.BACK * float(PartCatalog.PARTS[kind].get("rotor_z", 0.0))
	before = before.translated_local(hub)
	now = now.translated_local(hub)
	var previous := before.rotated_local(axis, item.angle - item.rotation_step)
	for step in range(1, steps + 1):
		var t := float(step) / steps
		var next := before.interpolate_with(now, t).rotated_local(axis, item.angle - item.rotation_step * (1.0 - t))
		for edge in edges:
			var start := previous * edge
			var end := next * edge
			var closest := INF
			var contact: Variant = null
			for volume in volumes:
				var entry: Variant = volume.cast(start, end, 0.04)
				if entry != null and start.distance_squared_to(entry) < closest:
					closest = start.distance_squared_to(entry)
					contact = entry
			if contact != null:
				return contact
		previous = next
	return null


static func _cut(item: RobotCondition.Module, body: Fighter, rival: Fighter,
		contact: Vector3) -> CombatImpact:
	var kind: String = item.data.weapon
	var point := rival.to_global(contact)
	var pose := body.global_transform * item.pose
	var direction := -pose.basis.z
	var energy := item.spin * item.spin
	var damage := 8.5
	var kick := direction * 0.16
	item.cooldown = 0.14
	if kind == "horizontal":
		var center := pose * Vector3(0, 0, PartCatalog.PARTS[kind].rotor_z)
		var tangent := pose.basis.y.cross(point - center).normalized()
		kick = direction * 3.0 + tangent * 3.9 + Vector3.UP * 1.4
		damage = 52.0
	elif kind == "vertical":
		kick = direction * 2.8 + pose.basis.y * 4.8
		damage = 43.0
	item.resistance = minf(1.0, item.resistance + (0.14 if kind == "saw" else 0.56))
	if kind != "saw":
		item.spin *= 0.43
		item.cooldown = 0.32
	return CombatImpact.new(kind, point, direction, damage * energy,
		kick * body.mass * energy, item.data.id)
