class_name ToolMotion
extends RefCounted
## Use the same pivot and stroke in the editor and the arena.

const SAW_DROP := 0.18
const HAMMER_LENGTH := 0.92
const LIFT_ANGLE := 1.04


static func hammer_pose(pivot: Transform3D, stroke: float) -> Transform3D:
	var angle := lerpf(0.98, -0.38, stroke)
	return pivot.rotated_local(Vector3.RIGHT, angle).translated_local(Vector3.FORWARD * HAMMER_LENGTH)


static func lift_pose(part: Dictionary, stroke: float, angle := LIFT_ANGLE) -> Transform3D:
	var heel := Vector3(0, -part.size.y, part.size.z) * 0.5
	var turn := Basis(Vector3.RIGHT, angle * stroke)
	return part.transform * Transform3D(turn, heel - turn * heel)


# A forward ramp is a triangular prism rotating about X. Compare the
# obstacle with the actual triangle, not the empty high corners of the
# swept cuboid. A separating gap of d metres cannot close in less than
# d / radius radians, so even a collision between sample poses is covered.
static func blade_crosses(part: Dictionary, box: AABB) -> bool:
	var half: Vector3 = part.size * 0.5
	if absf(box.get_center().x - part.transform.origin.x) >= half.x + box.size.x * 0.5:
		return false
	var angle := Fighter.FLIP_ANGLE if part.weapon == "flipper" else LIFT_ANGLE
	if box.end.y <= part.transform.origin.y - half.y:
		return false
	var stroke := 0.0
	var radius := maxf(part.size.z, part.size.y)
	var slope := Vector3(0, half.z, -half.y).normalized()
	while stroke <= 1.0:
		var pose := lift_pose(part, stroke, angle)
		var tip := pose * Vector3(0, -half.y, -half.z)
		var top := pose * Vector3(0, half.y, half.z)
		# Separating axes of the box, the underside, heel and sloping face.
		var gap := maxf(box.position.y - maxf(tip.y, top.y), box.position.z - top.z)
		gap = maxf(gap, tip.z - box.end.z)
		var local := pose.inverse() * box
		gap = maxf(gap, maxf(-half.y - local.end.y, local.position.z - half.z))
		var normal := pose.basis * slope
		gap = maxf(gap, (box.get_center() - pose.origin).dot(normal) - box.size.dot(normal.abs()) * 0.5)
		if gap <= 0.0001:
			return true
		stroke += gap / (radius * angle)
	return false


static func arm_pose(arm: Dictionary, stroke: float) -> Transform3D:
	var pivot: Vector3 = Vector3.BACK * arm.size.z * 0.5
	var turn := Basis(Vector3.RIGHT, -0.39 * stroke)
	return arm.transform * Transform3D(turn, pivot - turn * pivot)
