class_name Practice
extends Node
## Keep the editor and its undo stack alive while the arena uses disposable specs.
signal exit_requested

const MATCH := preload("res://combat/match.tscn")

@onready var workshop: Workshop = $Workshop
var bout: CombatMatch
var steady := false
var sound := true


func _ready() -> void:
	workshop.test_requested.connect(_test)
	workshop.exit_requested.connect(_leave)
	if get_tree().current_scene == self:
		workshop.ui.back.text = "Quit"


func _test(spec: RobotSpec) -> void:
	if bout != null:
		return
	var kind := "flipper" if spec.weapon == &"wedge" else "wedge"
	var opponent := RobotBlueprint.starter(kind, workshop.get_blueprint().division)
	workshop.hide()
	workshop.process_mode = PROCESS_MODE_DISABLED
	bout = MATCH.instantiate()
	bout.set_presentation(steady, sound)
	bout.configure(spec, RobotAssembly.build(opponent))
	bout.exit_requested.connect(_return_to_deck)
	add_child(bout)


func _return_to_deck() -> void:
	bout.queue_free()
	bout = null
	workshop.process_mode = PROCESS_MODE_INHERIT
	workshop.show()
	workshop.ui.deck.grab_focus()


func _leave() -> void:
	if get_tree().current_scene == self:
		get_tree().quit()
	else:
		exit_requested.emit()
