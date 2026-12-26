class_name ArenaDriver
extends RefCounted

var _stuck_time := 0.0
var _reverse_time := 0.0


func command(driver: Fighter, opponent: Fighter, delta: float) -> CombatCommand:
	var result := CombatCommand.new()
	if not driver.mobile:
		result.primary = driver.global_basis.y.y < 0.0
		return result

	var offset := opponent.global_position - driver.global_position
	var reach := driver.nose_length + opponent.nose_length
	if _reverse_time > 0.0:
		_reverse_time -= delta
		result.throttle = -0.85
		return result

	# Lead a moving target, then turn on the spot if the nose isn't lined up.
	var lead := clampf((offset.length() - reach) * 0.06, 0.0, 0.4)
	var local := driver.global_basis.inverse() * (offset + opponent.linear_velocity * lead)
	var bearing := atan2(local.x, -local.z)
	result.steering = clampf(bearing * 2.4, -1.0, 1.0)
	result.throttle = clampf(1.3 - absf(bearing), 0.0, 1.0)
	result.primary = absf(bearing) < 0.45 and offset.length() < reach + 0.18

	if result.throttle > 0.5 and driver.linear_velocity.length() < 0.65:
		_stuck_time += delta
		if _stuck_time > 1.65:
			_reverse_time = 0.75
			_stuck_time = 0.0
	else:
		_stuck_time = 0.0
	return result
