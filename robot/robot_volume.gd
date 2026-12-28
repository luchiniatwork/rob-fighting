class_name RobotVolume
extends RefCounted
## Chassis-local query geometry, one per solid proxy. No scene or physics
## indices: a sweep can cross a whole opponent between two physics frames.
var bounds: AABB
var _pose: Transform3D
var _inverse: Transform3D
var _half: Vector3
var _blade: bool
var _cylinder: bool


func _init(size: Vector3, blade := false, cylinder := false) -> void:
	_half = size * 0.5
	_blade = blade
	_cylinder = cylinder


func place(pose: Transform3D) -> void:
	_pose = pose
	_inverse = pose.inverse()
	bounds = pose * AABB(-_half, _half * 2.0)


func closest(point: Vector3) -> Vector3:
	return _pose * _local_closest(_inverse * point)


func _local_closest(point: Vector3) -> Vector3:
	if _cylinder:
		var radial := Vector2(point.x, point.z).limit_length(_half.x)
		return Vector3(radial.x, clampf(point.y, -_half.y, _half.y), radial.y)
	var inside := point.clamp(-_half, _half)
	if _blade and inside.y * _half.z > inside.z * _half.y:
		# The ramp is a triangular prism. Above the slope, project onto the
		# diagonal from the low lip (-Y,-Z) to the heel (+Y,+Z).
		var slope := Vector2(_half.y, _half.z)
		var t := clampf(Vector2(point.y, point.z).dot(slope) / slope.length_squared(), -1.0, 1.0)
		inside.y = _half.y * t
		inside.z = _half.z * t
	return inside


# Sweep a round tooth (or a zero-radius damage ray). The broad box only
# rejects. Advance to the supporting plane at the closest point; convexity
# guarantees we cannot step over an earlier contact. Return the point on
# the actual part, not on the expanded box or on the tooth centreline.
func cast(start: Vector3, end: Vector3, radius := 0.0) -> Variant:
	const EPSILON := 0.00001
	if bounds.grow(radius + EPSILON).intersects_segment(start, end) == null:
		return null
	var at := _inverse * start
	var finish := _inverse * end
	for step in 16:
		var surface := _local_closest(at)
		var offset := surface - at
		var gap := offset.length() - radius
		if gap <= EPSILON:
			return _pose * surface
		var approach := (finish - at).dot(offset.normalized())
		if approach < gap - EPSILON or approach <= 0.0:
			return null
		at = at.lerp(finish, minf(1.0, gap / approach))
	return null
