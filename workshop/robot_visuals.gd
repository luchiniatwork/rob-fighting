class_name RobotVisuals
extends Node3D
## Pure presentation: attach at the fighter's hull origin. Move/hide a parent
## node to move/hide its children. Gameplay owns animation and condition.

const STEEL := Color("8799a9")
const LIGHT := Color("d7e4e5")
const GUNMETAL := Color("384755")
const DARK := Color("17212d")
const RUBBER := Color("0a101a")
const LAMP := Color("58fada")
const DEFAULT_PAINT := Color("ff702a")
static var _finish: ImageTexture
var by_id: Dictionary[String, Node3D] = {}
var _paint: Color
var _materials := {}


static func build(spec: RobotSpec, paint: Color = DEFAULT_PAINT) -> RobotVisuals:
	var model := RobotVisuals.new()
	model.name = "Build"
	model._paint = paint
	# The hull is a collision envelope, not a visible plate. Empty cells stay open.
	var poses := {}
	for part in spec.parts:
		var node := Node3D.new()
		node.name = part.id
		model.by_id[part.id] = node
		poses[part.id] = part.transform
	for part in spec.parts:
		var node: Node3D = model.by_id[part.id]
		if part.parent == "":
			model.add_child(node)
			node.transform = part.transform
		else:
			model.by_id[part.parent].add_child(node)
			node.transform = poses[part.parent].affine_inverse() * part.transform
		model._detail(node, part)
	return model


func _detail(node: Node3D, part: Dictionary) -> void:
	var size: Vector3 = part.size - Vector3(0.015, 0, 0.015)
	var top := size.y / 2.0
	match part.definition:
		"wedge", "flipper":
			_ramp(node, size, part.definition == "flipper")
		"drive", "torque", "sprint", "cleat":
			_wheel(node, size)
		"hammer":
			for side in [-1, 1]:
				_box(by_id[part.parent], Vector3(side * 0.13, 0.21, -0.13), Vector3(0.065, 0.16, 0.27), _paint)
			_box(node, Vector3.BACK * ToolMotion.HAMMER_LENGTH * 0.5, Vector3(0.10, 0.10, ToolMotion.HAMMER_LENGTH), GUNMETAL)
			_box(node, Vector3(0, 0.053, 0.46), Vector3(0.06, 0.015, 0.76), _paint)
			_cylinder(node, Vector3(0, 0, ToolMotion.HAMMER_LENGTH), 0.088, 0.35, STEEL).rotation.z = PI / 2
			_box(node, Vector3.ZERO, size, STEEL)
			_box(node, Vector3(0, -0.125, 0), Vector3(size.x, 0.07, size.z), DARK)
			for x in [-0.09, 0.09]:
				_box(node, Vector3(x, 0.02, 0), Vector3(0.065, 0.29, size.z + 0.016), _paint)
		"lifter":
			_ramp(node, size, false)
			for side in [-1, 1]:
				_box(node, Vector3(0.28 * side, 0.026, 0), Vector3(0.17, 0.052, size.z), _paint).rotation.x = -0.19
				_box(node, Vector3(0.28 * side, -0.04, -0.52), Vector3(0.17, 0.075, 0.05), LIGHT)
		"duplex":
			_box(node, Vector3.ZERO, size, GUNMETAL)
			for x in [-0.23, 0.23]:
				_cylinder(node, Vector3(x, top, -0.06), 0.09, 0.065, _paint)
				_cylinder(node, Vector3(x, top + 0.035, -0.06), 0.046, 0.025, LAMP)
		"cage":
			_box(node, Vector3(0, -top + 0.06, 0), Vector3(size.x, 0.12, size.z), STEEL)
			for x in [-0.19, 0.19]:
				_box(node, Vector3(x, 0, 0), Vector3(0.10, size.y, size.z * 0.84), GUNMETAL)
			_box(node, Vector3(0, top - 0.05, 0), Vector3(size.x, 0.1, size.z), _paint)
			for x in [-0.12, 0.0, 0.12]:
				_box(node, Vector3(x, top, 0), Vector3(0.05, 0.012, 0.20), LIGHT).rotation.y = 0.35
		"fork":
			_box(node, Vector3(0, 0, -0.03), Vector3(size.x, 0.09, 0.12), GUNMETAL)
			for x in [-0.27, 0.27, 0.0]:
				_box(node, Vector3(x, 0, 0), Vector3(0.13, 0.12, size.z), _paint)
				_cylinder(node, Vector3(x, 0.06, -0.03), 0.048, 0.025, LIGHT)
		"saw", "horizontal":
			var radius := minf(size.x, size.z) / 2.0
			if part.definition == "horizontal":
				_box(node, Vector3(0, -0.09, 0), Vector3(size.x, 0.2, size.z), DARK)
			var rotor := _rotor(node, part)
			if part.definition == "horizontal":
				_box(rotor, Vector3(0, 0.02, 0), Vector3(size.x, 0.10, 0.14), _paint)
				for side in [-1, 1]:
					_box(rotor, Vector3(side * 0.478, 0.025, 0), Vector3(0.12, 0.105, 0.16), LIGHT)
			_cylinder(rotor, Vector3.ZERO, radius * 0.84, 0.06, STEEL)
			for i in 14:
				var angle := i * TAU / 14.0
				var pos := Vector3.FORWARD.rotated(Vector3.UP, angle) * radius * 0.86
				_box(rotor, pos, Vector3(0.045, 0.055, 0.068), LIGHT).rotation.y = angle - 0.4
			_cylinder(rotor, Vector3(0, 0.045, 0), radius * 0.46, 0.05, _paint)
			_cylinder(rotor, Vector3(0, 0.07, 0), radius * 0.20, 0.018, DARK)
			_box(rotor, Vector3(radius * 0.52, 0.043, 0), Vector3(0.066, 0.024, 0.048), LIGHT)
		"vertical":
			var rotor := _rotor(node, part)
			_box(node, Vector3(0, -0.045, 0.11), Vector3(size.x, 0.24, 0.29), DARK)
			_cylinder(rotor, Vector3.ZERO, top * 0.81, size.x, GUNMETAL).rotation.z = PI / 2.0
			for i in 8:
				var angle := i * TAU / 8
				var pos := Vector3.UP.rotated(Vector3.RIGHT, angle) * top * 0.86
				_box(rotor, pos, Vector3(size.x, 0.064, 0.085), _paint).rotation.x = angle
		"flame":
			_cylinder(node, Vector3.ZERO, 0.074, size.z, DARK).rotation.x = PI / 2.0
			for z in [-0.17, -0.11, -0.05, 0.11]:
				_cylinder(node, Vector3(0, 0, z), 0.086, 0.033, _paint).rotation.x = PI / 2.0
		"port", "mount":
			_box(node, Vector3(0, -0.055, 0), size - Vector3(0, 0.11, 0), GUNMETAL)
			_cylinder(node, Vector3(0, top - 0.06, 0), 0.119, 0.12, _paint)
			_cylinder(node, Vector3(0, top, 0), 0.072, 0.01, DARK)
			_cylinder(node, Vector3(0, top, 0), 0.032, 0.018, LAMP)
		"pulse":
			_box(node, Vector3.ZERO, size, DARK)
			for i in [-1, 0, 1]:
				var post := Vector3(i * 0.16, top, 0)
				_cylinder(node, post, 0.072, 0.034, STEEL)
				_cylinder(node, post, 0.049, 0.04, LAMP)
		"flex":
			_box(node, Vector3.ZERO, size, GUNMETAL)
			for i in range(-2, 3):
				_box(node, Vector3(0, top, i * 0.101), Vector3(0.21, 0.024, 0.067), STEEL if i != 0 else _paint)
		"pack", "cell":
			_box(node, Vector3.ZERO, size, GUNMETAL)
			_box(node, Vector3(0, top, 0), Vector3(size.x - 0.06, 0.02, size.z - 0.04), DARK)
			for i in 5:
				_box(node, Vector3((i - 2) * 0.077, top + 0.01, 0), Vector3(0.046, 0.015, size.z * 0.46), LAMP)
			for z in [-1, 1]:
				_box(node, Vector3(0, top + 0.01, z * size.z * 0.38), Vector3(size.x * 0.81, 0.024, 0.02), STEEL)
		"core":
			_box(node, Vector3.ZERO, size, GUNMETAL)
			# Identify the overturned bot without covering the surrounding components.
			for x in [-1, 1]:
				_box(node, Vector3(x * 0.15, -top, 0), Vector3(0.055, 0.025, 0.42), _paint)
			_box(node, Vector3(0, top, 0), size * Vector3(0.90, 0.07, 0.93), _paint)
			for x in [-1, 1]:
				for z in [-0.09, 0.045]:
					_box(node, Vector3(0.07 * x, top + 0.015, z), Vector3(0.19, 0.018, 0.064), LIGHT).rotation.y = -x * 0.55
			for x in range(-3, 4):
				_box(node, Vector3(x * 0.05, top + 0.014, 0.174), Vector3(0.03, 0.01, 0.055), DARK)
		"fin":
			_box(node, Vector3.ZERO, size * Vector3(0.24, 1, 0.94), _paint)
			_box(node, Vector3(0, top - 0.04, 0), Vector3(0.08, 0.04, size.z), LIGHT)
		_:
			var armor: bool = part.function == "armor"
			var color := STEEL if armor else GUNMETAL
			if part.definition == "composite":
				color = DARK
			_box(node, Vector3.ZERO, size, color)
			_box(node, Vector3(0, top, 0), Vector3(size.x - 0.04, 0.014, size.z - 0.04), DARK)
			if size.z > 0.6:
				for i in 5:
					_box(node, Vector3(0, top + 0.012, (i - 2) * 0.114), Vector3(0.18, 0.02, 0.072), _paint if i < 2 else color.lightened(0.20)).rotation.y = 0.3
			else:
				_box(node, Vector3(0, top + 0.009, 0), Vector3(size.x - 0.08, 0.02, 0.07), _paint if armor else STEEL)
			for side in [-1, 1]:
				_cylinder(node, Vector3(side * (size.x / 2.0 - 0.046), top + 0.01, side * (size.z / 2.0 - 0.045)), 0.019, 0.016, LIGHT)


func _rotor(parent: Node3D, part: Dictionary) -> Node3D:
	var rotor := Node3D.new()
	rotor.name = "Rotor"
	rotor.position.z = PartCatalog.PARTS[part.definition].get("rotor_z", 0.0)
	parent.add_child(rotor)
	return rotor


func _wheel(node: Node3D, size: Vector3) -> void:
	_box(node, Vector3.ZERO, size * Vector3(0.7, 0.48, 1), GUNMETAL)
	var hub := Node3D.new()
	hub.name = "Hub"
	node.add_child(hub)
	_cylinder(hub, Vector3.ZERO, 0.226, size.x * 0.95, RUBBER).rotation.z = PI / 2.0
	for i in 16:
		var angle := i * TAU / 16
		var pos := Vector3.UP.rotated(Vector3.RIGHT, angle) * 0.231
		_box(hub, pos, Vector3(size.x, 0.038, 0.058), DARK).rotation.x = angle
	for side in [-1, 1]:
		var x: float = side * size.x / 2.0
		_cylinder(hub, Vector3(x, 0, 0), 0.15, 0.016, STEEL).rotation.z = PI / 2.0
		_cylinder(hub, Vector3(x, 0, 0), 0.11, 0.024, _paint).rotation.z = PI / 2.0
		_cylinder(hub, Vector3(x, 0, 0), 0.05, 0.032, DARK).rotation.z = PI / 2.0
		_box(node, Vector3(0, 0.06, side * (size.z * 0.5 - 0.055)), Vector3(size.x, 0.14, 0.10), STEEL)


func _ramp(node: Node3D, size: Vector3, active: bool) -> void:
	var angle := atan2(size.y - 0.055, size.z)
	var length := Vector2(size.y - 0.055, size.z).length()
	var blade := Node3D.new()
	blade.name = "Blade"
	node.add_child(blade)
	blade.rotation.x = -angle
	_box(blade, Vector3.ZERO, Vector3(size.x, 0.05, length), _paint if active else STEEL)
	_box(blade, Vector3(0, 0.025, -length * 0.43), Vector3(size.x, 0.02, length * 0.14), LIGHT)
	for side in [-1, 1]:
		_box(blade, Vector3(side * 0.408, 0.026, 0.03), Vector3(0.13, 0.02, length * 0.71), DARK)
		for z in [-0.10, 0.0, 0.10]:
			_box(blade, Vector3(side * 0.408, 0.039, z + 0.02), Vector3(0.119, 0.012, 0.047), LIGHT).rotation.y = side * 0.45
		_cylinder(node, Vector3(side * 0.30, 0.07, 0.19), 0.072, 0.22, GUNMETAL).rotation.z = PI / 2.0
	if active:
		_box(blade, Vector3(0, 0.032, 0.03), Vector3(0.55, 0.02, 0.32), GUNMETAL)
		for i in range(-2, 3):
			_box(blade, Vector3(i * 0.10, 0.045, 0.03), Vector3(0.043, 0.016, 0.25), STEEL)


func _box(parent: Node3D, pos: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _mesh(parent, pos, mesh, color)


func _cylinder(parent: Node3D, pos: Vector3, radius: float, height: float, color: Color) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 20
	return _mesh(parent, pos, mesh, color)


func _mesh(parent: Node3D, pos: Vector3, mesh: Mesh, color: Color) -> MeshInstance3D:
	if not _materials.has(color):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		if color in [STEEL, GUNMETAL]:
			mat.metallic = 0.6 if color == STEEL else 0.4
			mat.roughness = 0.63 if color == STEEL else 0.82
			mat.roughness_texture = _brushed_finish()
			mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		else:
			mat.roughness = 0.9 if color == RUBBER else 0.57
			mat.metallic_specular = 0.22
		if color == LAMP:
			mat.emission_enabled = true
			mat.emission = LAMP
		_materials[color] = mat
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = _materials[color]
	instance.position = pos
	parent.add_child(instance)
	return instance


# One tiled, mipmapped roughness map for bare metal. Mipmaps average the fine
# grain in wide shots instead of flashing as a weapon turns under the lights.
static func _brushed_finish() -> ImageTexture:
	if _finish == null:
		var image := Image.create(128, 128, false, Image.FORMAT_R8)
		var rng := RandomNumberGenerator.new()
		rng.seed = 923
		for y in image.get_height():
			var grain := rng.randf_range(0.49, 0.92)
			for x in image.get_width():
				image.set_pixel(x, y, Color(grain + rng.randf_range(-0.07, 0.07), 0, 0))
		image.generate_mipmaps()
		_finish = ImageTexture.create_from_image(image)
	return _finish
