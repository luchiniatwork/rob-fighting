class_name ArenaGallery
extends Node3D
## Set dressing beyond the back and side walls. No colliders, near-side
## uprights or overhead meshes in the shared camera's line of sight.
const FRAME := Color("253142")
const RECESS := Color("101927")
const RAIL := Color("546077")
const COATS := [Color("3a6380"), Color("82594b"), Color("506577"), Color("397577"), Color("775975")]
const SKIN := [Color("955f48"), Color("e6a787"), Color("754334"), Color("cc8964")]

class Batch:
	var poses: Array[Transform3D] = []
	var colors: Array[Color] = []

	func add(at: Vector3, size: Vector3, color: Color, angle := 0.0) -> void:
		poses.append(Transform3D(Basis(Vector3.BACK, angle).scaled_local(size), at))
		colors.append(color)

	func draw(parent: Node3D, mesh: Mesh, label: String) -> void:
		var material := StandardMaterial3D.new()
		material.vertex_color_use_as_albedo = true
		material.vertex_color_is_srgb = true
		material.roughness = 0.78
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.use_colors = true
		batch.mesh = mesh
		batch.instance_count = poses.size()
		for i in poses.size():
			batch.set_instance_transform(i, poses[i])
			batch.set_instance_color(i, colors[i])
		var display := MultiMeshInstance3D.new()
		display.name = label
		display.multimesh = batch
		display.material_override = material
		display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(display)


func build(venue: int, high: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 218 + venue
	var accent: Color = [Color("ba6c33"), Color("439790"), Color("9d5551")][venue]
	# Low keeps the full rear gallery but skips the two side stands.
	for direction in ([-1, 0, 1] if high else [0]):
		var stand := Node3D.new()
		stand.rotation.y = direction * PI * 0.5
		add_child(stand)
		var width := 20 if direction == 0 else 14
		var edge := 7 if direction == 0 else 10
		stand.position = stand.basis * Vector3.FORWARD * (edge + 1.85)
		var girders := Batch.new()
		var round_parts := Batch.new()
		var heads := Batch.new()
		girders.add(Vector3(0, -0.52, 0), Vector3(width, 0.54, 1.55), FRAME)
		for pipe in 2:
			var duct := ArenaMetal.cylinder(stand, 0.096, width, Vector3(0, -0.10, 0.19 + pipe * 0.29),
				ArenaMetal.paint(accent if pipe == 0 else RAIL, 0.45))
			duct.rotation.z = PI * 0.5
		for bay in width / 2:
			var at := Vector3(-width * 0.5 + 1 + bay * 2, 0, 0)
			girders.add(at, Vector3(0.12, 0.33, 1.2), RAIL)
			if bay % 3 == 1:
				_machinery(venue, at, girders, round_parts, accent)
		for row in (3 if high else 1):
			var step := Vector3(0, -0.11 + row * 0.35, -0.9 - row * 0.77)
			girders.add(step, Vector3(width, 0.46, 0.81), RECESS)
			girders.add(step + Vector3(0, 0.27, 0.36), Vector3(width, 0.12, 0.08), RAIL)
			for seat in width * 2:
				if seat % 10 == 0 or rng.randf() < 0.13:
					continue
				var at := step + Vector3(seat * 0.5 - width * 0.5 + 0.23, rng.randf_range(0.53, 0.63), 0)
				var coat: Color = COATS[rng.randi() % COATS.size()]
				girders.add(at, Vector3(0.34, 0.46, 0.25), coat)
				heads.add(at + Vector3(0, 0.32, 0.077), Vector3(0.235, 0.28, 0.235), SKIN[rng.randi() % SKIN.size()])
				heads.add(at + Vector3(0, 0.40, 0.067), Vector3(0.262, 0.17, 0.26), accent if seat % 5 == 0 else FRAME)
				for side in [-1, 1]:
					var up := rng.randf() < 0.18
					var hand := at + Vector3(side * 0.206, 0.21 if up else -0.01, 0.13)
					girders.add(hand, Vector3(0.105, 0.35, 0.14), coat, side * (-0.46 if up else 0.13))
					if up:
						heads.add(hand + Vector3(side * 0.08, 0.18, 0), Vector3.ONE * 0.113, RAIL)
		girders.draw(stand, BoxMesh.new(), "Terraces")
		var drum := CylinderMesh.new()
		drum.height = 1
		drum.radial_segments = 10
		drum.rings = 0
		round_parts.draw(stand, drum, "Machinery")
		var face := SphereMesh.new()
		face.radial_segments = 8
		face.rings = 3
		heads.draw(stand, face, "Spectators")


func _machinery(venue: int, at: Vector3, boxes: Batch, drums: Batch, accent: Color) -> void:
	match venue:
		FoundryArena.Venue.FOUNDRY:
			# Vented flue with a warm grate.
			drums.add(at, Vector3(0.93, 0.87, 0.93), FRAME)
			drums.add(at + Vector3.UP * 0.42, Vector3(0.77, 0.09, 0.77), accent)
			for j in range(-2, 3):
				boxes.add(at + Vector3(j * 0.135, 0.49, 0), Vector3(0.062, 0.053, 0.64), RECESS)
		FoundryArena.Venue.BREAKWATER:
			for side in [-1, 1]:
				var base := at + Vector3(side * 0.3, 0, 0)
				drums.add(base, Vector3(0.37, 0.85, 0.37), RECESS)
				drums.add(base + Vector3.UP * 0.44, Vector3(0.55, 0.11, 0.55), RAIL)
				drums.add(base + Vector3.UP * 0.53, Vector3(0.27, 0.1, 0.27), accent)
		FoundryArena.Venue.SWITCHYARD:
			boxes.add(at, Vector3(1.43, 0.68, 0.85), FRAME)
			for j in range(-2, 3):
				for layer in 3:
					var coil := at + Vector3(j * 0.26, 0.39 + layer * 0.13, 0)
					drums.add(coil, Vector3(0.21, 0.097, 0.21), accent if layer == 1 else RAIL)
