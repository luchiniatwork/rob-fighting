class_name JawMotion
extends RefCounted
## Each pivot carries either a single overhead link or two opposed jaws.
## Even indices are teeth; odd indices are their beams. All poses are hull-local.


static func sizes(part: Dictionary) -> Array[Vector3]:
	var beam := Vector3(0.10, 0.10, part.link.length)
	var boxes: Array[Vector3] = [part.size, beam]
	if part.weapon == "clamp":
		boxes.append_array([part.size, beam])
	return boxes


static func poses(part: Dictionary, stroke: float) -> Array[Transform3D]:
	var frames: Array[Transform3D] = []
	var link: Dictionary = part.link
	var angle := lerpf(link.open, link.closed, stroke)
	var length: float = link.length
	if part.weapon == "clamp":
		for side: int in [-1, 1]:
			var hinge: Transform3D = part.pivot.translated_local(Vector3(0.18 * side, -0.31, 0))
			var arm := hinge.rotated_local(Vector3.UP, -side * angle)
			frames.append(arm.translated_local(Vector3(-0.07 * side, 0, -length)))
			frames.append(arm.translated_local(Vector3.FORWARD * length * 0.5))
	else:
		var arm: Transform3D = part.pivot.rotated_local(Vector3.RIGHT, angle)
		frames.append(arm.translated_local(Vector3(0, 0.045 - part.size.y * 0.5, -length)))
		frames.append(arm.translated_local(Vector3.FORWARD * length * 0.5))
	return frames


static func center(part: Dictionary, frames: Array[Transform3D]) -> Transform3D:
	var pose: Transform3D = part.pivot
	pose.origin = Vector3.ZERO
	for frame in frames:
		pose.origin += frame.origin / frames.size()
	return pose


# Individual parked boxes for picking and framing. Never hit-test the
# empty space between the two fingers or the module's mass centroid.
static func parked_boxes(part: Dictionary) -> Array[AABB]:
	var result: Array[AABB] = []
	if not part.has("link"):
		result.append(part.transform * AABB(-part.size * 0.5, part.size))
		return result
	var frames := poses(part, 0.0)
	var boxes := sizes(part)
	for i in frames.size():
		result.append(frames[i] * AABB(-boxes[i] * 0.5, boxes[i]))
	return result


# Cover continuous rotation between samples too. Every corner follows a
# circular arc of radius < 2 m. Its maximum distance from the chord is
# r * (1 - cos(half step)). A box around the endpoints plus that allowance
# encloses the entire intervening stroke, not just a set of discrete poses.
static func sweep(part: Dictionary) -> Array[AABB]:
	const STEPS := 24
	var padding := 2.0 * (1.0 - cos((part.link.closed - part.link.open) / (2.0 * STEPS))) + 0.0001
	var result: Array[AABB] = []
	var boxes := sizes(part)
	var previous := poses(part, 0.0)
	for step in range(1, STEPS + 1):
		var current := poses(part, float(step) / STEPS)
		for i in boxes.size():
			var box := AABB(-boxes[i] * 0.5, boxes[i])
			result.append((previous[i] * box).merge(current[i] * box).grow(padding))
		previous = current
	return result
