class_name RobotSpec
extends RefCounted
## Transient bridge from a validated blueprint to a fighter. Not a save format.
## +Y is up, -Z is forward. All offsets are relative to the hull center.
## Normalize real-world divisions to a common arena scale before setting these values.

var finish: Dictionary = RobotBlueprint.STANDARD.duplicate()
var outline := "open"
var display_name: String = "Rookie"
var hull_size: Vector3 = Vector3(1.6, 0.52, 1.9)
var mass: float = 20.0
var center_of_mass: Vector3 = Vector3(0.0, -0.08, 0.0)
var acceleration: float = 15.0
var top_speed: float = 8.0
var turn_rate: float = 3.0
var weapon: StringName = &"flipper"
## Runtime parts carry instance IDs, local transforms, definition IDs and mount information.
## A fresh list belongs to each fighter. Never write match damage into a blueprint.
var parts: Array[Dictionary] = []


func has_layout() -> bool:
	return not parts.is_empty() and parts[0].has("transform")
