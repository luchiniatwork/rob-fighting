class_name ArenaDriver
extends RefCounted

enum Skill { ROOKIE, CLUB, ACE }

var skill := Skill.CLUB
var _reaction := 0.0
var _held := CombatCommand.new()
var _stuck_time := 0.0
var _reverse_time := 0.0


func command(driver: Fighter, opponent: Fighter, delta: float) -> CombatCommand:
	# Rookies only reassess a few times per second. All levels operate the
	# same controls; no skill-dependent changes to assembly or forces.
	if skill == Skill.ROOKIE:
		_reaction -= delta
		if _reaction > 0.0:
			return _held
		_reaction = 0.32
		_held = _drive(driver, opponent, _reaction)
		_held.throttle *= 0.67
		return _held
	return _drive(driver, opponent, delta)


func _drive(driver: Fighter, opponent: Fighter, delta: float) -> CombatCommand:
	var result := CombatCommand.new()
	if not driver.mobile:
		if driver.global_basis.y.y < 0.0:
			result.trigger(driver.condition.ramp.data.group if driver.condition.ramp else 1)
		return result

	var offset := opponent.global_position - driver.global_position
	var reach := driver.nose_length + opponent.nose_length
	if _reverse_time > 0.0:
		_reverse_time -= delta
		result.throttle = -0.85
		return result

	# Lead a moving target, then turn on the spot if the nose isn't lined up.
	var lead := clampf((offset.length() - reach) * 0.06, 0.0, 0.4)
	if skill == Skill.ROOKIE:
		lead = 0.0
	elif skill == Skill.ACE:
		# Estimate intercept from closing range and compensate for our own skid.
		lead = clampf((offset.length() - reach) / maxf(4.0, driver.spec.top_speed), 0.0, 0.55)
		offset -= driver.global_basis.x * driver.linear_velocity.dot(driver.global_basis.x) * lead * 0.5
	var local := driver.global_basis.inverse() * (offset + opponent.linear_velocity * lead)
	var bearing := atan2(local.x, -local.z)
	result.steering = clampf(bearing * 2.4, -1.0, 1.0)
	if skill == Skill.ACE:
		result.steering = clampf(bearing * 3.2 + driver.angular_velocity.y * 0.18, -1.0, 1.0)
	result.throttle = clampf(1.3 - absf(bearing), 0.0, 1.0)
	var in_range := absf(bearing) < 0.45 and offset.length() < reach + 0.18
	if not driver.spec.has_layout():
		result.primary = in_range
	for item in driver.condition.tools:
		if not item.intact():
			continue
		var pose := driver.global_transform * item.pose
		var aim := pose.affine_inverse() * opponent.global_position
		match item.data.weapon:
			"flipper":
				if in_range:
					result.trigger(item.data.group)
			"flame":
				if aim.z < 0 and -aim.z < RobotWeapons.REACH + 0.9 and absf(aim.x) < 0.85:
					result.trigger(item.data.group)
			"horizontal", "vertical", "saw", "":
				# Spin up during approach; the arm and each child can be wired separately.
				if aim.z < 0 and absf(aim.x) < 2.0 and offset.length() < 9.0:
					result.trigger(item.data.group)

	if result.throttle > 0.5 and driver.linear_velocity.length() < 0.65:
		_stuck_time += delta
		if _stuck_time > (0.95 if skill == Skill.ACE else 1.65):
			_reverse_time = 0.45 if skill == Skill.ACE else 0.75
			_stuck_time = 0.0
	else:
		_stuck_time = 0.0
	return result
