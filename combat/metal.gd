class_name ArenaMetal
extends RefCounted
## Small construction helpers for the arena and fighter skins.


static func paint(color: Color, metallic := 0.15, glow := 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = 0.55
	if glow > 0:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = glow
	return material


static func place(parent: Node3D, mesh: Mesh, at: Vector3, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = at
	instance.material_override = material
	parent.add_child(instance)
	return instance


static func box(parent: Node3D, size: Vector3, at: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return place(parent, mesh, at, material)


# Bake only rigidly related boxes. Retain the original material references so
# lamps, including replay poses, still switch independently on each machine.
static func batch_boxes(parent: Node3D) -> void:
	var groups: Dictionary[Material, SurfaceTool] = {}
	for child in parent.get_children():
		if not child is MeshInstance3D or not child.mesh is BoxMesh:
			continue
		var paint: Material = child.material_override
		if not groups.has(paint):
			var builder := SurfaceTool.new()
			builder.begin(Mesh.PRIMITIVE_TRIANGLES)
			groups[paint] = builder
		groups[paint].append_from(child.mesh, 0, child.transform)
		child.free()
	for paint in groups:
		place(parent, groups[paint].commit(), Vector3.ZERO, paint)


static func cylinder(parent: Node3D, radius: float, length: float, at: Vector3, material: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = length
	mesh.radial_segments = 20
	return place(parent, mesh, at, material)
