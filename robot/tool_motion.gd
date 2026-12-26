class_name ToolMotion
extends RefCounted
## Use the same pivot and stroke in the editor and the arena.

const SAW_DROP := 0.18


static func arm_pose(arm: Dictionary, stroke: float) -> Transform3D:
	var pivot: Vector3 = Vector3.BACK * arm.size.z * 0.5
	var turn := Basis(Vector3.RIGHT, -0.39 * stroke)
	return arm.transform * Transform3D(turn, pivot - turn * pivot)
