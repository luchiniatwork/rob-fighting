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
	# Preserve the single-slot shortcut. Once another file exists, choose
	# explicitly before resuming (and potentially forfeiting) any career.
	for number in range(2, CareerSave.SLOTS + 1):
		var store := CareerSave.new(number)
		if FileAccess.file_exists(store.path) or FileAccess.file_exists(store.mirror):
			_show("slots")
			return
	_open_slot(1)


func _open_slot(number: int) -> void:
	if bout or practice or _retry or (not club.state.is_empty() and not club.idle()):
		return
	club = CareerTeam.new(number)
	club.resume()
	if not club.state.is_empty() and not club.idle():
		_failure()
	elif club.interrupted:
		_show("debrief", L10n.t("Interrupted official entry forfeited."))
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
	if pad != JOY_BUTTON_INVALID and event.is_action_pressed("ui_accept"):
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
		if pad != JOY_BUTTON_INVALID or event is InputEventKey:
			_bench_pad(Bindings.action(event, Bindings.WORKSHOP), pad != JOY_BUTTON_INVALID)
		return
	# A printable shortcut must not consume part of a team name.
	if view and view.title and view.title.has_focus() and event is InputEventKey and event.keycode != KEY_ESCAPE:
		return
	if view and (event.is_action_pressed("ui_cancel") or Bindings.action(event, ["return"]) == "return"):
		get_viewport().set_input_as_handled()
		if view.title and view.title.has_focus():
			view.buttons.create.grab_focus()
		elif view.page == "home" or (view.page == "slots" and club.state.is_empty()):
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
		"slot":
			_open_slot(int(argument))
			return
		"page", "go":
			page = argument
			index = 0
		"index":
			index = int(argument)
			focus = command + argument
		"create":
			ok = club.create(view.title.text)
			note = L10n.t("Team registered. Review sponsors for signing cash.")
		"edit":
			_workshop()
			return
		"fight", "exhibit", "invite":
			_start_match(command == "exhibit", command == "invite")
			return
		"fund", "make", "upgrade":
			var before: int = club.state.cash
			match command:
				"fund":
					ok = club.fund(argument)
					note = L10n.t(CareerDevelopment.PROJECTS[argument].name)
				"make":
					ok = club.manufacture(argument)
					note = L10n.t("Made ") + L10n.t(PartCatalog.PARTS[argument].label)
				"upgrade":
					ok = club.upgrade()
					note = L10n.t("Installed service seals")
			note += "   /   −$%d" % (before - club.state.cash)
			focus = command + argument
		"sign", "performance", "counter":
			var cash := CareerDeals.signing(club.state, argument, command != "sign")
			ok = club.sign(argument, command == "performance", command == "counter")
			note = L10n.t("Signed %s   /   +$%d") % [CareerDeals.OFFERS[argument].name, cash]
		"buy":
			ok = club.buy(argument)
			note = L10n.t("Purchased %s   /   −$%d") % [L10n.t(PartCatalog.PARTS[argument].label), CareerGarage.price(argument)]
			focus = command + argument
		"kit":
			ok = club.buy_missing()
			note = L10n.t("Parts purchased   /   −$%d") % view.invoice.parts_cost
		"repair":
			var cost := CareerGarage.repair_cost(club.team().stock[int(argument)], club.state.development.staff)
			ok = club.repair(int(argument))
			note = L10n.t("Repaired #%03d   /   −$%d") % [int(argument) + 1, cost]
		"repair_all":
			ok = club.service_plan()
			note = L10n.t("Active plan serviced   /   −$%d") % view.invoice.service
		"switch":
			ok = club.switch_to(argument)
			page = "home"
			note = L10n.t("Entered ") + L10n.t(argument.capitalize())
		"season":
			ok = club.next_season()
			page = "home"
			note = L10n.t("Season opened. Win the qualifier to enter the league.")
	_show(page, note if ok else L10n.t("Transaction declined. Nothing changed."), index, focus)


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
	ui.back.text = L10n.t("‹  Save plan")
	# Hidden library controls change the closest neighbors. Keep all three
	# career actions on a predictable horizontal path from the LB shortcut.
	ui.back.focus_neighbor_right = ui.back.get_path_to(ui.preset)
	ui.preset.focus_neighbor_left = ui.preset.get_path_to(ui.back)
	ui.preset.focus_neighbor_right = ui.preset.get_path_to(ui.test)
	ui.test.focus_neighbor_left = ui.test.get_path_to(ui.preset)
	var help := Label.new()
	help.text = L10n.t("New build: kits · %s Parts · %s Remove · %s Save") % [Bindings.hint("cancel"), Bindings.hint("remove"), Bindings.hint("quick")]
	help.add_theme_color_override("font_color", WorkshopView.MINT)
	ui.test.get_parent().add_child(help)
	_discard = Button.new()
	_discard.text = L10n.t("Discard unsaved plan")
	_discard.pressed.connect(_close_editor.bind(L10n.t("Plan discarded. Previous design retained.")))
	_discard.visibility_changed.connect(func(): help.visible = not _discard.visible)
	_discard.hide()
	ui.test.get_parent().add_child(_discard)


func _bench_pad(action: String, pad: bool) -> void:
	var deck := practice.workshop.ui.deck
	if action == "quick" and (pad or not get_viewport().gui_get_focus_owner() is LineEdit):
		_save_plan()
	elif deck.has_focus() and pad:
		match action:
			"remove": deck.picked.emit(deck.cursor, "", true)
			"cancel": practice.workshop.ui.inspect.grab_focus()
			_: return
	else:
		return
	get_viewport().set_input_as_handled()


func _save_plan() -> void:
	if not practice or practice.bout:
		return
	if not club.save_plan(practice.workshop.get_blueprint()):
		practice.workshop.ui.message.text = L10n.t("Plan not saved. ") + club.store.warning
		_discard.show()
		return
	_close_editor(L10n.t("Plan saved. New parts must be purchased in Supply."))


func _close_editor(message: String) -> void:
	practice.queue_free()
	practice = null
	_show("home", message)


func _start_match(loan: bool, invitation := false) -> void:
	if bout or not club.idle():
		return
	_loan = loan
	_paid = false
	_ticket = club.receipt_id() if loan else club.register(invitation)
	if _ticket == 0:
		_show("events" if invitation else "scout", L10n.t("Entry rejected. Check hardware and save status."))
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
		var rules: Dictionary = TourBook.EVENTS[club.state.pending.event] if invitation else CareerTour.CLASSES[club.state.division]
		var rival_data: Dictionary = club.team().rivals[club.rival_id()]
		bout.pits = rules.get("pits", false)
		bout.gates = rules.get("gates", false)
		bout.objective = rules.get("objective", CombatMatch.Objective.STANDARD)
		bout.venue = rules.venue
		bout.hazards = rules.get("rams", false)
		bout.drums = rules.get("drums", false)
		bout.reply = rival_data.reply
		bout.tactic = rival_data.tactic
		if club.state.division in ["middleweight", CareerTour.WORLD]:
			bout.difficulty = ArenaDriver.Skill.ACE
	bout.configure(left, RobotAssembly.build(rival))
	# Queued signals from an old result cannot settle or leave a later entry.
	var source := bout.get_instance_id()
	bout.finished.connect(_finish.bind(_ticket, source))
	bout.exit_requested.connect(_request_leave.bind(_ticket, source))
	add_child(bout)


func _finish(report: Dictionary, ticket: int, source: int) -> void:
	if bout and ticket == _ticket and source == bout.get_instance_id() and not _paid:
		_paid = club.exhibition(_ticket, report) if _loan else club.settle(_ticket, report)


func _request_leave(ticket: int, source: int) -> void:
	if not bout or ticket != _ticket or source != bout.get_instance_id():
		return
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
		_finish(bout.report, _ticket, bout.get_instance_id())
	if not _paid and not (_loan and abandoned):
		_failure()
		return
	bout.queue_free()
	bout = null
	if _loan and abandoned:
		_show("loan", L10n.t("Exhibition left early. No payout or penalty."))
	else:
		_show("debrief")


func _failure() -> void:
	# Keep the result in memory and the disk entry locked if a write fails.
	if view:
		view.hide()
	if bout:
		bout.process_mode = PROCESS_MODE_DISABLED
		bout.get_node("HUD").hide()
	_retry = CareerWidgets.new()
	add_child(_retry)
	var center := CenterContainer.new()
	_retry.add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var panel := _retry.card(center)
	_retry.label(panel, L10n.t("Result not saved"), WorkshopView.BAD, 25)
	_retry.label(panel, club.store.warning)
	_retry.label(panel, L10n.t("Leaving an unresolved official entry will count as a forfeit."))
	_retry.button(panel, L10n.t("Retry save"), "retry", "", true, true).grab_focus()
	_retry.button(panel, L10n.t("Leave career"), "exit")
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
		_show("debrief", L10n.t("Interrupted official entry forfeited."))
	else:
		_failure()
