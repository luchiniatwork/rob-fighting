class_name Practice
extends Node
## Keep the editor and its undo stack alive while the arena uses disposable specs.
signal exit_requested

const MATCH := preload("res://combat/match.tscn")

@onready var workshop: Workshop = $Workshop
var bout: CombatMatch
var settings := FreeSettings.new()
var previous_trial := {}
var _ambience: AudioStreamPlayer


func _ready() -> void:
	if settings.sound and settings.mix.ambience > 0 and DisplayServer.get_name() != "headless":
		var gain := SoundBank.gain(FreeSettings.QUIET_DB if settings.quiet else 0.0, settings.mix.ambience)
		_ambience = SoundBank.player(workshop, ArenaTracks.clip(&"workshop"), gain - 18.0)
		# Practice now may hide the deck in this very frame.
		_start_ambience.call_deferred()
	workshop.test_requested.connect(_test)
	workshop.trial_requested.connect(_test.bind(true))
	workshop.exit_requested.connect(_leave)
	if get_tree().current_scene == self:
		workshop.ui.back.text = L10n.t("Quit")


func _start_ambience() -> void:
	if _ambience and not bout and not is_queued_for_deletion():
		_ambience.play()


func _test(spec: RobotSpec, measure := false) -> void:
	if bout != null:
		return
	var kind := "flipper" if spec.weapon == &"wedge" else "wedge"
	var opponent := RobotBlueprint.starter(kind, workshop.get_blueprint().division)
	if _ambience:
		_ambience.stop()
	workshop.hide()
	workshop.process_mode = PROCESS_MODE_DISABLED
	bout = MATCH.instantiate()
	if measure:
		bout.trial = DriveTrial.new()
		bout.trial.previous = previous_trial
	settings.apply(bout)
	bout.configure(spec, RobotAssembly.build(opponent))
	bout.exit_requested.connect(_return_to_deck)
	add_child(bout)


func _return_to_deck() -> void:
	if bout.trial and bout.trial.measured.has("watts"):
		previous_trial = bout.trial.measured.duplicate()
	bout.queue_free()
	bout = null
	workshop.process_mode = PROCESS_MODE_INHERIT
	workshop.show()
	_start_ambience.call_deferred()
	workshop.ui.deck.grab_focus()


func _leave() -> void:
	if get_tree().current_scene == self:
		get_tree().quit()
	else:
		exit_requested.emit()
