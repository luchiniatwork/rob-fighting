class_name FoundryArena
extends Node3D

const Metal := preload("res://combat/metal.gd")
const LIMIT := Vector2(10.0, 7.0)
const DECK := preload("res://combat/deck.svg")

var _shadow := Metal.paint(Color("17202c"), 0.4)
var _steel := Metal.paint(Color("394b62"), 0.5)
var _concrete := Metal.paint(Color("778597"))
var _warning := Metal.paint(Color("ffb743"), 0.15, 0.3)
var _strip := Metal.paint(Color("bdefff"), 0.1, 1.7)


func _ready() -> void:
	_lighting()
	_solid(self, Vector3(20, 1, 14), Vector3.DOWN * 0.5, Fighter.TRACK_LAYER)
	var paint := Metal.paint(Color("d8dbdc"), 0.08)
	paint.albedo_texture = DECK
	paint.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = LIMIT * 2.0
	Metal.place(self, floor_mesh, Vector3.ZERO, paint)
	Metal.box(self, Vector3(48, 0.5, 48), Vector3.DOWN * 1.1, _shadow)
	for i in 4:
		var side := Node3D.new()
		add_child(side)
		side.rotation.y = i * PI * 0.5
		_perimeter(side, i % 2 == 0)


func _lighting() -> void:
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color("0f1826")
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color("c9ddff")
	environment.environment.ambient_light_energy = 0.46
	add_child(environment)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-49.0, -36.0, 0)
	key.light_energy = 0.94
	key.shadow_enabled = true
	key.directional_shadow_max_distance = 40.0
	add_child(key)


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
