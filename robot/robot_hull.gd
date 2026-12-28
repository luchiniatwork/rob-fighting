class_name RobotHull
extends RefCounted
## Physical proxies only. Every shape is a direct child of the same chassis.
## Keep the blueprint ID, never a physics-server index (indices can change).
const RADIUS := 0.25
const AXLE_Y := RADIUS - (WheelDrive.EXTENDED - WheelDrive.TRAVEL)

class Piece:
	var item: RobotCondition.Module
	var node: CollisionShape3D
	var volume: RobotVolume
	var offset: Transform3D
	var rotor := false
	var link_index := -1

	func sync() -> void:
		var pose := item.frames[link_index] if link_index >= 0 else item.pose * offset
		if rotor:
			pose = pose.rotated_local(Vector3.UP, item.angle)
		if not node.transform.is_equal_approx(pose):
			node.transform = pose
		volume.place(pose)


var pieces: Array[Piece] = []
var moving: Array[Piece] = []
var ramp: CollisionShape3D
var roller: CollisionShape3D


func _init(body: Fighter) -> void:
	for item: RobotCondition.Module in body.condition.modules.values():
		var part := item.data
		var size: Vector3 = part.size
		if part.has("link"):
			var boxes := JawMotion.sizes(part)
			for i in boxes.size():
				var piece := _add(body, item, _box(boxes[i]))
				piece.link_index = i
				piece.sync()
			continue
		match part.definition:
			"wedge", "lifter", "flipper":
				var blade := ConvexPolygonShape3D.new()
				var points := PackedVector3Array()
				for x in [-size.x * 0.5, size.x * 0.5]:
					points.append(Vector3(x, -size.y * 0.5, size.z * 0.5))
					points.append(Vector3(x, size.y * 0.5, size.z * 0.5))
					points.append(Vector3(x, -size.y * 0.5, -size.z * 0.5))
				blade.points = points
				ramp = _add(body, item, blade).node
				# The heel of the lift remains a load-bearing pivot at full travel.
				if part.weapon == "lifter":
					roller = _add(body, item, _cylinder(0.068, size.x * 0.88),
						Vector3(0, -size.y * 0.5 + 0.068, size.z * 0.5 - PartCatalog.CELL), PI * 0.5).node
					moving.pop_back()
			"fork":
				_add(body, item, _box(Vector3(size.x, 0.09, 0.12)), Vector3(0, 0, -0.03))
				for x in [-0.27, 0.0, 0.27]:
					_add(body, item, _box(Vector3(0.13, 0.12, size.z)), Vector3(x, 0, 0))
			"cage":
				for y in [-0.24, 0.25]:
					_add(body, item, _box(Vector3(size.x, 0.11, size.z)), Vector3(0, y, 0))
				for x in [-0.19, 0.19]:
					_add(body, item, _box(Vector3(0.10, size.y, size.z * 0.84)), Vector3(x, 0, 0))
			"fin":
				_add(body, item, _box(size * Vector3(0.24, 1, 0.94)))
			"hammer":
				_add(body, item, _box(size))
				_add(body, item, _box(Vector3(0.10, 0.10, ToolMotion.HAMMER_LENGTH)),
					Vector3.BACK * ToolMotion.HAMMER_LENGTH * 0.5)
			"horizontal", "vertical":
				var hub := Vector3.BACK * float(PartCatalog.PARTS[part.definition].rotor_z)
				# The solid core sits inside the swept teeth, never a disk filling the bar's path.
				if part.weapon == "horizontal":
					_add(body, item, _box(Vector3(size.x, 0.20, size.z)), Vector3.DOWN * 0.09)
					_add(body, item, _cylinder(0.22, 0.06), hub)
					_add(body, item, _box(Vector3(size.x - 0.08, 0.10, 0.14)), hub).rotor = true
				else:
					_add(body, item, _box(Vector3(size.x, 0.24, 0.29)), Vector3(0, -0.045, 0.11))
					_add(body, item, _cylinder(size.y * 0.405, size.x), hub, PI * 0.5)
			"saw":
				_add(body, item, _cylinder(size.x * 0.42, 0.06))
			_:
				if part.function == "drive":
					_add(body, item, _box(size * Vector3(0.7, 0.48, 1)))
					_add(body, item, _cylinder(RADIUS, size.x - 0.015), Vector3.UP * AXLE_Y, PI * 0.5)
				else:
					_add(body, item, _box(size))

	balance(body)


# Detach each lost subtree in one pass. Multiple proxies on a single
# module belong to one loose body. Only survivors contribute mass.
func damage(body: Fighter) -> void:
	body.running_gear.cancel_step(body)
	var loose: Dictionary[String, LooseModule] = {}
	for piece: Piece in pieces.duplicate():
		var item: RobotCondition.Module = piece.item
		if item.intact():
			if item.dented:
				piece.sync()
			continue
		pieces.erase(piece)
		moving.erase(piece)
		if piece.node == ramp:
			ramp = null
		elif piece.node == roller:
			roller = null
		if not body.is_inside_tree():
			piece.node.free()
			continue
		var id: String = item.data.id
		if not loose.has(id):
			loose[id] = LooseModule.new()
			loose[id].release(body, item)
		piece.node.reparent(loose[id])
		piece.node.disabled = false
	balance(body)
	for scrap in loose.values():
		body.add_scrap(scrap)


# This is one rigid chassis, not a joint solver. Calibrate moving masses at
# their parked assembly poses like the workshop, never at the arbitrary
# instant of a hit. Permanent deformation, unlike a stroke, shifts balance.
func _mass_pose(item: RobotCondition.Module) -> Transform3D:
	return item.pose if item.dented else item.data.transform


func balance(body: Fighter) -> void:
	body.axles.clear()
	for piece in pieces:
		if piece.item.data.function == "drive" and piece.node.shape is CylinderShape3D:
			body.axles.append(piece.node.position)
	var mass := 0.0
	var center := Vector3.ZERO
	for item: RobotCondition.Module in body.condition.modules.values():
		if item.intact():
			mass += item.data.mass
			center += _mass_pose(item).origin * item.data.mass
	if mass <= 0.0:
		body.freeze = true
		body.running_gear.calibrate(body)
		return
	center /= mass
	var inertia := Vector3.ZERO
	for item: RobotCondition.Module in body.condition.modules.values():
		if item.intact():
			inertia += RobotAssembly.part_moment(item.data, _mass_pose(item), center)
	body.mass = mass
	body.center_of_mass = center
	body.inertia = inertia.max(Vector3.ONE * 0.01)
	body.running_gear.calibrate(body)


func _box(size: Vector3) -> BoxShape3D:
	var box := BoxShape3D.new()
	box.size = size
	return box


func _cylinder(radius: float, width: float) -> CylinderShape3D:
	var wheel := CylinderShape3D.new()
	wheel.radius = radius
	wheel.height = width
	return wheel


func _add(body: Fighter, item: RobotCondition.Module, shape: Shape3D, at := Vector3.ZERO, roll := 0.0) -> Piece:
	var piece := Piece.new()
	piece.item = item
	piece.offset = Transform3D(Basis(Vector3.BACK, roll), at)
	piece.node = CollisionShape3D.new()
	piece.node.set_meta("part_id", item.data.id)
	if item.data.weapon in RobotWeapons.ROTOR_SPEED and (shape is CylinderShape3D or at.z < 0.0):
		piece.node.set_meta("rotor", true)
	shape.margin = 0.006
	piece.node.shape = shape
	if shape is CylinderShape3D:
		var diameter: float = shape.radius * 2.0
		piece.volume = RobotVolume.new(Vector3(diameter, shape.height, diameter), false, true)
	elif shape is BoxShape3D:
		piece.volume = RobotVolume.new(shape.size)
	else:
		piece.volume = RobotVolume.new(item.data.size, true)
	item.volumes.append(piece.volume)
	piece.sync()
	body.add_child(piece.node)
	pieces.append(piece)
	if item in body.condition.tools:
		moving.append(piece)
	return piece


func update_tools() -> void:
	for piece in moving:
		if piece.item.intact():
			piece.sync()
