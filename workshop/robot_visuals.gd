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
var _finish: ShaderMaterial
var _groups: Dictionary[String, Array] = {}
var _worn: Dictionary[String, ShaderMaterial] = {}
var by_id: Dictionary[String, Node3D] = {}
var _team: Color
var _paint: Color
var _scheme: Dictionary
var _materials := {}


static func build(spec: RobotSpec, paint: Color = DEFAULT_PAINT, reflect_rig := false) -> RobotVisuals:
	var model := RobotVisuals.new()
	model.name = "Build"
	model._team = paint
	model._scheme = spec.finish
	model._paint = paint if spec.finish.paint == "team" else Color.from_string(spec.finish.paint, paint)
	model._finish = ComponentFinish.material(reflect_rig)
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
		if part.function == "armor" and spec.finish.livery != "plain":
			model._livery(node, part.size)
	# Batch after every attachment has had a chance to add its pivot brackets.
	for part in spec.parts:
		var node := model.by_id[part.id]
		var groups: Array[MeshInstance3D] = []
		var pivots := [node, node.get_node_or_null("Hub"), node.get_node_or_null("Rotor"), node.get_node_or_null("Blade")]
		if part.has("link"):
			pivots.append_array(node.get_children())
		for pivot in pivots:
			if pivot:
				var group := ComponentFinish.batch(pivot, model._finish)
				if group:
					groups.append(group)
		model._groups[part.id] = groups
	return model


func reflect_rival(at: Vector3, paint: Color) -> void:
	for material: ShaderMaterial in [_finish] + _worn.values():
		material.set_shader_parameter("rival_position", at)
		material.set_shader_parameter("rival_color", Vector3(paint.r, paint.g, paint.b))


# Damage never modifies another module or the shared texture. A broken
# copy keeps its scars, but its lamp faces no longer emit.
func wear(id: String, amount: float) -> void:
	if not _worn.has(id):
		_worn[id] = _finish.duplicate()
		for group: MeshInstance3D in _groups[id]:
			group.material_override = _worn[id]
	_worn[id].set_shader_parameter("damage", amount)


func _detail(node: Node3D, part: Dictionary) -> void:
	var size: Vector3 = part.size - Vector3(0.015, 0, 0.015)
	var top := size.y / 2.0
	if part.has("link"):
		_jaws(node, part)
		return
	if part.function == "drive":
		_wheel(node, size, part.motor)
		return
	match part.definition:
		"wedge", "flipper":
			_ramp(node, size, part.definition == "flipper")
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
			_case(node, size, GUNMETAL)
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
			for i in 5:
				var angle := i * TAU / 5.0
				var spoke := Vector3(radius * 0.62, 0.031, 0).rotated(Vector3.UP, angle)
				_box(rotor, spoke, Vector3(radius * 0.26, 0.006, 0.029), DARK).rotation.y = angle - 0.5
			_cylinder(rotor, Vector3(0, -0.032, 0), radius * 0.35, 0.018, _paint)
			_cylinder(rotor, Vector3(0, 0.083, 0), radius * 0.13, 0.018, LIGHT, 6)
		"vertical":
			var rotor := _rotor(node, part)
			_box(node, Vector3(0, -0.045, 0.11), Vector3(size.x, 0.24, 0.29), DARK)
			_cylinder(rotor, Vector3.ZERO, top * 0.81, size.x, GUNMETAL).rotation.z = PI / 2.0
			for i in 8:
				var angle := i * TAU / 8
				var pos := Vector3.UP.rotated(Vector3.RIGHT, angle) * top * 0.86
				_box(rotor, pos, Vector3(size.x, 0.064, 0.085), _paint).rotation.x = angle
			for side in [-1, 1]:
				var cap := Vector3(side * size.x * 0.5, 0, 0)
				_cylinder(rotor, cap, 0.133, 0.014, STEEL).rotation.z = PI / 2
				_cylinder(rotor, cap, 0.068, 0.022, DARK, 6).rotation.z = PI / 2
		"flame":
			_cylinder(node, Vector3.ZERO, 0.074, size.z, DARK).rotation.x = PI / 2.0
			_cylinder(node, Vector3.FORWARD * size.z * 0.5, 0.068, 0.013, STEEL, 8).rotation.x = PI / 2
			_cylinder(node, Vector3.FORWARD * size.z * 0.5, 0.045, 0.016, RUBBER).rotation.x = PI / 2
			for z in [-0.17, -0.11, -0.05, 0.11]:
				_cylinder(node, Vector3(0, 0, z), 0.086, 0.033, _paint).rotation.x = PI / 2.0
		"port", "mount":
			_box(node, Vector3(0, -0.055, 0), size - Vector3(0, 0.11, 0), GUNMETAL)
			_cylinder(node, Vector3(0, top - 0.06, 0), 0.119, 0.12, _paint)
			_cylinder(node, Vector3(0, top, 0), 0.072, 0.01, DARK)
			_cylinder(node, Vector3(0, top, 0), 0.032, 0.018, LAMP)
		"pulse":
			_case(node, size, DARK)
			for i in [-1, 0, 1]:
				var post := Vector3(i * 0.16, top, 0)
				_cylinder(node, post, 0.072, 0.034, STEEL)
				_cylinder(node, post, 0.049, 0.04, LAMP)
		"flex":
			_case(node, size, GUNMETAL)
			for i in range(-2, 3):
				_box(node, Vector3(0, top, i * 0.101), Vector3(0.21, 0.024, 0.067), STEEL if i != 0 else _paint)
		"pack", "cell":
			_case(node, size, GUNMETAL)
			for side in [-1, 1]:
				for row in [-1, 0, 1]:
					var terminal := Vector3(side * (size.x * 0.5 - 0.03), 0, row * size.z * 0.26)
					_cylinder(node, terminal, size.z * 0.077, size.y * 0.79, Color("c68646"), 10)
			_box(node, Vector3(0, top, 0), Vector3(size.x - 0.06, 0.02, size.z - 0.04), DARK)
			for i in 5:
				_box(node, Vector3((i - 2) * 0.077, top + 0.01, 0), Vector3(0.046, 0.015, size.z * 0.46), LAMP)
			for z in [-1, 1]:
				_box(node, Vector3(0, top + 0.01, z * size.z * 0.38), Vector3(size.x * 0.81, 0.024, 0.02), STEEL)
		"core":
			_case(node, size, GUNMETAL)
			_cylinder(node, Vector3.DOWN * top, 0.116, 0.018, DARK)
			for i in 6:
				_box(node, Vector3.DOWN * (top + 0.011), Vector3(0.014, 0.006, 0.21), STEEL).rotation.y = i * PI / 6
			_cylinder(node, Vector3.DOWN * (top + 0.018), 0.045, 0.012, _paint, 6)
			# Identify the overturned bot without covering the surrounding components.
			for x in [-1, 1]:
				_box(node, Vector3(x * 0.15, -top, 0), Vector3(0.055, 0.025, 0.42), _team)
			_box(node, Vector3(0, top, 0), size * Vector3(0.90, 0.07, 0.93), _paint)
			_insignia(node, top)
		"fin":
			_box(node, Vector3.ZERO, size * Vector3(0.24, 1, 0.94), _paint)
			_box(node, Vector3(0, top - 0.04, 0), Vector3(0.08, 0.04, size.z), LIGHT)
		_:
			var armor: bool = part.function == "armor"
			var color := STEEL if armor else GUNMETAL
			match PartCatalog.PARTS[part.definition].get("material", ""):
				"carbon": color = DARK
				"ceramic": color = Color("ddd6b8")
			_case(node, size, color)
			if armor:
				# Recessed skirt, lower bright return and paired diagonal ribs.
				for side in [-1, 1]:
					var x: float = side * (size.x * 0.5 - 0.008)
					_box(node, Vector3(x, -top * 0.50, 0), Vector3(0.022, 0.043, size.z * 0.79), _paint)
					for sign_z in [-1, 1]:
						_box(node, Vector3(x, 0.026, sign_z * size.z * 0.21),
							Vector3(0.021, top, 0.033), LIGHT).rotation.x = -0.29
			_box(node, Vector3(0, top, 0), Vector3(size.x - 0.04, 0.014, size.z - 0.04), DARK)
			if size.z > 0.6:
				for i in 5:
					_box(node, Vector3(0, top + 0.012, (i - 2) * 0.114), Vector3(0.18, 0.02, 0.072), _paint if i < 2 else color.lightened(0.20)).rotation.y = 0.3
			else:
				_box(node, Vector3(0, top + 0.009, 0), Vector3(size.x - 0.08, 0.02, 0.07), _paint if armor else STEEL)
			for side in [-1, 1]:
				_cylinder(node, Vector3(side * (size.x / 2.0 - 0.046), top + 0.01, side * (size.z / 2.0 - 0.045)), 0.019, 0.016, LIGHT)


func _jaws(node: Node3D, part: Dictionary) -> void:
	var sizes := JawMotion.sizes(part)
	var frames := JawMotion.poses(part, 0.0)
	for i in sizes.size():
		var link := Node3D.new()
		link.name = "Link%d" % i
		node.add_child(link)
		link.transform = part.transform.affine_inverse() * frames[i]
		var size := sizes[i]
		if i % 2 == 1:
			_box(link, Vector3.ZERO, size, GUNMETAL)
			_box(link, Vector3.UP * 0.05, size * Vector3(0.72, 0.09, 0.88), _paint)
			var pivot := Vector3.BACK * size.z * 0.5
			var pin := _cylinder(link, pivot, 0.075, 0.165, STEEL, 10)
			if part.weapon != "clamp":
				pin.rotation.z = PI * 0.5
			for z in [-0.16, 0.0, 0.16]:
				_box(link, Vector3(0, 0.056, z), Vector3(0.076, 0.008, 0.056), LIGHT).rotation.y = 0.32
		else:
			_case(link, size, _paint)
			var half := size * 0.5
			if part.weapon == "clamp":
				var side := 1.0 if i == 0 else -1.0
				for y in [-0.065, 0, 0.065]:
					_box(link, Vector3(side * (half.x - 0.012), y, 0), Vector3(0.03, 0.041, 0.131), LIGHT)
			else:
				_box(link, Vector3(0, -half.y + 0.038, 0), Vector3(size.x, 0.077, size.z), STEEL)
				var count := 3 if part.weapon == "grappler" else 1
				for j in count:
					var x := (j - (count - 1) * 0.5) * 0.094
					_box(link, Vector3(x, -0.02, 0), Vector3(0.052, size.y - 0.04, size.z + 0.009), DARK)


func sync_links(item: RobotCondition.Module) -> void:
	var node := by_id[item.data.id]
	for i in item.frames.size():
		node.get_node("Link%d" % i).transform = item.pose.affine_inverse() * item.frames[i]


func _livery(node: Node3D, size: Vector3) -> void:
	var top := size.y * 0.5 + 0.027
	var patch := Vector3(size.x - 0.066, 0.009, size.z - 0.064)
	_box(node, Vector3.UP * top, patch, _paint)
	if _scheme.livery == "hazard":
		for i in range(-2, 3):
			_box(node, Vector3(0, top + 0.006, patch.z * i * 0.18),
				Vector3(patch.x * 0.82, 0.008, patch.z * 0.09), DARK).rotation.y = minf(0.43, patch.z / patch.x * 0.12)
	else:
		for side in [-1, 1]:
			_box(node, Vector3(side * patch.x * 0.18, top + 0.006, 0), patch * Vector3(0.14, 0.86, 1), LIGHT)


func _insignia(node: Node3D, top: float) -> void:
	# Slot colour survives even identical custom coats and inverted poses.
	if _scheme.paint != "team":
		for side in [-1, 1]:
			_box(node, Vector3(side * 0.205, top + 0.017, 0), Vector3(0.055, 0.018, 0.47), _team)
	var ink := DARK if _paint.get_luminance() > 0.75 else LIGHT
	var center := Vector3(0, top + 0.015, -0.056)
	match _scheme.decal:
		"arrows":
			for x in [-1, 1]:
				for z in [-0.09, 0.045]:
					_box(node, Vector3(0.07 * x, top + 0.015, z), Vector3(0.19, 0.018, 0.064), ink).rotation.y = -x * 0.55
		"star":
			for i in 4:
				_box(node, center, Vector3(0.30, 0.018, 0.055), ink).rotation.y = PI * i / 4
		"bolt":
			_box(node, center, Vector3(0.168, 0.018, 0.05), ink)
			for side in [-1, 1]:
				_box(node, center + Vector3(0, 0, 0.067 * side), Vector3(0.06, 0.018, 0.19), ink).rotation.y = -0.77
	if _scheme.sponsor == "":
		for x in range(-3, 4):
			_box(node, Vector3(x * 0.05, top + 0.014, 0.174), Vector3(0.03, 0.01, 0.055), DARK)
		return
	_box(node, Vector3(0, top + 0.018, 0.174), Vector3(0.337, 0.014, 0.137), DARK)
	for side in [-1, 1]:
		_box(node, Vector3(0.133 * side, top + 0.027, 0.174), Vector3(0.026, 0.006, 0.109), _team).rotation.y = -0.24
	var stencil := Label3D.new()
	stencil.text = SponsorBook.STAMPS[_scheme.sponsor]
	stencil.font_size = 42
	stencil.outline_size = 0
	stencil.pixel_size = 0.0032
	stencil.position = Vector3(0, top + 0.029, 0.174)
	stencil.rotation.x = -PI / 2
	node.add_child(stencil)


func _rotor(parent: Node3D, part: Dictionary) -> Node3D:
	var rotor := Node3D.new()
	rotor.name = "Rotor"
	rotor.position.z = PartCatalog.PARTS[part.definition].get("rotor_z", 0.0)
	parent.add_child(rotor)
	return rotor


func _wheel(node: Node3D, size: Vector3, motor: Dictionary) -> void:
	_box(node, Vector3.ZERO, size * Vector3(0.7, 0.48, 1), GUNMETAL)
	var hub := Node3D.new()
	hub.name = "Hub"
	node.add_child(hub)
	_cylinder(hub, Vector3.ZERO, 0.226, size.x * 0.95, RUBBER).rotation.z = PI / 2.0
	var lugs: int = motor.lugs
	for i in lugs:
		var angle := i * TAU / lugs
		var pos := Vector3.UP.rotated(Vector3.RIGHT, angle) * 0.231
		var tread := STEEL if motor.metal else DARK
		for side in [-1, 1]:
			var pad := _box(hub, pos + Vector3.RIGHT * side * size.x * 0.24,
				Vector3(size.x * 0.47, 0.038, 0.77 / lugs), tread)
			pad.basis = Basis(Vector3.RIGHT, angle) * Basis(Vector3.UP, side * 0.26)
	for side in [-1, 1]:
		var x: float = side * size.x / 2.0
		_cylinder(hub, Vector3(x, 0, 0), 0.15, 0.016, STEEL).rotation.z = PI / 2.0
		_cylinder(hub, Vector3(x, 0, 0), 0.11, 0.024, _team).rotation.z = PI / 2.0
		_cylinder(hub, Vector3(x, 0, 0), 0.05, 0.032, DARK, 6).rotation.z = PI / 2.0
		for i in 5:
			var bolt := Vector3(x, 0.078, 0).rotated(Vector3.RIGHT, i * TAU / 5)
			_cylinder(hub, bolt, 0.016, 0.036, LIGHT, 6).rotation.z = PI / 2.0
		_box(node, Vector3(0, 0.06, side * (size.z * 0.5 - 0.055)), Vector3(size.x, 0.14, 0.10), STEEL if _scheme.paint == "team" else _team)


func _ramp(node: Node3D, size: Vector3, active: bool) -> void:
	var angle := atan2(size.y - 0.055, size.z)
	var length := Vector2(size.y - 0.055, size.z).length()
	# Open underside with two sloping side webs inside the triangular proxy.
	for side in [-1, 1]:
		for step in 4:
			var fraction := (step + 0.5) * 0.25
			var height := (size.y - 0.055) * fraction
			_box(node, Vector3(side * size.x * 0.36, (height - size.y) * 0.5, size.z * (fraction - 0.5)),
				Vector3(0.088, height, size.z * 0.25), GUNMETAL)
		_box(node, Vector3(side * size.x * 0.36, -size.y * 0.5, 0), Vector3(0.11, 0.013, size.z * 0.94), STEEL)
		_cylinder(node, Vector3(side * 0.22, -size.y * 0.28, 0.07), 0.043, size.z * 0.49, DARK).rotation.x = PI * 0.5
		_cylinder(node, Vector3(side * 0.22, -size.y * 0.28, -0.1), 0.025, size.z * 0.34, LIGHT).rotation.x = PI * 0.5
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


func _cylinder(parent: Node3D, pos: Vector3, radius: float, height: float, color: Color, sides := 16) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = sides
	mesh.rings = 0
	return _mesh(parent, pos, mesh, color)


func _mesh(parent: Node3D, pos: Vector3, mesh: Mesh, color: Color) -> MeshInstance3D:
	if not _materials.has(color):
		var metal := 0.19
		if color in [STEEL, LIGHT]:
			metal = 0.68
		elif color == GUNMETAL:
			metal = 0.41
		elif color in [DARK, RUBBER]:
			metal = 0.0
		_materials[color] = ArenaMetal.paint(color, metal, 1.0 if color == LAMP else 0.0)
	return ArenaMetal.place(parent, mesh, pos, _materials[color])


# Folded casing with clipped corners and separate chamfers at both rims.
func _case(node: Node3D, size: Vector3, color: Color) -> void:
	var half := size * 0.5
	var x := half.x
	var z := half.z
	var lip := 0.033
	var outline := [Vector3(-x + lip, 0, -z), Vector3(x - lip, 0, -z),
		Vector3(x, 0, -z + lip), Vector3(x, 0, z - lip), Vector3(x - lip, 0, z),
		Vector3(-x + lip, 0, z), Vector3(-x, 0, z - lip), Vector3(-x, 0, -z + lip)]
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)
	for i in 8:
		var a: Vector3 = outline[i]
		var b: Vector3 = outline[(i + 1) % 8]
		var ring: Array[Vector3] = []
		for point: Vector3 in [a, b]:
			var inset := point - point.sign() * 0.016
			ring.append_array([Vector3.DOWN * half.y, inset - Vector3.UP * half.y,
				point - Vector3.UP * (half.y - 0.021), point + Vector3.UP * (half.y - 0.021),
				inset + Vector3.UP * half.y, Vector3.UP * half.y])
		for j in 5:
			for offset in ([0, 7, 1] if j == 0 else ([0, 6, 1] if j == 4 else [0, 7, 1, 0, 6, 7])):
				var vertex := ring[j + offset]
				var uv := Vector2(vertex.x / size.x, vertex.z / size.z)
				if j > 0 and j < 4:
					uv = Vector2(float(offset >= 6), vertex.y / size.y)
				surface.set_uv(uv + Vector2(0.5, 0.5))
				surface.add_vertex(vertex)
	surface.generate_normals()
	surface.generate_tangents()
	# Primitives in this same batch also use an index buffer.
	surface.index()
	_mesh(node, Vector3.ZERO, surface.commit(), color)
	for side in [-1, 1]:
		var stud := Vector3(side * (x - 0.052), -half.y, -side * (z - 0.052))
		_cylinder(node, stud, 0.022, 0.016, LIGHT, 6)
