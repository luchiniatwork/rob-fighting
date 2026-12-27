class_name LooseModule
extends RigidBody3D
## One broken module, including all of its proxies. The fighter owns its
## lifetime, not its motion. Scrap bounces off the track and arena but cannot
## pin a fighter, award hits or restore traction underneath the parent.
const LIMIT := 8
const LIFETIME := 4.0
var part_id: String
var age := 0.0


func release(body: Fighter, item: RobotCondition.Module) -> void:
	part_id = item.data.id
	top_level = true
	mass = item.data.mass
	collision_layer = 8
	collision_mask = Fighter.TRACK_LAYER | 2
	continuous_cd = true
	physics_material_override = PhysicsMaterial.new()
	physics_material_override.bounce = 0.23
	physics_material_override.friction = 0.65
	body.add_child(self)
	global_transform = body.global_transform * item.pose
	var arm := global_position - body.to_global(body.center_of_mass)
	var motion := body.linear_velocity + body.angular_velocity.cross(arm)
	linear_velocity = (motion + arm.normalized() * 2.4 + Vector3.UP * 1.7).limit_length(12.0)
	angular_velocity = (body.angular_velocity + arm.cross(Vector3.UP) * 6.0).limit_length(10.0)


func _physics_process(delta: float) -> void:
	age += delta
	if age >= LIFETIME or global_position.y < -1.0:
		queue_free()
