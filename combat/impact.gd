class_name CombatImpact
extends RefCounted
## World-space contact, incoming direction, damage budget and impulse (N·s).
## Queue both sides' contacts before settling damage for this physics tick.
var kind: String
var point: Vector3
var incoming: Vector3
var damage: float
var impulse: Vector3
var glancing := false
var tool_id := ""


func _init(source: String, at: Vector3, direction: Vector3, strength: float,
		push := Vector3.ZERO, id := "") -> void:
	kind = source
	point = at
	incoming = direction.normalized()
	damage = strength
	impulse = push
	tool_id = id
