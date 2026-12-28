class_name ArenaDriver
extends RefCounted

enum Skill { ROOKIE, CLUB, ACE }
enum Tactic { PRESS, FLANK, COUNTER, CYCLE }

var tactic := Tactic.PRESS
var track: FoundryArena
var read := RivalRead.new()
var _waited := 0.0
var _last_hits := 0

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
		read.respond(_held, driver)
		_held.throttle *= 0.67
		return _held
	var result := _drive(driver, opponent, delta)
	read.respond(result, driver)
	return result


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
		lead = clampf((offset.length() - reach) / maxf(4.0, driver.top_speed()), 0.0, 0.55)
		offset -= driver.global_basis.x * driver.linear_velocity.dot(driver.global_basis.x) * lead * 0.5
	var route := offset + opponent.linear_velocity * lead
	if tactic == Tactic.FLANK:
		# Choose a damaged drive when possible. Arc wider on approach, then
		# aim at that cassette instead of turning straight back to centre.
		var side := -1 if opponent.condition.drive.x < opponent.condition.drive.y else 1
		route += opponent.global_basis.x * side * lerpf(0.48, 2.05, smoothstep(2.5, 6.0, offset.length()))
		route += opponent.global_basis.z * 0.36
	if track and track.ring and driver.position.slide(Vector3.UP).length() > 0.65:
		route = -driver.position.slide(Vector3.UP)
	if track and (tactic != Tactic.PRESS or skill == Skill.ACE):
		route = _avoid(driver.global_position, route)
	var local := driver.global_basis.inverse() * route
	var bearing := atan2(local.x, -local.z)
	result.steering = clampf(bearing * 2.4, -1.0, 1.0)
	if skill == Skill.ACE:
		result.steering = clampf(bearing * 3.2 + driver.angular_velocity.y * 0.18, -1.0, 1.0)
	result.throttle = clampf(1.3 - absf(bearing), 0.0, 1.0)
	if track and track.ring and offset.length() > reach + 0.5:
		var radius := driver.position.slide(Vector3.UP).length()
		# Allow time for real wheel braking before overshooting the small ring.
		if radius <= 0.65 or driver.linear_velocity.dot(-driver.position.normalized()) > radius * 4.5:
			result.throttle = 0.0
			result.brake = true
	if tactic == Tactic.COUNTER:
		# Hold the centre line to spin up or let a charge miss. Don't camp
		# against an idle opponent, and never wait beside a side wall.
		_waited += delta
		if _waited < 0.85 and offset.length() > 4.4 and absf(driver.position.x) < 7:
			result.throttle = 0.0
			result.brake = true
		elif offset.length() < 3.0:
			_waited = 0.0
	var in_range := absf(bearing) < 0.45 and offset.length() < reach + 0.18
	if not driver.spec.has_layout():
		result.primary = in_range
	var hits := 0
	for item in driver.condition.tools:
		hits += item.hits
		if not item.intact():
			continue
		var pose := driver.global_transform * item.pose
		var aim := pose.affine_inverse() * opponent.global_position
		if item.data.has("link"):
			var hinge: Transform3D = driver.global_transform * item.data.pivot
			var target := hinge.affine_inverse() * opponent.global_position
			# Slow down before overrunning a long stroke. Aim to put the
			# teeth over the front half of the opponent, not its far side.
			if item.gripping or (absf(target.x) < 0.9 and target.z < 0.0):
				var gap: float = -target.z - item.data.link.length
				var closing := maxf(0, hinge.basis.z.dot(opponent.linear_velocity - driver.linear_velocity))
				result.throttle = minf(result.throttle, clampf(gap * 0.20, 0.18, 0.80))
				if gap < 1.25:
					result.trigger(item.data.group)
				if gap < 0.45 + closing * closing / maxf(1.0, 1.8 * driver.spec.acceleration):
					result.throttle = 0.0
					result.brake = true
				elif gap < 1.5:
					result.throttle = minf(result.throttle, 0.22)
			continue
		match item.data.weapon:
			"flipper":
				if in_range:
					result.trigger(item.data.group)
			"hammer":
				var pivot: Transform3D = driver.global_transform * item.data.pivot
				var relative := opponent.linear_velocity - driver.linear_velocity
				var intercept := pivot.affine_inverse() * (opponent.global_position + relative * 0.14)
				if absf(intercept.x) < 0.81 and -intercept.z > 0.0 and -intercept.z < 1.85:
					result.trigger(item.data.group)
			"lifter":
				if absf(bearing) < 0.42 and offset.length() < 2.35:
					result.trigger(item.data.group)
			"flame":
				if aim.z < 0 and -aim.z < RobotWeapons.REACH + 0.9 and absf(aim.x) < opponent.spec.hull_size.x * 0.5 + 0.25:
					result.trigger(item.data.group)
			"horizontal", "vertical", "saw", "":
				# Spin up during approach; the arm and each child can be wired separately.
				if aim.z < 0 and absf(aim.x) < 2.0 and offset.length() < 9.0:
					result.trigger(item.data.group)

	if tactic == Tactic.CYCLE and hits > _last_hits:
		# Break contact to recover rotor speed or reset a striker. Do not
		# back into the perimeter if already pinned there.
		_last_hits = hits
		if absf(driver.position.x) < 7.3 and absf(driver.position.z) < 4.8:
			_reverse_time = 0.48
	if result.throttle > 0.5 and driver.linear_velocity.length() < 0.65:
		_stuck_time += delta
		if _stuck_time > (0.95 if skill == Skill.ACE else 1.65):
			_reverse_time = 0.45 if skill == Skill.ACE else 0.75
			_stuck_time = 0.0
	else:
		_stuck_time = 0.0
	return result


func _avoid(origin: Vector3, route: Vector3) -> Vector3:
	var line := route.slide(Vector3.UP)
	if line.length_squared() < 4.0:
		return route
	if track.venue == FoundryArena.Venue.BREAKWATER:
		var end := origin + line
		if origin.x * end.x < 0 and absf(origin.z) > 3.0:
			return Vector3(0, 0, signf(origin.z) * 1.6) - origin.slide(Vector3.UP)
	for device in track.devices:
		if device is LaunchPlate and device.cooldown > 0.75:
			continue
		var to_hazard := (device.global_position - origin).slide(Vector3.UP)
		var along := to_hazard.dot(line.normalized())
		if along <= 0 or along > minf(4.8, line.length()):
			continue
		var lateral := to_hazard.slide(line.normalized())
		if lateral.length() < 1.6:
			var side := line.normalized().cross(Vector3.UP)
			if side.dot(device.global_position) > 0:
				side = -side
			return to_hazard + side * 2.2
	return route
