class_name ComponentFinish
extends RefCounted
## A moving group (hub, rotor, blade or stationary casing) costs one surface.
## The vertex alpha holds a finish code, not transparency. Only the shader
## and its mipmapped tooling marks are shared between different robots.
const SHADER := preload("res://workshop/component.gdshader")
static var _tooling: ImageTexture


static func material(reflect_rig: bool) -> ShaderMaterial:
	if not _tooling:
		_tooling = _machine_map()
	var finish := ShaderMaterial.new()
	finish.shader = SHADER
	finish.set_shader_parameter("tooling", _tooling)
	finish.set_shader_parameter("reflect_rig", reflect_rig)
	return finish


static func batch(parent: Node3D, finish: ShaderMaterial) -> MeshInstance3D:
	var surface := SurfaceTool.new()
	var colors := PackedColorArray()
	for detail in parent.get_children():
		if not detail is MeshInstance3D:
			continue
		var paint := detail.material_override as StandardMaterial3D
		var tint := paint.albedo_color
		tint.a = 1.0 if paint.emission_enabled else paint.metallic
		var swatch := PackedColorArray()
		swatch.resize(detail.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size())
		swatch.fill(tint)
		colors.append_array(swatch)
		surface.append_from(detail.mesh, 0, detail.transform)
		detail.free()
	if colors.is_empty():
		return null
	var arrays := surface.commit_to_arrays()
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return ArenaMetal.place(parent, mesh, Vector3.ZERO, finish)


# RG: tangent-space normal XY, B: roughness, A: exposed-metal mask.
# Derive the normal from the same scored surface that drives roughness and
# wear. Wrap the height samples at seams; mipmaps keep thin cuts stable.
static func _machine_map() -> ImageTexture:
	const N := 128
	var map := Image.create(N, N, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 923
	var height := PackedFloat32Array()
	height.resize(N * N)
	for y in N:
		var grain := rng.randf_range(0.38, 0.58)
		for x in N:
			height[y * N + x] = grain + rng.randf_range(-0.04, 0.04)
	for i in 43:
		var tip := Vector2(rng.randi_range(0, N - 1), rng.randi_range(0, N - 1))
		var dir := Vector2.RIGHT.rotated(rng.randf_range(-0.7, 0.5))
		for step in rng.randi_range(5, 65):
			var pixel := Vector2i((tip + dir * step).posmod(N))
			height[pixel.y * N + pixel.x] *= 0.26
	for y in N:
		for x in N:
			var dx := height[y * N + posmod(x - 1, N)] - height[y * N + (x + 1) % N]
			var dy := height[((y + 1) % N) * N + x] - height[posmod(y - 1, N) * N + x]
			var normal := Vector3(dx, dy, 1.0).normalized()
			var edge := minf(mini(x, N - 1 - x), mini(y, N - 1 - y))
			var relief := height[y * N + x]
			var wear := clampf(1.0 - relief * 1.5 + 0.56 * (1.0 - smoothstep(0, 6, edge)), 0, 1)
			map.set_pixel(x, y, Color(0.5 + 0.5 * normal.x, 0.5 + 0.5 * normal.y, relief, wear))
	map.generate_mipmaps()
	return ImageTexture.create_from_image(map)
