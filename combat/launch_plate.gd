class_name LaunchPlate
extends ArenaHazard
## Pressure-triggered floor ram. The striped ring is live; the piston retracts
## and its indicator goes dark for three seconds after firing.
const RADIUS := 1.08
const RELOAD := 3.0

var _piston := Node3D.new()
var _lamp := ArenaMetal.paint(Color("ff973c"), 0.12, 1.0)


func _ready() -> void:
	# The pressure strip reaches the wheel bump stops at normal ride height.
	_trigger(RADIUS, 0.0, 0.08)
	var iron := ArenaMetal.paint(Color("162235"), 0.55)
	var steel := ArenaMetal.paint(Color("8896a2"), 0.42)
	ArenaMetal.cylinder(self, RADIUS + 0.1, 0.04, Vector3.DOWN * 0.01, iron)
	for i in 18:
		var angle := i * TAU / 18.0
		var at := Vector3(0, 0.016, 0.97).rotated(Vector3.UP, angle)
		ArenaMetal.box(self, Vector3(0.15, 0.016, 0.27), at, _lamp).rotation.y = angle + 0.4
	add_child(_piston)
	ArenaMetal.cylinder(_piston, 0.79, 0.42, Vector3.DOWN * 0.19, steel)
	ArenaMetal.cylinder(_piston, 0.72, 0.02, Vector3.UP * 0.025, iron)
	for x in [-1, 1]:
		for z in [-0.2, 0.2]:
			var at := Vector3(0.2 * x, 0.043, z)
			ArenaMetal.box(_piston, Vector3(0.49, 0.018, 0.13), at, _lamp).rotation.y = -0.55 * x
	ArenaMetal.batch_boxes(_piston)
	ArenaMetal.batch_boxes(self)


func recorded_pose() -> Vector2:
	return Vector2(_piston.position.y, float(cooldown <= 0.0))


func display_pose(pose: Vector2) -> void:
	_piston.position.y = pose.x
	_lamp.emission_enabled = bool(pose.y)
	_lamp.albedo_color = Color("ff973c") if pose.y else Color("655752")


func reset() -> void:
	cooldown = 0.0
	display_pose(Vector2(0, 1))


func advance(delta: float) -> void:
	if cooldown <= 0.0:
		return
	cooldown -= delta
	_piston.position.y = 0.4 * smoothstep(RELOAD - 0.45, RELOAD, cooldown)
	if cooldown <= 0.0:
		reset()


func contact(body: Fighter) -> CombatImpact:
	if cooldown > 0.0:
		return null
	var point: Variant = _overlap(body)
	if point == null:
		return null
	cooldown = RELOAD
	display_pose(Vector2(_piston.position.y, 0))
	var toward_center := -global_position.slide(Vector3.UP).normalized()
	var lift := (Vector3.UP * 5.2 + toward_center * 2.8) * minf(body.mass, 26.0)
	return CombatImpact.new("floor ram", point, Vector3.UP, 13.0, lift)
