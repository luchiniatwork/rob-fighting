class_name FighterSkin
extends Node3D

const Metal = preload("res://combat/metal.gd")
const COLORS := [Color("00b3d5"), Color("f87122")]

var _fighter: Fighter
var reduced_motion := false
var high_quality := false
var _wear: Dictionary[String, float] = {}
var _tears: Dictionary[String, ModuleScars] = {}
var _effects: ModuleEffects
var layout: RobotVisuals
var _roller: MeshInstance3D
var _blade: Node3D
var _rest_angle := 0.0
var _pivot := Vector3.ZERO
var _wheels: Array[Node3D] = []
var _dark := Metal.paint(Color("1d2734"), 0.4)
var _rubber := Metal.paint(Color("0c131b"))
var _alloy := Metal.paint(Color("a2b3c2"), 0.46)
var _white := Metal.paint(Color("eff8ff"), 0.1, 0.18)
var _paint: Material


func build(body: Fighter, slot: int) -> void:
	_fighter = body
	_paint = Metal.paint(COLORS[slot], 0.18, 0.1)
	if body.spec.has_layout():
		layout = RobotVisuals.build(body.spec, COLORS[slot], high_quality)
		add_child(layout)
		_effects = ModuleEffects.new()
		_effects.high_quality = high_quality
		add_child(_effects)
		body.detached.connect(_detach)
		for part in body.spec.parts:
			if part.function == "drive":
				var hub: Node3D = layout.by_id[part.id].get_node("Hub")
				hub.position.y = RobotHull.AXLE_Y
				_wheels.append(hub)
			if part.weapon == "lifter":
				var cylinder := body.hull.roller.shape as CylinderShape3D
				_roller = Metal.cylinder(self, cylinder.radius, cylinder.height, Vector3.ZERO, _alloy)
				_roller.transform = body.hull.roller.transform
			if part.weapon == "flame":
				add_jet(layout.by_id[part.id], RobotWeapons.nozzle(body.condition.modules[part.id]))
			if part.weapon == "flipper":
				_blade = layout.by_id[part.id].get_node("Blade")
				_rest_angle = _blade.rotation.x
				_pivot = body.hinge() - part.transform.origin
		return
	var size := body.spec.hull_size
	var half := size * 0.5
	Metal.box(self, size, Vector3.ZERO, _dark)
	Metal.box(self, size * Vector3(0.97, 0.6, 0.94), Vector3.UP * half.y * 0.47, _paint)
	Metal.box(self, size * Vector3(0.65, 0.13, 0.8), Vector3.UP * half.y, _dark)
	# Exposed skid plate and chassis rails on the underside after a flip.
	Metal.box(self, size * Vector3(0.55, 0.05, 0.78), Vector3.DOWN * half.y, _rubber)
	for side in [-1, 1]:
		var x: float = side * half.x
		Metal.box(self, Vector3(0.29, 0.14, size.z), Vector3(x, half.y, 0), _paint)
		Metal.box(self, Vector3(0.21, 0.15, 0.1), Vector3(x, half.y, -half.z * 0.92), _white)
		Metal.box(self, Vector3(0.11, 0.042, size.z * 0.91), Vector3(x * 0.68, -half.y, 0), _paint)
		for z in [-0.66, 0.42]:
			Metal.cylinder(self, 0.047, 0.025, Vector3(x, half.y + 0.07, half.z * z), _dark)
		for z in [0.63, 0.78]:
			Metal.box(self, Vector3(0.275, 0.02, 0.074), Vector3(x, half.y + 0.07, half.z * z), _dark).rotation.y = side * 0.3
		Metal.box(self, Vector3(0.24, 0.1, 0.07), Vector3(x * 0.66, 0.0, half.z), _paint)
		# White arrow on the roof, visible even in the widest camera shot.
		Metal.box(self, Vector3(half.x * 0.61, 0.04, 0.16),
			Vector3(x * 0.22, half.y + 0.055, -half.z * 0.2), _white).rotation.y = -side * 0.63
	for i in 4:
		Metal.box(self, Vector3(half.x * 0.75, 0.055, 0.05),
			Vector3(0, half.y + 0.04, half.z * (0.23 + i * 0.115)), _alloy)
	for axle in body.axles:
		_add_tyre(axle, body.tyre_radius)
	_add_tool(body, size)


func _add_tyre(axle: Vector3, radius: float) -> void:
	var tyre := Metal.cylinder(self, radius, 0.21, axle, _rubber)
	tyre.rotation.z = PI * 0.5
	Metal.cylinder(tyre, radius * 0.62, 0.23, Vector3.ZERO, _alloy)
	Metal.cylinder(tyre, radius * 0.34, 0.25, Vector3.ZERO, _paint)
	for i in 8:
		var angle := i * PI / 4.0
		var offset := Vector3(sin(angle), 0, cos(angle)) * radius
		Metal.box(tyre, Vector3(0.09, 0.21, 0.024), offset, _dark).rotation.y = angle
	_wheels.append(tyre)


func _add_tool(body: Fighter, size: Vector3) -> void:
	_blade = Node3D.new()
	add_child(_blade)
	_blade.position = body.hinge()
	var ramp := body.spec.weapon == &"wedge"
	Metal.place(_blade, _slope(body.tool_profile), Vector3.ZERO, _paint if ramp else _alloy)
	var length := Fighter.EXTENSION
	Metal.box(_blade, Vector3(size.x, 0.052, 0.1), Vector3(0, 0.02, -length + 0.04), _dark)
	if not ramp:
		Metal.cylinder(_blade, 0.12, size.x, Vector3(0, 0.16, 0), _dark).rotation.z = PI * 0.5
		for side in [-1, 1]:
			Metal.box(_blade, Vector3(0.24, 0.08, length),
				Vector3(side * size.x * 0.3, 0.117, -length * 0.5), _paint).rotation.x = -0.19
	else:
		var height := body.tool_profile[1].y
		for side in [-1, 1]:
			var x: float = side * size.x * 0.32
			Metal.box(self, size * Vector3(0.17, 0.35, 0.62), Vector3(x, size.y * 0.58, size.z * 0.19), _dark)
			Metal.box(self, Vector3(0.1, 0.05, size.z * 0.55), Vector3(x, size.y * 0.74, size.z * 0.19), _alloy)
			var brace := Vector3(0.105, 0.045, Vector2(length, height).length() * 0.95)
			var center := Vector3(x, height * 0.5, -length * 0.5)
			Metal.box(_blade, brace, center, _dark).rotation.x = -atan2(height, length)


func _slope(points: PackedVector3Array) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)
	for i in [0, 2, 1, 3, 4, 5, 1, 2, 4, 2, 5, 4, 0, 3, 2, 2, 3, 5, 0, 1, 3, 1, 4, 3]:
		surface.add_vertex(points[i])
	surface.generate_normals()
	return surface.commit()


static func add_jet(parent: Node3D, nozzle: Transform3D) -> void:
	var plume := Node3D.new()
	plume.name = "Jet"
	parent.add_child(plume)
	plume.transform = nozzle
	plume.hide()
	for scale_factor in [1.0, 0.73, 0.48]:
		var length: float = RobotWeapons.REACH * scale_factor
		var cone := CylinderMesh.new()
		cone.top_radius = 0.035
		cone.bottom_radius = length * RobotWeapons.SPREAD * scale_factor
		cone.height = length
		var color := Color("ff531560") if scale_factor == 1.0 else Color("ffb62d98")
		if scale_factor < 0.5:
			color = Color("fff4a3dd")
		var heat := Metal.paint(color, 0.0, 0.65)
		heat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		heat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var shell := Metal.place(plume, cone, Vector3.FORWARD * length * 0.5, heat)
		shell.rotation.x = PI * 0.5
		shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _detach(scrap: LooseModule) -> void:
	# Do not duplicate socket subtrees: each gets its own loose body.
	var model := layout.by_id[scrap.part_id]
	if _fighter.condition.modules[scrap.part_id].data.has("link"):
		layout.sync_links(_fighter.condition.modules[scrap.part_id])
	_effects.stop(scrap.part_id)
	layout.wear(scrap.part_id, 1.0)
	for child in model.get_children():
		if child.name != &"Jet" and not layout.by_id.has(String(child.name)):
			var copy := child.duplicate() as Node3D
			scrap.add_child(copy)
			# The loose body is already raised. The skin animated the blade
			# inside a stationary mount, so transfer it in world space.
			if child == _blade:
				copy.global_transform = _blade.global_transform
	model.hide()


func _damage(item: RobotCondition.Module, node: Node3D) -> void:
	var part := item.data
	var id: String = part.id
	# Career installs may already have lost armor before this bout.
	var loss := 1.0 - item.remaining / float(PartCatalog.PARTS[part.definition].armor)
	if loss <= _wear.get(id, 0.0):
		return
	_wear[id] = loss
	layout.wear(id, loss)
	if loss < 0.15:
		return
	if not _tears.has(id):
		_tears[id] = ModuleScars.mount(node, part, item.struck_shape)
	if not item.damage_source.is_empty():
		_effects.vent(id)
	if loss >= 0.50 or item.bent:
		_tears[id].split(part.power_w > 0.0 or part.function == "power")


func _sync_modules(delta: float) -> void:
	var condition := _fighter.condition
	if _roller:
		_roller.visible = condition.ramp.intact()
	for item in condition.modules.values():
		var part: Dictionary = item.data
		var node := layout.by_id[part.id]
		node.visible = item.intact()
		if not node.visible:
			continue
		if part.has("link"):
			layout.sync_links(item)
		_damage(item, node)
		if part.parent != "":
			node.transform = condition.modules[part.parent].pose.affine_inverse() * item.pose
		elif part.weapon == "lifter" or item.dented:
			node.transform = item.pose
		if part.function == "drive":
			node.get_node("Hub").position.y = RobotHull.RADIUS - WheelDrive.EXTENDED + item.compression_m
		if part.weapon == "flame":
			node.get_node("Jet").visible = item.firing
		elif part.weapon in RobotWeapons.ROTOR_SPEED:
			var rotor: Node3D = node.get_node("Rotor")
			var axis := Vector3.RIGHT if part.weapon == "vertical" else Vector3.UP
			if reduced_motion:
				rotor.rotate_object_local(axis, delta * 4.5 * item.spin)
			else:
				rotor.basis = Basis(axis, item.angle)


func _process(delta: float) -> void:
	if layout:
		_sync_modules(0.0 if _fighter.freeze else delta)
		_effects.update(_fighter, _tears, delta, reduced_motion)
	var spin := _fighter.global_basis.z.dot(_fighter.linear_velocity) * delta / _fighter.tyre_radius
	for wheel in _wheels:
		if layout:
			wheel.rotation.x += spin * _fighter.tyre_radius / 0.25
		else:
			wheel.rotate_object_local(Vector3.UP, -spin)
	if not _blade:
		return
	var elapsed := Fighter.RELOAD - _fighter.reloading
	var stroke := minf(elapsed / Fighter.SWING, (0.55 - elapsed) / 0.4)
	if layout:
		stroke = _fighter.condition.ramp.stroke
	var angle := maxf(0.0, stroke) * Fighter.FLIP_ANGLE
	_blade.rotation.x = _rest_angle + angle
	_blade.position = _pivot - _pivot.rotated(Vector3.RIGHT, angle)
