class_name FoundryArena
extends Node3D

const Metal := preload("res://combat/metal.gd")
const LIMIT := Vector2(10.0, 7.0)
const DECK := preload("res://combat/deck.svg")
const BREAKWATER_DECK := preload("res://combat/breakwater.svg")
const SWITCHYARD_DECK := preload("res://combat/switchyard.svg")
enum Venue { FOUNDRY, BREAKWATER, SWITCHYARD }
const NAMES := ["Foundry", "Breakwater", "Switchyard"]

var venue := Venue.FOUNDRY
var high_quality := false
var hazards := false
var drums := false
var devices: Array[ArenaHazard] = []
var plates: Array[LaunchPlate] = []

var _shadow := Metal.paint(Color("17202c"), 0.4)
var _steel := Metal.paint(Color("394b62"), 0.5)
var _concrete := Metal.paint(Color("778597"))
var _warning := Metal.paint(Color("ffb743"), 0.15, 0.3)
var _strip := Metal.paint(Color("bdefff"), 0.1, 1.7)


func _ready() -> void:
	_lighting()
	_solid(self, Vector3(20, 1, 14), Vector3.DOWN * 0.5, Fighter.TRACK_LAYER)
	var paint := Metal.paint(Color("d8dbdc"), 0.08)
	paint.albedo_texture = [DECK, BREAKWATER_DECK, SWITCHYARD_DECK][venue]
	paint.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = LIMIT * 2.0
	Metal.place(self, floor_mesh, Vector3.ZERO, paint)
	if venue == Venue.BREAKWATER:
		_steel = Metal.paint(Color("28545d"), 0.35)
		_strip = Metal.paint(Color("64ffdc"), 0.1, 1.2)
		for sign_z in [-1, 1]:
			_pier(sign_z)
	elif venue == Venue.SWITCHYARD:
		_steel = Metal.paint(Color("674957"), 0.4)
		_strip = Metal.paint(Color("ff9589"), 0.1, 0.9)
		for x in [-1, 1]:
			for z in [-1, 1]:
				_corner(x, z)
	if drums:
		for x in [-1, 1]:
			for z in [-1, 1]:
				var drum := SideDrum.new()
				drum.position = Vector3(x * 6.75, 0, z * 2.8)
				add_child(drum)
				devices.append(drum)
	if hazards:
		for sign_z in [-1, 1]:
			var plate := LaunchPlate.new()
			plate.position.z = sign_z * (2.45 if venue == Venue.BREAKWATER else 3.15)
			add_child(plate)
			plates.append(plate)
			devices.append(plate)
	for i in 4:
		var side := Node3D.new()
		add_child(side)
		side.rotation.y = i * PI * 0.5
		_perimeter(side, i % 2 == 0)
	var gallery := ArenaGallery.new()
	add_child(gallery)
	gallery.build(venue, high_quality)


# Raked corner rails deflect a head-on push back into play.
func _corner(x: int, z: int) -> void:
	var rail := Node3D.new()
	add_child(rail)
	rail.position = Vector3(x * 8.4, 0, z * 5.4)
	rail.rotation.y = x * z * PI * 0.25
	_solid(rail, Vector3(5.2, 2.0, 0.36), Vector3.UP * 0.9, 2)
	Metal.box(rail, Vector3(5.2, 0.66, 0.36), Vector3.UP * 0.33, _steel)
	Metal.box(rail, Vector3(5.2, 0.08, 0.28), Vector3.UP * 0.67, _shadow)
	for i in 15:
		var at := Vector3((i - 7) * 0.32, 0.73, 0)
		Metal.box(rail, Vector3(0.13, 0.045, 0.31), at, _strip).rotation.y = signi(i - 7) * 0.5


# Two mooring piers narrow the central crossing even with floor rams off.
func _pier(sign_z: int) -> void:
	var pier := Node3D.new()
	add_child(pier)
	pier.position.z = sign_z * 5.4
	pier.rotation.y = PI if sign_z < 0 else 0.0
	_solid(pier, Vector3(4.5, 1.1, 3.2), Vector3.UP * 0.45, 2)
	Metal.box(pier, Vector3(4.5, 0.96, 3.2), Vector3.UP * 0.48, _steel)
	Metal.box(pier, Vector3(4.4, 0.07, 3.1), Vector3.UP * 0.965, _shadow)
	for side in [-1, 1]:
		var at := Vector3(1.72 * side, 1.04, -0.95)
		Metal.cylinder(pier, 0.34, 0.14, at, _concrete)
		Metal.cylinder(pier, 0.22, 0.16, at, _steel)
		Metal.box(pier, Vector3(0.07, 0.05, 2.7), Vector3(2.07 * side, 1, 0), _strip)
	for i in 10:
		Metal.box(pier, Vector3(0.13, 0.04, 1.9), Vector3(i * 0.24 - 1.08, 1, 0), _steel)
		Metal.box(pier, Vector3(0.21, 0.6, 0.04), Vector3(i * 0.44 - 1.98, 0.48, -1.6), _warning).rotation.z = -0.45


func _lighting() -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	world.environment = env
	env.background_mode = Environment.BG_COLOR
	# The visible space outside the stands needs no full-screen apron mesh.
	env.background_color = Color("101d30")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = [Color("cbdfff"), Color("b4e2f7"), Color("d6cdff")][venue]
	env.ambient_light_energy = 0.43
	# Only the arena's 3D pass is graded. Never tint the HUD or menus.
	env.adjustment_enabled = high_quality
	env.adjustment_contrast = 1.054
	env.adjustment_saturation = [0.98, 0.95, 1.02][venue]
	env.glow_enabled = high_quality
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.glow_intensity = 0.22
	env.glow_hdr_threshold = 1.12
	env.glow_bloom = 0.0
	add_child(world)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-55.0, -31.0, 0)
	key.light_color = Color("fff4df")
	key.light_energy = 0.92
	key.shadow_enabled = true
	# One shadow projection covers this compact arena. Multiple cascades
	# redraw hundreds of small robot details with little change on screen.
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	key.directional_shadow_max_distance = 32.0
	add_child(key)
	if high_quality:
		var rim := DirectionalLight3D.new()
		rim.rotation_degrees = Vector3(-21, 147, 0)
		rim.light_color = [Color("aadfff"), Color("87ffed"), Color("ffaba0")][venue]
		rim.light_energy = 0.39
		add_child(rim)
		for x in [-1, 1]:
			var bank := OmniLight3D.new()
			bank.position = Vector3(6 * x, 4.7, -2)
			bank.omni_range = 8.5
			bank.light_color = rim.light_color
			bank.light_energy = 1.35
			add_child(bank)


func _solid(parent: Node3D, size: Vector3, at: Vector3, layer: int) -> void:
	var wall := StaticBody3D.new()
	wall.collision_layer = layer
	wall.collision_mask = Fighter.BOT_LAYER
	wall.position = at
	wall.physics_material_override = PhysicsMaterial.new()
	wall.physics_material_override.friction = 0.06
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	wall.add_child(collider)
	parent.add_child(wall)


func _perimeter(side: Node3D, wide: bool) -> void:
	var width := LIMIT.x if wide else LIMIT.y
	var edge := LIMIT.y if wide else LIMIT.x
	var count := 10 if wide else 7
	# The safety screen extends above the kick plate. Keep the near side
	# visually open so the camera can see a pin against that wall.
	_solid(side, Vector3(width * 2 + 1, 8, 0.7), Vector3(0, 3.6, -edge - 0.35), 2)
	Metal.box(side, Vector3(width * 2 + 1, 1.1, 0.56), Vector3(0, -0.04, -edge - 0.28), _shadow)
	Metal.box(side, Vector3(width * 2 + 1, 0.09, 0.16), Vector3(0, 0.54, -edge - 0.12), _steel)
	Metal.box(side, Vector3(width * 2 + 1, 0.08, 0.36), Vector3(0, -0.24, -edge - 1.5), _steel)
	for j in count:
		var x := -width + 1.0 + j * 2.0
		Metal.box(side, Vector3(1.83, 0.4, 0.08), Vector3(x, 0.23, -edge), _concrete)
		Metal.box(side, Vector3(1.8, 0.12, 0.38), Vector3(x, 0.51, -edge - 0.38), _steel)
		Metal.box(side, Vector3(0.38, 1.18, 1.6), Vector3(x - 0.98, -0.1, -edge - 0.92), _steel)
		if j == 0 or j == count - 1:
			for k in 5:
				var stripe := Vector3(x - 0.7 + k * 0.35, 0.58, -edge - 0.35)
				Metal.box(side, Vector3(0.17, 0.04, 0.45), stripe, _warning).rotation.y = -0.48
		else:
			Metal.box(side, Vector3(1.15, 0.035, 0.08), Vector3(x, 0.58, -edge - 0.38), _strip)
