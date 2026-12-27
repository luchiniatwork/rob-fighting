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


static func arm_pose(arm: Dictionary, stroke: float) -> Transform3D:
	var pivot: Vector3 = Vector3.BACK * arm.size.z * 0.5
	var turn := Basis(Vector3.RIGHT, -0.39 * stroke)
	return arm.transform * Transform3D(turn, pivot - turn * pivot)
