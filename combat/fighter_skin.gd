class_name FighterSkin
extends Node3D

const Metal = preload("res://combat/metal.gd")
const COLORS := [Color("00b3d5"), Color("f87122")]

var _fighter: Fighter
var layout: RobotVisuals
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
		layout = RobotVisuals.build(body.spec, COLORS[slot])
		add_child(layout)
		for part in body.spec.parts:
			if part.function == "drive":
				var hub: Node3D = layout.by_id[part.id].get_node("Hub")
				hub.position.y = 0.25 - body.spec.hull_size.y * 0.5 - Fighter.CLEARANCE
				_wheels.append(hub)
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


func _process(delta: float) -> void:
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
	var angle := maxf(0.0, stroke) * 1.18
	_blade.rotation.x = _rest_angle + angle
	_blade.position = _pivot - _pivot.rotated(Vector3.RIGHT, angle)
