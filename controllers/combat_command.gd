class_name CombatCommand
extends RefCounted
## Drive demand, not a velocity. Positive steering turns right.
var throttle := 0.0
var steering := 0.0
var primary := false
var secondary := false
var brake := false


func held(group: int) -> bool:
	return primary if group == 1 else secondary


func trigger(group: int) -> void:
	if group == 1:
		primary = true
	else:
		secondary = true
