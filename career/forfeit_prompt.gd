class_name ForfeitPrompt
extends CanvasLayer
## Only an active official bout uses this modal. Pause physics and the clock
## together; the host remains responsible for registration and settlement.
signal decided(forfeit: bool)
var ui := CareerWidgets.new()
var controls: CombatInput


func _ready() -> void:
	layer = 5
	process_mode = PROCESS_MODE_WHEN_PAUSED
	get_tree().paused = true
	ui.backdrop = Color(WorkshopView.BG, 0.78)
	add_child(ui)
	var center := CenterContainer.new()
	ui.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := ui.card(center)
	ui.label(panel, L10n.t("OFFICIAL BOUT    /    PAUSED"), WorkshopView.MINT)
	ui.label(panel, L10n.t("Leave the arena?"), WorkshopView.TEXT, 27)
	ui.label(panel, L10n.t("Forfeit: a loss, no payout and a missed sponsor target."))
	ui.label(panel, L10n.t("Keep battle damage plus 10% wear, even with seals."), WorkshopView.AMBER)
	ui.button(panel, L10n.t("Resume fight"), "resume", "", true, true).grab_focus()
	ui.button(panel, L10n.t("Forfeit bout"), "forfeit")
	ui.label(panel, L10n.t("%s   Resume     ·     Closing the game forfeits.") % [Bindings.hint("cancel")], WorkshopView.MUTED)
	ui.action.connect(func(command: String, _arg: String): _choose(command == "forfeit"))


func _input(event: InputEvent) -> void:
	if (event is InputEventJoypadButton or event is InputEventJoypadMotion) and (event.device < 0 or event.device not in controls.pads):
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_choose(false)


func _choose(forfeit: bool) -> void:
	if is_queued_for_deletion():
		return
	queue_free()
	get_tree().paused = false
	decided.emit(forfeit)


func _exit_tree() -> void:
	if not is_queued_for_deletion():
		get_tree().paused = false
