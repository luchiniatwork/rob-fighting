class_name SideDrum
extends ArenaHazard
## A solid core with a wider ring of cutting teeth. The drives clutch out
## after each bite. The dark drum still blocks travel while it coasts.
const RADIUS := 0.82
const RESET := 1.25
var rotor := Node3D.new()
var reduced_motion := false
var _lamp := ArenaMetal.paint(Color("ff4f61"), 0.1, 1.1)
var _direction := 1.0


func _ready() -> void:
	_direction = signf(position.x * position.z)
	var steel := ArenaMetal.paint(Color("cad0dc"), 0.4)
	var dark := ArenaMetal.paint(Color("162338"), 0.5)
	var hub := StaticBody3D.new()
	hub.collision_layer = 2
	hub.collision_mask = Fighter.BOT_LAYER
	var shape := CylinderShape3D.new()
	shape.radius = 0.61
	shape.height = 0.84
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position.y = 0.42
	hub.add_child(collider)
	add_child(hub)
	add_child(rotor)
	ArenaMetal.cylinder(self, RADIUS + 0.16, 0.025, Vector3.UP * 0.01, dark)
	ArenaMetal.cylinder(self, 0.61, 0.82, Vector3.UP * 0.41, dark)
	ArenaMetal.cylinder(self, 0.58, 0.05, Vector3.UP * 0.83, _lamp)
	ArenaMetal.cylinder(self, 0.43, 0.07, Vector3.UP * 0.85, dark)
	ArenaMetal.cylinder(self, 0.17, 0.1, Vector3.UP * 0.87, steel)
	for i in 8:
		var angle := TAU * i / 8
		var tooth := Vector3(0, 0.46, 0.695).rotated(Vector3.UP, angle)
		ArenaMetal.box(rotor, Vector3(0.16, 0.62, 0.25), tooth, steel).rotation.y = angle + 0.4 * _direction
		var mark := Vector3(0, 0.89, 0.32).rotated(Vector3.UP, angle)
		ArenaMetal.box(rotor, Vector3(0.12, 0.03, 0.17), mark, _lamp).rotation.y = angle + 0.55 * _direction


func reset() -> void:
	rotor.rotation.y = 0.0
	cooldown = 0.0
	_lamp.emission_enabled = true
	_lamp.albedo_color = Color("ff4f61")


func advance(delta: float) -> void:
	if cooldown > 0.0:
		cooldown -= delta
		if cooldown <= 0.0:
			reset()
	else:
		rotor.rotation.y += delta * _direction * (1.2 if reduced_motion else 6.5)


func contact(body: Fighter) -> CombatImpact:
	if cooldown > 0.0:
		return null
	var axis := global_position + Vector3.UP * clampf(body.global_position.y, 0.15, 0.77)
	var half := body.spec.hull_size * 0.5
	var point := body.to_global(body.to_local(axis).clamp(-half, half))
	var offset := point - axis
	if offset.length() > RADIUS:
		return null
	cooldown = RESET
	_lamp.emission_enabled = false
	_lamp.albedo_color = Color("563641")
	var inward := offset.slide(Vector3.UP).normalized()
	var tangent := Vector3.UP.cross(inward) * _direction
	var kick := (inward * 3.2 + tangent * 5.0) * minf(body.mass, 26.0)
	return CombatImpact.new("drum", point, inward, 21.0, kick)
