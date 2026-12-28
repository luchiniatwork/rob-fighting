class_name ReplayModel
extends Node3D
## Meshes only. Flatten socket children: every part can independently move
## from mounted to loose to missing, and back again when seeking backwards.
var layout: RobotVisuals
var _parts: Array[Dictionary]
var _blade_rest: Transform3D
var _roller: Node3D
var _wear: Dictionary[String, float] = {}
var _tears: Dictionary[String, ModuleScars] = {}


func build(spec: RobotSpec, slot: int, high: bool) -> void:
	_parts = spec.parts
	layout = RobotVisuals.build(spec, FighterSkin.COLORS[slot], high)
	add_child(layout)
	for part in _parts:
		var node := layout.by_id[part.id]
		if part.parent != "":
			node.reparent(layout, false)
		match part.weapon:
			"flipper": _blade_rest = (node.get_node("Blade") as Node3D).transform
			"flame": FighterSkin.add_jet(node, RobotWeapons.nozzle_pose(part))
			"lifter":
				_roller = ArenaMetal.cylinder(layout, 0.068, part.size.x * 0.88, Vector3.ZERO,
					ArenaMetal.paint(Color("a2b3c2"), 0.46))


func show_pose(sample: ReplayTape.RobotPose, steady: bool) -> void:
	global_transform = sample.chassis
	for i in _parts.size():
		var part := _parts[i]
		var id: String = part.id
		var node := layout.by_id[id]
		var lost := bool(sample.flags[i] & ReplayTape.LOST)
		if part.weapon == "lifter":
			_roller.visible = not lost
			_roller.transform = sample.roller
		node.visible = not lost or sample.loose.has(id)
		if not node.visible:
			continue
		var pose := sample.poses[i]
		var state := sample.state[i]
		if lost:
			node.global_transform = sample.loose[id]
		else:
			node.transform = part.transform if part.weapon == "flipper" else pose
		if part.has("link"):
			for link in sample.links[id].size():
				node.get_node("Link%d" % link).transform = pose.affine_inverse() * sample.links[id][link]
		elif part.weapon == "flipper":
			node.get_node("Blade").transform = sample.loose_pivots[id] if lost else part.transform.affine_inverse() * pose * _blade_rest
		elif part.weapon == "flame":
			node.get_node("Jet").visible = not lost and bool(sample.flags[i] & ReplayTape.FIRING)
		elif part.weapon in RobotWeapons.ROTOR_SPEED:
			var axis := Vector3.RIGHT if part.weapon == "vertical" else Vector3.UP
			var rotor := node.get_node("Rotor") as Node3D
			if lost:
				rotor.transform = sample.loose_pivots[id]
			else:
				rotor.basis = Basis(axis, 0.0 if steady else state.z)
		elif part.function == "drive":
			var hub := node.get_node("Hub") as Node3D
			if lost:
				hub.transform = sample.loose_pivots[id]
			else:
				hub.position.y = RobotHull.RADIUS - WheelDrive.EXTENDED + state.y
				hub.rotation.x = state.z
		var loss := 1.0 if lost else 1.0 - state.x / float(PartCatalog.PARTS[part.definition].armor)
		if loss != _wear.get(id, 0.0):
			layout.wear(id, loss)
			_wear[id] = loss
			if _tears.has(id) and (loss < 0.15 or (_tears[id].exposed and loss < 0.5)):
				_tears[id].free()
				_tears.erase(id)
			if loss >= 0.15 and not _tears.has(id):
				_tears[id] = ModuleScars.mount(node, part, sample.flags[i] >> ReplayTape.SHAPE_SHIFT)
			if loss >= 0.5:
				_tears[id].split(part.power_w > 0 or part.function == "power")
