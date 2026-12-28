class_name ModuleScars
extends Node3D
## Static damage attached in module space. No particles, lights or timers:
## it is safe to copy a torn casing onto its loose body.
var exposed := false


static func mount(module: Node3D, part: Dictionary, shape_index := 0) -> ModuleScars:
	var scar := ModuleScars.new()
	scar.name = "Tear"
	var size: Vector3 = part.size
	var anchor := module
	if part.has("link"):
		anchor = module.get_node("Link%d" % shape_index)
		size = JawMotion.sizes(part)[shape_index]
	var point := Vector3.UP * (size.y * 0.5 + 0.022)
	match part.definition:
		"flipper", "wedge", "lifter":
			anchor = module.get_node("Blade")
			point = Vector3(0, 0.048 if part.weapon == "flipper" else 0.026, 0)
		"saw":
			anchor = module.get_node("Rotor")
			point = Vector3(0.055, 0.071, 0)
		"vertical":
			point = Vector3(0.09, 0.076, 0.12)
		"horizontal":
			point = Vector3(0, 0.011, 0.13)
		"mount", "port":
			point.y -= 0.012
		"duplex":
			point.y -= 0.021
		"pulse":
			point.y += 0.016
		"flame", "fin":
			point.y -= 0.021
	if part.function == "drive":
		point = Vector3(0, 0.132, size.z * 0.5 - 0.063)
	anchor.add_child(scar)
	scar.position = point
	var span := minf(size.x, size.z)
	if part.function == "drive" or part.definition in ["saw", "fork", "fin"]:
		span = 0.16
	scar.scale = Vector3.ONE * clampf(span * 3.2, 0.45, 1.32)
	scar.rotation.y = -0.4 if part.id.hash() % 2 else 0.4
	var soot := ArenaMetal.paint(Color("130f16"))
	var lip := ArenaMetal.paint(Color("e49755"), 0.45)
	for i in 3:
		var center := Vector3((i - 1) * 0.049, 0, 0)
		var rip := ArenaMetal.box(scar, Vector3(0.077, 0.018, 0.18 - 0.044 * i), center, soot)
		rip.rotation.y = 0.39 * (i - 1)
		var edge := ArenaMetal.box(rip, Vector3(0.018, 0.018, 0.13 - 0.044 * i), Vector3(0.029, 0.01, -0.02), lip)
		edge.rotation.x = 0.24
	return scar


func split(electrical: bool) -> void:
	if exposed:
		return
	exposed = true
	for side in [-1, 1]:
		var edge := ArenaMetal.paint(Color("95a5af"), 0.52)
		var flap := ArenaMetal.box(self, Vector3(0.064, 0.02, 0.144), Vector3(side * 0.075, 0.03, 0), edge)
		flap.rotation = Vector3(0.28, side * 0.4, side * 0.81)
		if not electrical:
			continue
		var jacket := ArenaMetal.paint(Color("ff3c24") if side > 0 else Color("ffd13c"))
		var copper := ArenaMetal.paint(Color("ffb574"), 0.3)
		var wire := Node3D.new()
		wire.name = "Lead%d" % side
		add_child(wire)
		var point := Vector3(side * 0.04, 0.01, -0.06)
		for end: Vector3 in [Vector3(side * 0.055, 0.122, -0.025), Vector3(side * 0.022, 0.15, 0.057),
				Vector3(side * 0.04, 0.10, 0.133), Vector3(side * 0.02, 0.072, 0.15)]:
			var bare := end.z > 0.14
			var link := ArenaMetal.cylinder(wire, 0.009 if bare else 0.017,
				point.distance_to(end) + 0.012, (point + end) * 0.5, copper if bare else jacket)
			link.quaternion = Quaternion(Vector3.UP, point.direction_to(end))
			point = end
