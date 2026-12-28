class_name DriveTrial
extends RefCounted
## Practice-only protocol. One turn, then a fresh build reverses into the
## Foundry wall, tools idle. Read the same struts and packs as normal play.
## Keep the short wall sample separate from actual time to depletion.
const SETTLE := 0.5
const TURN_END := SETTLE + 1.4
const LAUNCH_END := SETTLE + 0.25
const SAMPLE_START := SETTLE + 3.0
const SAMPLE_END := SAMPLE_START + 2.0

var predicted := {}
var measured := {}
var previous := {}
var elapsed := 0.0
var turning := true
var done := false
var _start_speed := 0.0
var _turn := 0.0
var _watts := 0.0
var _energy_j := 0.0
var _force := 0.0
var _stalls := 0
var _samples := 0


func reset(body: Fighter) -> void:
	var watts := 0.0
	var thrust := 0.0
	var stalls := false
	var sprung := body.mass / body.axles.size()
	for part in body.spec.parts:
		if part.function == "control":
			watts += part.power_w
		if part.function == "drive":
			var limit := minf(part.motor.thrust, sprung * minf(24.0, part.motor.grip * 9.8))
			thrust += limit
			stalls = stalls or limit > part.motor.thrust * WheelDrive.STALL_EFFORT
			watts += part.power_w * limit / part.motor.thrust
	predicted = {"accel": body.spec.acceleration, "turn": body.spec.turn_rate,
		"force": thrust, "watts": watts, "stall_pct": 100.0 if stalls else 0.0,
		"runtime": 3600.0 * body.condition.capacity_wh / watts}
	measured = {}
	turning = true
	done = false
	elapsed = 0.0
	_turn = 0.0
	_force = 0.0
	_watts = 0.0
	_energy_j = 0.0
	_stalls = 0
	_samples = 0


func start_reverse() -> bool:
	if not turning or elapsed < TURN_END - 0.00001:
		return false
	measured.turn = _turn / maxi(1, _samples)
	_samples = 0
	turning = false
	elapsed = 0.0
	return true


func command() -> CombatCommand:
	var input := CombatCommand.new()
	if elapsed >= SETTLE - 0.00001:
		if turning:
			input.steering = 1.0
		else:
			input.throttle = -1.0
	return input


func observe(body: Fighter, delta: float) -> void:
	elapsed += delta
	if turning:
		if elapsed > TURN_END - 0.5 + 0.00001:
			_turn += absf(body.angular_velocity.y)
			_samples += 1
		return
	_energy_j += body.condition.draw_w * delta
	# Steering and acceleration have separate starts. Allow one command
	# tick for _integrate_forces to queue the first driven step.
	if elapsed <= SETTLE + delta + 0.00001:
		_start_speed = body.linear_velocity.x
	elif not measured.has("accel") and elapsed >= LAUNCH_END + delta - 0.00001:
		measured.accel = (_start_speed - body.linear_velocity.x) / (elapsed - SETTLE - delta)
	if elapsed > SAMPLE_START + 0.00001 and not measured.has("watts"):
		_watts += body.condition.draw_w
		_samples += 1
		var stalled := false
		for wheel in body.running_gear.wheels:
			_force += absf(wheel.force_n.dot(body.global_basis.z))
			stalled = stalled or wheel.stalled
		_stalls += int(stalled)
		if elapsed >= SAMPLE_END - 0.00001:
			measured.watts = _watts / _samples
			measured.force = _force / _samples
			measured.stall_pct = 100.0 * _stalls / _samples
			measured.projected = 3600.0 * body.condition.capacity_wh / measured.watts
	if body.condition.energy_wh <= 0.0:
		measured.runtime = elapsed
		measured.energy_wh = _energy_j / 3600.0
		measured.mean_w = _energy_j / elapsed
		done = true
