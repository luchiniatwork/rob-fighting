class_name TravelGate
extends AnimatableBody3D
## Solid but unarmed. Only the visible shoe can push a module; there is no
## proximity hit, launch impulse or extra damage event.
const SIZE := Vector3(0.48, 0.84, 1.24)
const PERIOD := 5.0
var side := 1
var model := Node3D.new()


func place(seconds: float) -> void:
	var z := 1.50 + 1.47 * cos(seconds * TAU / PERIOD)
	position = Vector3(1.65 * side, SIZE.y * 0.5, z * side)


func _ready() -> void:
	collision_layer = 2
	collision_mask = Fighter.BOT_LAYER
	var collider := CollisionShape3D.new()
	var shoe := BoxShape3D.new()
	shoe.size = SIZE
	collider.shape = shoe
	add_child(collider)
	add_child(model)
	var steel := ArenaMetal.paint(Color("223448"), 0.45)
	var beacon := ArenaMetal.paint(Color("fff289"), 0.18, 0.85)
	ArenaMetal.box(model, SIZE, Vector3.ZERO, steel)
	for i in 4:
		var stripe := Vector3(0, 0, -0.45 + i * 0.3)
		ArenaMetal.box(model, Vector3(0.49, 0.85, 0.115), stripe, beacon).rotation.y = 0.28
	for end in [-1, 1]:
		ArenaMetal.box(model, Vector3(0.35, 0.18, 0.02), Vector3(0, 0.19, end * 0.62), beacon)
	ArenaMetal.batch_boxes(model)
