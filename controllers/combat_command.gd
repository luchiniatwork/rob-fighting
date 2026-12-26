class_name CombatCommand
extends RefCounted
## Drive demand, not a velocity. Positive steering turns right.
var throttle := 0.0
var steering := 0.0
var primary := false
var brake := false
