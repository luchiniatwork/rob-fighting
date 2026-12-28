class_name WheelDrive
extends RefCounted
## One damped strut per installed cassette. Only the track layer can support
## a driven wheel: riding on another fighter never restores controlled drive.
const EXTENDED := 0.390
const TRAVEL := 0.080
const GRIP := 2.6

var wheels: Array[RobotCondition.Module] = []
var top_speed := 0.0
var turn_rate := 0.0
var _query := PhysicsRayQueryParameters3D.new()
var _queued_force := Vector3.ZERO
var _queued_torque := Vector3.ZERO
var _queued_frame := -1


func _init(condition: RobotCondition) -> void:
	_query.collision_mask = Fighter.TRACK_LAYER
	for item: RobotCondition.Module in condition.modules.values():
		if item.data.function == "drive":
			wheels.append(item)


# Reuse the workshop calibration, but only for installed cassettes and
# the surviving mass distribution. The original spec may serve both slots.
func calibrate(body: Fighter) -> void:
	var speed := 0.0
	var thrust := 0.0
	for wheel in wheels:
		if wheel.intact():
			var motor: Dictionary = PartCatalog.PARTS[wheel.data.definition]
			speed += motor.speed
			thrust += motor.thrust
	top_speed = speed / maxi(body.axles.size(), 1)
	turn_rate = RobotAssembly.turn_limit(thrust, body.center_of_mass, body.inertia.y)


# Jolt integrates apply_force after match callbacks. If the geometry changes
# first, withdraw just this step's strut forces and moments before changing
# the mass. Do not rewind velocities or cancel collision/weapon impulses.
func cancel_step(body: Fighter) -> void:
	if _queued_frame == Engine.get_physics_frames() and Engine.is_in_physics_frame():
		body.apply_central_force(-_queued_force)
		body.apply_torque(-_queued_torque)
		_queued_frame = -1


func step(body: Fighter, state: PhysicsDirectBodyState3D) -> bool:
	_queued_frame = Engine.get_physics_frames()
	_queued_force = Vector3.ZERO
	_queued_torque = Vector3.ZERO
	var frame := state.transform.basis
	var forward := (-frame.z).slide(Vector3.UP).normalized()
	var right := forward.cross(Vector3.UP)
	var command := body.command
	var grounded := false
	var sprung := body.mass / maxi(body.axles.size(), 1)
	var yaw := -command.steering * turn_rate
	var target := command.throttle * top_speed
	if command.brake:
		target = 0.0
		yaw = 0.0
	for wheel in wheels:
		wheel.grounded = false
		wheel.compression_m = 0.0
		wheel.force_n = Vector3.ZERO
		wheel.load = 0.0
		wheel.stalled = false
		if not wheel.intact() or frame.y.y <= 0.58:
			wheel.load_s = 0.0
			continue
		var mount := wheel.pose.origin
		_query.from = state.transform * mount
		_query.to = _query.from - frame.y * EXTENDED
		var hit := state.get_space_state().intersect_ray(_query)
		if hit.is_empty() or hit.normal.y < 0.65:
			wheel.load_s = 0.0
			continue
		wheel.contact = hit.position
		var offset := wheel.contact - state.transform.origin
		var arm := offset - frame * body.center_of_mass
		var speed := state.linear_velocity + state.angular_velocity.cross(arm)
		var normal: Vector3 = hit.normal
		wheel.compression_m = clampf(EXTENDED - _query.from.distance_to(wheel.contact), 0.0, TRAVEL)
		# About 45 mm static sag at design mass. The cylinder is the bump
		# stop; the spring can push but never pull a jumping robot down.
		var support := sprung * clampf(218.0 * wheel.compression_m - 21.0 * speed.dot(normal), 0.0, 40.0)
		if support <= 0.0:
			wheel.load_s = 0.0
			continue
		grounded = true
		wheel.grounded = true
		state.apply_force(normal * support, offset)
		# The cassette also resists pitching on its loaded strut. Bound
		# the reaction by the load and the installed cassette's footprint.
		var moment: float = support * wheel.data.size.z * 0.5
		var pitch := frame.z.dot(normal) * 70.0 - state.angular_velocity.dot(right) * 8.0
		var reaction := right * clampf(sprung * pitch, -moment, moment)
		state.apply_torque(reaction)
		var motor: Dictionary = PartCatalog.PARTS[wheel.data.definition]
		var output := body.condition.power * wheel.integrity()
		var limit := minf(motor.thrust * output, sprung * 24.0)
		var yaw_error := yaw - state.angular_velocity.y
		var steer := clampf(yaw_error * mount.x * sprung * 5.5, -limit, limit)
		var gain := 12.0 if command.brake else (1.6 if is_zero_approx(target) else 5.0)
		var thrust := (target - forward.dot(state.linear_velocity)) * gain * sprung
		# Back off as the nose rises under hard acceleration. This keeps
		# the cutting edge low without manufacturing a second axle.
		if thrust > 0.0 and not command.brake:
			thrust = minf(thrust, limit * (1.0 - 0.6 * smoothstep(0.04, 0.16, -frame.z.y)))
		# Reserve motor headroom for differential steering, even at full throttle.
		var reserve := minf(limit, absf(yaw_error) * absf(mount.x) * sprung * 5.5)
		var drive := clampf(thrust, reserve - limit, limit - reserve) + steer
		var lateral := -speed.dot(right) * sprung * 9.0
		wheel.force_n = (forward * drive + right * lateral).limit_length(GRIP * support)
		state.apply_force(wheel.force_n, offset)
		var net := normal * support + wheel.force_n
		_queued_force += net
		_queued_torque += reaction + arm.cross(net)
		var effort := absf(forward.dot(wheel.force_n)) / maxf(1.0, motor.thrust)
		var request := maxf(absf(command.throttle), absf(command.steering))
		var speed_ratio := clampf(absf(speed.dot(forward)) / motor.speed, 0.0, 1.0)
		var loaded := request > 0.5 and speed_ratio < 0.08 and effort > 0.6 * output and output > 0
		wheel.load_s = wheel.load_s + state.step if loaded else 0.0
		wheel.stalled = wheel.load_s > 0.3
		wheel.load = clampf(effort + 0.25 * speed_ratio * request, 0.0, 1.0) if output > 0 else 0.0
	return grounded
