class_name ReplayTape
extends RefCounted
## A disposable rolling window, sampled once per live 60 Hz tick. Frames
## contain values only. No Node, mutable condition, command or receipt.
const LIMIT := 18 * 60
const LOST := 1
const FIRING := 2
const GRIPPING := 4
const SHAPE_SHIFT := 3

class RobotPose:
	var chassis: Transform3D
	# Indexed in immutable spec.parts order. Link transforms are hull-local;
	# detached modules use the recorded loose body's world frame instead.
	var poses: Array[Transform3D] = []
	var state := PackedVector4Array() # armor remaining, compression, angle, stroke
	var flags := PackedInt32Array()
	var links: Dictionary[String, Array] = {}
	var loose: Dictionary[String, Transform3D] = {}
	var loose_pivots: Dictionary[String, Transform3D] = {}
	var roller: Transform3D

	func _init(body: Fighter, skin: FighterSkin) -> void:
		chassis = body.global_transform
		if body.hull.roller:
			roller = body.hull.roller.transform
		for part in body.spec.parts:
			var item := body.condition.modules[part.id]
			poses.append(item.pose)
			var angle := item.angle
			if part.function == "drive":
				angle = (skin.layout.by_id[part.id].get_node("Hub") as Node3D).rotation.x
			elif skin.reduced_motion and part.weapon in RobotWeapons.ROTOR_SPEED:
				var rotor: Node3D = skin.layout.by_id[part.id].get_node("Rotor")
				angle = rotor.rotation.x if part.weapon == "vertical" else rotor.rotation.y
			state.append(Vector4(item.remaining, item.compression_m, angle, item.stroke))
			flags.append(int(not item.intact()) * LOST | int(item.firing) * FIRING \
				| int(item.gripping) * GRIPPING | (item.struck_shape << SHAPE_SHIFT))
			if part.has("link"):
				links[part.id] = item.frames.duplicate()
		for scrap in body.debris:
			loose[scrap.part_id] = scrap.global_transform
			# The copied child stops following the chassis at detachment.
			# In particular a broken wheel no longer rolls with surviving hubs.
			for pivot in ["Blade", "Hub", "Rotor"]:
				var child := scrap.get_node_or_null(pivot) as Node3D
				if child:
					loose_pivots[scrap.part_id] = child.transform
					break

class Frame:
	var camera: Transform3D
	var bots: Array[RobotPose] = []
	var gates: Array[Transform3D] = []
	var hazards := PackedVector2Array() # piston height / drum angle, ready lamp
	var events: Array[Dictionary] = []
	var elapsed := 0.0

var _frames: Array[Frame] = []
var _first := 0
var _pending: Array[Dictionary] = []
var step := 1.0 / 60.0


func size() -> int:
	return _frames.size()


func frame(index: int) -> Frame:
	return _frames[(_first + index) % LIMIT]


func note(slot: int, kind: String, point: Vector3, priority: int, damage := 0.0, broken := []) -> void:
	_pending.append({"victim": slot, "kind": kind, "point": point, "priority": priority,
		"damage": damage, "broken": broken.duplicate()})


func capture(fighters: Array[Fighter], skins: Array[FighterSkin], arena: FoundryArena,
		camera: FightCamera, elapsed: float, delta: float) -> void:
	step = delta
	var sample := Frame.new()
	sample.camera = camera.global_transform
	sample.elapsed = elapsed
	sample.events = _pending
	_pending = []
	for slot in 2:
		sample.bots.append(RobotPose.new(fighters[slot], skins[slot]))
	for gate in arena.sliders:
		sample.gates.append(gate.global_transform)
	for device in arena.devices:
		sample.hazards.append(device.recorded_pose())
	if _frames.size() < LIMIT:
		_frames.append(sample)
	else:
		_frames[_first] = sample
		_first = (_first + 1) % LIMIT


# Highlight a fall first, then machinery, broken parts and strikes. Group
# clusters of repeated hits so each press moves to a distinct incident.
func highlights() -> Array[int]:
	var marks: Array[int] = []
	var best := -1
	var priority := 0
	for i in range(size() - 1, -1, -1):
		for event in frame(i).events:
			if event.priority > priority:
				priority = event.priority
				best = i
		if best >= 0 and (i == 0 or (best - i) * step >= 0.8):
			marks.append(best)
			priority = 0
			best = -1
	if marks.is_empty():
		marks.append(size() - 1)
	marks.sort_custom(func(a: int, b: int): return _priority(a) > _priority(b))
	return marks


func _priority(index: int) -> int:
	var result := 0
	for event in frame(index).events:
		result = maxi(result, event.priority)
	return result
