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

	# Yaw inertia about the actual balance point (parallel axis theorem).
	var inertia := 0.0
	for part in spec.parts:
		var offset: Vector3 = part.transform.origin - spec.center_of_mass
		var size: Vector3 = part.size
		inertia += part.mass * (offset.x * offset.x + offset.z * offset.z
			+ (size.x * size.x + size.z * size.z) / 12.0)
	report.inertia = inertia
	var traction := clampf(1.0 - absf(spec.center_of_mass.x) * 0.65, 0.6, 1.0)
	spec.acceleration = clampf(traction * thrust / maxf(1.0, spec.mass), 0.0, 24.0)
	spec.top_speed = speeds / maxi(drives, 1)
	spec.turn_rate = clampf(0.08 * traction * thrust / maxf(inertia, 1.0), 0.0, 4.8)
	return report
