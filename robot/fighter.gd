class_name Fighter
extends RigidBody3D
## One simulated body. The deck, tyre shapes and low tool profile all collide.
## Units: arena metres, kg, seconds, radians. The weapon impulse is in N·s.
const TRACK_LAYER := 1
const BOT_LAYER := 4
const CLEARANCE := 0.085
const RELOAD := 2.25
const SWING := 0.15
const EXTENSION := 0.74

var spec: RobotSpec
var condition: RobotCondition
var last_transform: Transform3D
var _last_velocity := Vector3.ZERO
var _contact_sum := Vector3.ZERO
var _contact_count := 0
var _ram_cooldown := 0.0
var _ramp_shape: CollisionShape3D
var _ramp_index := -1
var _ramp_contact := false
var _lift_point := Vector3.ZERO
var _flip: CombatImpact
var command := CombatCommand.new()
var mobile := false
var reloading := 0.0
var nose_length: float
var _hinge: Vector3
var _blade_length := EXTENSION
var tool_profile: PackedVector3Array
var axles: Array[Vector3] = []
var tyre_radius: float
var _on_floor := false
var _tyres: Array[int] = []
var _strike := PhysicsShapeQueryParameters3D.new()
var _spent := false


func assemble(build: RobotSpec) -> void:
	spec = build
	condition = RobotCondition.new(build)
	mass = spec.mass
	center_of_mass_mode = CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = spec.center_of_mass
	continuous_cd = true
	can_sleep = false
	collision_layer = BOT_LAYER
	collision_mask = TRACK_LAYER | 2 | BOT_LAYER
	max_contacts_reported = 24
	physics_material_override = PhysicsMaterial.new()
	physics_material_override.friction = 0.055
	angular_damp = 0.22

	var half := spec.hull_size * 0.5
	var deck := BoxShape3D.new()
	deck.size = spec.hull_size
	_shape(deck, Vector3.ZERO)
	tyre_radius = half.y + 0.015
	var wheel := CylinderShape3D.new()
	wheel.height = 0.21
	wheel.radius = tyre_radius
	# The grid's drive cassettes sit inside the footprint. Two support
	# contacts per side keep the low chassis stable over the floor.
	var track := half.x - 0.135 if spec.has_layout() else half.x + 0.065
	for x in [-1, 1]:
		for z in [-1, 1]:
			var axle := Vector3(x * track, tyre_radius - half.y - CLEARANCE, z * half.z * 0.65)
			axles.append(axle)
			_tyres.append(_shape(wheel, axle, PI * 0.5))

	_hinge = Vector3(0.0, -half.y - 0.04, -half.z)
	var heel := half.y * (1.55 if spec.weapon == &"wedge" else 0.65)
	var blade_width := spec.hull_size.x
	if spec.has_layout():
		nose_length = half.z
		var ramp: Dictionary = {}
		for part in spec.parts:
			var bounds: AABB = part.transform * AABB(-part.size * 0.5, part.size)
			nose_length = maxf(nose_length, -bounds.position.z)
			if part.weapon in ["horizontal", "vertical"]:
				var radius: float = part.size.x * 0.5 if part.weapon == "horizontal" else part.size.y * 0.5
				var hub_z: float = part.transform.origin.z + PartCatalog.PARTS[part.definition].rotor_z
				nose_length = maxf(nose_length, radius - hub_z)
			if part.weapon in ["wedge", "flipper", "lifter"]:
				ramp = part
		if ramp.is_empty():
			return
		_hinge = ramp.transform.origin + Vector3(0, -ramp.size.y, ramp.size.z) * 0.5
		_blade_length = ramp.size.z
		blade_width = ramp.size.x
		heel = ramp.size.y
	else:
		nose_length = half.z + EXTENSION
	var blade := ConvexPolygonShape3D.new()
	for x in [-1, 1]:
		var width: float = blade_width * 0.5 * x
		tool_profile.append(Vector3(width, 0.0, 0.0))
		tool_profile.append(Vector3(width, heel, 0.0))
		tool_profile.append(Vector3(width, 0.0, -_blade_length))
	blade.points = tool_profile
	blade.margin = 0.01
	_ramp_index = _shape(blade, hinge())
	_ramp_shape = get_child(-1)
	var sweep := BoxShape3D.new()
	sweep.size = Vector3(blade_width, 0.65, _blade_length + 0.22)
	_strike.shape = sweep
	_strike.collision_mask = BOT_LAYER
	_strike.exclude = [get_rid()]


func hinge() -> Vector3:
	return _hinge


func _shape(shape: Shape3D, offset: Vector3, roll := 0.0) -> int:
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position = offset
	collider.rotation.z = roll
	add_child(collider)
	return get_shape_owners().size() - 1


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	_on_floor = false
	var contact := Vector3.ZERO
	var wheels := 0
	_contact_count = 0
	_ramp_contact = false
	_contact_sum = Vector3.ZERO
	for i in state.get_contact_count():
		var surface := state.get_contact_collider_object(i) as CollisionObject3D
		if surface is Fighter:
			_contact_sum += state.get_contact_local_position(i)
			_contact_count += 1
			if state.get_contact_local_shape(i) == _ramp_index:
				_ramp_contact = true
				_lift_point = state.get_contact_local_position(i)
		if surface == null or (surface.collision_layer & TRACK_LAYER) == 0:
			continue
		_on_floor = true
		var axle := _tyres.find(state.get_contact_local_shape(i))
		# Disabled cassettes remain passive skid supports, never drive contacts.
		if axle != -1 and condition.drive[axle / 2] > 0.0:
			wheels += 1
			contact += axles[axle]

	# Sliding on the lid or being carried by a rival isn't controlled mobility.
	# Conversely, neither idling nor deliberately pushing a wall is a failure.
	mobile = wheels > 0 and state.transform.basis.y.y > 0.58 and spec.acceleration > 0.0 and condition.can_drive()
	if not mobile:
		return

	var frame := state.transform.basis
	var forward := (-frame.z).slide(Vector3.UP).normalized()
	var right := forward.cross(Vector3.UP)
	# Losing one cassette leaves the other pushing off-axis. Preserve some
	# counter-steer to limp home, but not full straight-line authority.
	var output := (condition.drive.x + condition.drive.y) * 0.5
	var pull := (condition.drive.x - condition.drive.y) * command.throttle
	var yaw_error := -(command.steering * output + pull * 0.58) * spec.turn_rate - state.angular_velocity.y
	var speed_error := command.throttle * spec.top_speed * sqrt(output) - forward.dot(state.linear_velocity)
	var traction := spec.acceleration * output
	var thrust := clampf(speed_error * 5.0, -traction, traction)
	if command.brake:
		thrust = clampf(-forward.dot(state.linear_velocity) * 12.0, -traction, traction)
	elif is_zero_approx(command.throttle):
		thrust *= 0.32
	var grip := clampf(-right.dot(state.linear_velocity) * 9.0, -traction, traction)
	var drive := forward * thrust + right * grip
	var offset := frame * (contact / wheels - Vector3.UP * tyre_radius)
	# Drive at the footprint, not at the COM. Opposing traction on the two
	# tracks supplies a yaw couple independent of travel direction.
	state.apply_force(mass * drive.limit_length(traction), offset)
	var arm := spec.hull_size.x * 0.5
	var steer := forward * mass * clampf(yaw_error * arm * 4.0, -traction, traction) * 0.5
	state.apply_force(steer, offset + right * arm)
	state.apply_force(-steer, offset - right * arm)


# Downward speed arrested by the floor this step, in m/s. Ignore upward
# launches and sustained contact while rolling or sliding.
func landing_speed() -> float:
	if not _on_floor:
		return 0.0
	return maxf(0.0, minf(linear_velocity.y, 0.0) - _last_velocity.y)


func touching_rival() -> bool:
	return _contact_count > 0


func flipper_strength() -> float:
	return condition.power * (condition.ramp.integrity() if condition.ramp else 1.0)


func advance_tool(delta: float) -> void:
	_flip = null
	_ram_cooldown = maxf(0.0, _ram_cooldown - delta)
	var ramp := condition.ramp
	var previous := ramp.stroke if ramp else 0.0
	RobotWeapons.advance(self, delta)
	if ramp and ramp.data.weapon == "lifter":
		if ramp.intact():
			# Unlike the flipper's impulse, this is a slow, load-bearing wedge.
			# The same rotating convex hull scoops, carries and sets down.
			_ramp_shape.rotation.x = ToolMotion.LIFT_ANGLE * ramp.stroke
			# Count one real catch per rise for attack and equipment targets.
			# All lift comes from the shape above, not a damage impulse.
			if ramp.stroke == 0.0:
				_spent = false
			elif ramp.stroke > previous and _ramp_contact and not _spent:
				_flip = CombatImpact.new("lifter", _lift_point, global_basis.y, 0.0, Vector3.ZERO, ramp.data.id)
				ramp.hits += 1
				_spent = true
		return
	if spec.weapon != &"flipper" or (ramp and not ramp.intact()) or condition.power <= 0.0:
		return
	var strength := flipper_strength()
	var group: int = ramp.data.group if ramp else 1
	reloading = maxf(0.0, reloading - delta * strength)
	if _ramp_shape.disabled and reloading < RELOAD - 0.55:
		_ramp_shape.disabled = false
	# Keep the valve live through the short hop of a head-on collision.
	# A recovery stroke, unlike a strike, needs the lid against the ground.
	var overturned := global_basis.y.y < 0.58
	if command.held(group) and reloading <= 0.0 and (not overturned or _on_floor):
		reloading = RELOAD
		_spent = overturned
		if _spent:
			# The lid is on the floor: lever the nose off it instead.
			apply_impulse(Vector3.UP * mass * 3.7 * sqrt(strength), -global_basis.z * spec.hull_size.z * 0.41)
	if _spent or reloading < RELOAD - SWING:
		return

	# Sweep during extension only; at most one impulse per charge. Strike
	# off-centre so a flank catch rolls the target instead of pitching it.
	_strike.transform = global_transform.translated_local(hinge() + Vector3(0, 0.305, -_blade_length * 0.5))
	for hit in get_world_3d().direct_space_state.intersect_shape(_strike):
		var rival := hit.collider as Fighter
		if not rival:
			continue
		var forward := -global_basis.z
		var lever := to_global(hinge() + Vector3.FORWARD * _blade_length) - rival.global_position
		lever = lever.slide(Vector3.UP).limit_length(0.37)
		# The raised blade must not also collide at its parked position.
		_ramp_shape.disabled = true
		# Limit the actuator's tip speed against a very light opponent.
		var load := minf(mass, rival.mass)
		rival.apply_impulse((Vector3.UP * 5.2 + forward * 2.1) * load * sqrt(strength), lever)
		apply_impulse(-forward * mass * 0.8, global_basis * hinge())
		var point := to_global(hinge() + Vector3(0, 0.16, -_blade_length))
		_flip = CombatImpact.new("flipper", point, forward, 11.0 * strength)
		if ramp:
			ramp.hits += 1
			_flip.tool_id = ramp.data.id
		_spent = true
		break


func remember_motion() -> void:
	last_transform = global_transform
	_last_velocity = linear_velocity


func impacts(rival: Fighter, delta: float) -> Array[CombatImpact]:
	var hits := RobotWeapons.contacts(self, rival, delta)
	if _flip:
		hits.append(_flip)
	# The rigid bodies already exchange momentum. Charge for the incoming
	# kinetic energy once, not every frame of a low-speed push or wall pin.
	if _contact_count > 0 and _ram_cooldown <= 0.0:
		var line := (rival.global_position - global_position).slide(Vector3.UP).normalized()
		var approach := _last_velocity.dot(line)
		var closing := approach - rival._last_velocity.dot(line)
		if approach > 2.5 and closing > 3.0:
			var energy := minf(22.0, 0.008 * mass * approach * closing)
			var incoming := (_last_velocity - rival._last_velocity).slide(Vector3.UP)
			hits.append(CombatImpact.new("ram", _contact_sum / _contact_count, incoming, energy))
			_ram_cooldown = 0.35
	return hits


func receive(hit: CombatImpact) -> Dictionary:
	var offset := hit.point - global_position
	var lateral := offset.slide(hit.incoming).slide(Vector3.UP).length()
	var edge := 0.0
	if hit.kind != "flame" and absf(hit.incoming.y) < 0.75:
		edge = smoothstep(0.38, 0.86, lateral)
	hit.glancing = edge > 0.5
	hit.damage *= 1.0 - 0.52 * edge
	if not hit.impulse.is_zero_approx():
		hit.impulse *= 1.0 - 0.32 * edge
		apply_impulse(hit.impulse, offset.limit_length(1.25))
	var result := condition.strike(to_local(hit.point), global_basis.inverse() * hit.incoming,
		hit.damage, hit.kind)
	if condition.ramp and not condition.ramp.intact():
		_ramp_shape.set_deferred("disabled", true)
	if not condition.can_drive():
		mobile = false
	return result
