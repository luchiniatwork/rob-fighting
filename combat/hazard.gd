@abstract
class_name ArenaHazard
extends Node3D

var cooldown := 0.0
var _query := PhysicsShapeQueryParameters3D.new()


func _trigger(radius: float, bottom: float, top: float) -> void:
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = top - bottom
	_query.shape = shape
	_query.collision_mask = Fighter.BOT_LAYER
	_query.transform.origin = global_position + Vector3.UP * (bottom + top) * 0.5


# Rest info gives the point on the overlapping fighter, not a point on a
# chassis envelope. A second fighter may be deeper in the same trigger.
func _overlap(body: Fighter) -> Variant:
	var space := get_world_3d().direct_space_state
	var excluded: Array[RID] = []
	while true:
		_query.exclude = excluded
		var hit := space.get_rest_info(_query)
		if hit.is_empty():
			return null
		if hit.rid == body.get_rid():
			return hit.point
		excluded.append(hit.rid)
	return null


# Visual playback must not advance timers or arm an actual contact.
@abstract func recorded_pose() -> Vector2
@abstract func display_pose(pose: Vector2) -> void
@abstract func reset() -> void
@abstract func advance(delta: float) -> void
@abstract func contact(body: Fighter) -> CombatImpact
