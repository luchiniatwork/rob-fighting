class_name Career
extends Control
## Scene host. The editor gets a copy of the plan, not access to the team.
## Only this scene's registered match may settle an official receipt.
signal exit_requested

const PRACTICE := preload("res://core/practice.tscn")
const MATCH := preload("res://combat/match.tscn")
var club := CareerTeam.new()
var settings := FreeSettings.new()
var prompt: ForfeitPrompt
var view: CareerView
var practice: Practice
var bout: CombatMatch
var _loan := false
var _ticket := 0
var _paid := false
var _retry: CareerWidgets
var _discard: Button


func _ready() -> void:
	club.resume()
	if not club.state.is_empty() and not club.idle():
		_failure()
	elif club.interrupted:
		_show("debrief", "Interrupted official entry forfeited.")
	else:
		_show("home")


func _show(page: String, notice := "", index := 0, focus := "") -> void:
	if view:
		view.hide()
		view.queue_free()
	view = CareerView.new()
	add_child(view)
	view.render(club, page, index, notice, focus)
	view.action.connect(_action)


func _exit() -> void:
	if exit_requested.get_connections().is_empty() and get_tree().current_scene == self:
		get_tree().quit()
	else:
		exit_requested.emit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and bout and not _loan and not _paid and bout.report.is_empty():
		# A normal window close can still charge for actual battle damage.
		# A crash leaves the registration for resume() to forfeit instead.
		_paid = club.forfeit(_ticket, bout.fighters[0].condition.snapshot())


func _input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo() or is_queued_for_deletion():
		return
	if (bout and not _retry) or (practice and practice.bout):
		return
	var pad := JOY_BUTTON_INVALID
	if event is InputEventJoypadButton:
		pad = event.button_index
	if pad == JOY_BUTTON_A:
		var target := get_viewport().gui_get_focus_owner() as Button
		if target and is_ancestor_of(target) and not target.disabled:
			get_viewport().set_input_as_handled()
			if target is OptionButton:
				target.show_popup()
			else:
				if target.toggle_mode:
					target.button_pressed = not target.button_pressed
				target.pressed.emit()
			return
	if _retry:
		return
	if practice:
		if pad != JOY_BUTTON_INVALID:
			_bench_pad(pad)
		return
	if view and (event.is_action_pressed("ui_cancel") or pad in [JOY_BUTTON_B, JOY_BUTTON_Y]):
		get_viewport().set_input_as_handled()
		if view.title and view.title.has_focus():
			view.buttons.create.grab_focus()
		elif view.page == "home":
			_exit()
		else:
			_show("home", "", 0, "page" + view.page)


func _action(command: String, argument: String) -> void:
	if not view or not view.visible or is_queued_for_deletion():
		return
	var ok := true
	var page := view.page
	var index := view.index
	var note := ""
	var focus := ""
	match command:
		"exit":
			_exit()
			return
		"page", "go":
			page = argument
			index = 0
		"index":
			index = int(argument)
			focus = command + argument
		"create":
			ok = club.create(view.title.text)
			note = "Team registered. Review sponsors for signing cash."
		"edit":
			_workshop()
			return
		"fight", "exhibit":
			_start_match(command == "exhibit")
			return
		"sign", "performance":
			var performance := command == "performance"
			var cash := CareerDeals.signing(club.state, argument, performance)
			ok = club.sign(argument, performance)
			note = "Signed %s   /   +$%d" % [CareerDeals.OFFERS[argument].name, cash]
		"buy":
			ok = club.buy(argument)
			note = "Purchased %s   /   −$%d" % [PartCatalog.PARTS[argument].label, CareerGarage.price(argument)]
			focus = command + argument
		"kit":
			ok = club.buy_missing()
			note = "Parts purchased   /   −$%d" % view.invoice.parts_cost
		"repair":
			var cost := CareerGarage.repair_cost(club.team().stock[int(argument)])
			ok = club.repair(int(argument))
			note = "Repaired #%03d   /   −$%d" % [int(argument) + 1, cost]
		"repair_all":
			ok = club.service_plan()
			note = "Active plan serviced   /   −$%d" % view.invoice.service
		"switch":
			ok = club.switch_to(argument)
			page = "home"
			note = "Entered " + argument.capitalize()
		"season":
			ok = club.next_season()
			page = "home"
			note = "Season opened. Win the qualifier to enter the league."
	_show(page, note if ok else "Transaction declined. Nothing changed.", index, focus)


func _workshop() -> void:
	view.hide()
	practice = PRACTICE.instantiate()
	practice.settings = settings
	var editor := practice.get_node("Workshop") as Workshop
	editor.brands = club.brands()
	editor.set_blueprint(club.plan())
	var division: String = club.state.division
	var starter: String = CareerTour.CLASSES[division].kit
	var options := ["saw", "hammer", "lifter", "drum", "bar", "flick"]
	options.erase(starter)
	options.push_front(starter)
	for kind in options:
		var design := CareerTour.kit(kind, division)
		if CareerTour.entry_error(design, division).is_empty():
			editor.extra_plans.append(design)
	practice.exit_requested.connect(_save_plan)
	add_child(practice)
	var ui := practice.workshop.ui
	for control in [ui.save, ui.load_build, ui.slot]:
		control.hide()
	ui.division.disabled = true
	ui.back.text = "‹  Save plan"
	# Hidden library controls change the closest neighbors. Keep all three
	# career actions on a predictable horizontal path from the LB shortcut.
	ui.back.focus_neighbor_right = ui.back.get_path_to(ui.preset)
	ui.preset.focus_neighbor_left = ui.preset.get_path_to(ui.back)
	ui.preset.focus_neighbor_right = ui.preset.get_path_to(ui.test)
	ui.test.focus_neighbor_left = ui.test.get_path_to(ui.preset)
	var help := Label.new()
	help.text = "New build: class kits   ·   B Parts   X Remove   Y Save"
	help.add_theme_color_override("font_color", WorkshopView.MINT)
	ui.test.get_parent().add_child(help)
	_discard = Button.new()
	_discard.text = "Discard unsaved plan"
	_discard.pressed.connect(_close_editor.bind("Plan discarded. Previous design retained."))
	_discard.visibility_changed.connect(func(): help.visible = not _discard.visible)
	_discard.hide()
	ui.test.get_parent().add_child(_discard)


func _bench_pad(button: JoyButton) -> void:
	var deck := practice.workshop.ui.deck
	if button == JOY_BUTTON_Y:
		_save_plan()
	elif deck.has_focus():
		# WorkshopDeck handles selection and releases focus at grid edges.
		match button:
			JOY_BUTTON_X: deck.picked.emit(deck.cursor, "", true)
			JOY_BUTTON_B: practice.workshop.ui.inspect.grab_focus()
			_: return
	else:
		return
	get_viewport().set_input_as_handled()


func _save_plan() -> void:
	if not practice or practice.bout:
		return
	if not club.save_plan(practice.workshop.get_blueprint()):
		practice.workshop.ui.message.text = "Plan not saved. " + club.store.warning
		_discard.show()
		return
	_close_editor("Plan saved. New parts must be purchased in Supply.")


func _close_editor(message: String) -> void:
	practice.queue_free()
	practice = null
	_show("home", message)


func _start_match(loan: bool) -> void:
	if bout or not club.idle():
		return
	_loan = loan
	_paid = false
	_ticket = club.state.revision if loan else club.register()
	if _ticket == 0:
		_show("scout", "Entry rejected. Check hardware and save status.")
		return
	var left: RobotSpec
	var rival: RobotBlueprint
	if loan:
		left = RobotAssembly.build(RobotBlueprint.starter("flipper", "antweight"))
		rival = RobotBlueprint.starter("wedge", "antweight")
		rival.display_name = CareerTour.RIVALS.zip.name
	else:
		left = CareerGarage.build(club.team(), club.state.pending.serials, club.brands())
		rival = club.rival_plan()
	view.hide()
	bout = MATCH.instantiate()
	settings.apply(bout)
	bout.managed_round = true
	if not loan:
		var rules: Dictionary = CareerTour.CLASSES[club.state.division]
		var rival_data: Dictionary = CareerTour.RIVALS[club.rival_id()]
		bout.venue = rules.venue
		bout.hazards = rules.get("rams", false)
		bout.drums = rules.get("drums", false)
		bout.reply = rival_data.reply
		bout.tactic = rival_data.get("tactic", ArenaDriver.Tactic.PRESS)
		if club.state.division in ["middleweight", CareerTour.WORLD]:
			bout.difficulty = ArenaDriver.Skill.ACE
	bout.configure(left, RobotAssembly.build(rival))
	bout.finished.connect(_finish)
	bout.exit_requested.connect(_request_leave)
	add_child(bout)


func _finish(report: Dictionary) -> void:
	if not _paid:
		_paid = club.exhibition(_ticket, report) if _loan else club.settle(_ticket, report)


func _request_leave() -> void:
	if _loan or not bout.report.is_empty():
		_leave_match()
		return
	bout.controls.clear()
	prompt = ForfeitPrompt.new()
	prompt.controls = bout.controls
	prompt.decided.connect(func(forfeit: bool):
		prompt = null
		if forfeit:
			_leave_match()
	)
	add_child(prompt)


func _leave_match() -> void:
	if not bout:
		return
	var abandoned := bout.report.is_empty()
	if abandoned and not _loan:
		_paid = club.forfeit(_ticket, bout.fighters[0].condition.snapshot())
	elif not abandoned and not _paid:
		_finish(bout.report)
	if not _paid and not (_loan and abandoned):
		_failure()
		return
	bout.queue_free()
	bout = null
	if _loan and abandoned:
		_show("loan", "Exhibition left early. No payout or penalty.")
	else:
		_show("debrief")


func _failure() -> void:
	# Keep the result in memory and the disk entry locked if a write fails.
	if bout:
		bout.process_mode = PROCESS_MODE_DISABLED
		bout.get_node("HUD").hide()
	_retry = CareerWidgets.new()
	add_child(_retry)
	var center := CenterContainer.new()
	_retry.add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var panel := _retry.card(center)
	_retry.label(panel, "Result not saved", WorkshopView.BAD, 25)
	_retry.label(panel, club.store.warning)
	_retry.label(panel, "Leaving an unresolved official entry will count as a forfeit.")
	_retry.button(panel, "Retry save", "retry", "", true, true).grab_focus()
	_retry.button(panel, "Leave career", "exit")
	_retry.action.connect(_retry_save)


func _retry_save(command: String, _argument: String) -> void:
	if command == "exit":
		_exit()
		return
	_retry.queue_free()
	_retry = null
	if bout:
		_leave_match()
	elif club.forfeit(club.state.pending.id):
		_show("debrief", "Interrupted official entry forfeited.")
	else:
		_failure()
