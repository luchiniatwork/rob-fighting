class_name RobotAssembly
extends RefCounted
## No live nodes or shared condition. Never use an incomplete preview for play.
## Each spec.parts record has a hull-local transform (-Z forward), local size,
## normalized mass, actual mass_kg, armor, power_w and cost. The string fields
## id, definition, function, weapon, parent and socket plus group (1/2) let
## combat link condition, attachments and controls by stable blueprint IDs.


static func build(draft: RobotBlueprint, enforce_cap: bool = true) -> RobotSpec:
	var report := preview(draft, enforce_cap)
	return report.spec if report.errors.is_empty() else null


static func preview(draft: RobotBlueprint, enforce_cap: bool = true) -> Dictionary:
	var report := BlueprintValidator.check(draft, enforce_cap)
	var spec := RobotSpec.new()
	report.spec = spec
	spec.display_name = draft.display_name
	spec.hull_size = PartCatalog.HULL
	spec.parts.assign(report.records)
	spec.mass = 0.0
	spec.center_of_mass = Vector3.ZERO
	spec.weapon = &""
	var thrust := 0.0
	var speeds := 0.0
	var drives := 0
	for part in spec.parts:
		spec.mass += part.mass
		spec.center_of_mass += part.transform.origin * part.mass
		if part.function == "drive":
			var def: Dictionary = PartCatalog.PARTS[part.definition]
			thrust += def.thrust
			speeds += def.speed
			drives += 1
		if part.weapon != "" and (spec.weapon in [&"", &"wedge"] or part.weapon == "flipper"):
			spec.weapon = StringName(part.weapon)
	if spec.mass > 0.0:
		spec.center_of_mass /= spec.mass

	var inertia := 0.0
	for part in spec.parts:
		inertia += moment(part.mass, part.size, part.transform, spec.center_of_mass).y
	report.inertia = inertia
	var traction := _traction(spec.center_of_mass)
	spec.acceleration = clampf(traction * thrust / maxf(1.0, spec.mass), 0.0, 24.0)
	spec.top_speed = speeds / maxi(drives, 1)
	spec.turn_rate = turn_limit(thrust, spec.center_of_mass, inertia)
	return report


static func _traction(center: Vector3) -> float:
	return clampf(1.0 - absf(center.x) * 0.65, 0.6, 1.0)


static func turn_limit(thrust: float, center: Vector3, yaw_inertia: float) -> float:
	return clampf(0.08 * _traction(center) * thrust / maxf(yaw_inertia, 1.0), 0.0, 4.8)


# Principal-axis approximation in chassis coordinates. Rotate the cuboid's
# intrinsic moments into this frame, then apply the parallel-axis theorem.
static func moment(mass: float, size: Vector3, pose: Transform3D, center: Vector3) -> Vector3:
	var distance := pose.origin - center
	var squared := size * size / 12.0
	var frame := pose.basis
	var spread := distance * distance + frame.x * frame.x * squared.x \
		+ frame.y * frame.y * squared.y + frame.z * frame.z * squared.z
	return mass * Vector3(spread.y + spread.z, spread.x + spread.z, spread.x + spread.y)
