class_name ControlDesk
extends FreeDesk
## Modal capture runs before Control navigation. A rejected binding never replaces a working one.
var settings: FreeSettings
var _index := 0
var _target: Button
var _id := ""
var _pad := false
var _held_device := -1
var _cancel_time := 0.0
var _reset_button: Button
var _cancel: Button
var _status: Label
var _grid := GridContainer.new()
var _sections: OptionButton


func open(preferences: FreeSettings, done: Callable) -> void:
	settings = preferences
	build(L10n.t("Remap controls"), done)
	var controls := column(735)
	var choices := []
	for title: String in Bindings.PAGES:
		choices.append(L10n.t(title))
	_sections = option(controls, "Context", choices, 0, _show_section)
	_grid.columns = 5
	_grid.add_theme_constant_override("v_separation", 7)
	_grid.add_theme_constant_override("h_separation", 10)
	controls.add_child(_grid)
	var tips := column()
	label(tips, L10n.t("KEYBOARD   /   GAMEPAD"), Ink.MINT)
	note(tips, L10n.t("Choose a section, then a binding. Clear a conflict before reusing a control. P1 and P2 use separate pads."))
	note(tips, L10n.t("Arrows, D-pad, Enter and Esc always navigate menus. Left stick still drives. Exit, Select and Back cannot be cleared."))
	_status = note(tips, "")
	_status.add_theme_color_override("font_color", Ink.AMBER)
	space(tips)
	_cancel = action(tips, "CancelCapture", L10n.t("Cancel capture"), _stop)
	_cancel.hide()
	_reset_button = action(tips, "ResetAll", L10n.t("Reset all controls"), _reset)
	_show_section(0)
	set_process(false)


func _show_section(index: int) -> void:
	_index = index
	for child in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	for title: String in ["Action", "Keyboard", "", "Gamepad", ""]:
		label(_grid, L10n.t(title), Ink.MINT, 16)
	for id: String in Bindings.page(index):
		label(_grid, Bindings.label(id), Ink.TEXT, 16).size_flags_horizontal = SIZE_EXPAND_FILL
		for device in 2:
			var field := id + ("_pad" if device else "_key")
			var bind := action(_grid, field, Bindings.hint(id, device), _listen.bind(id, bool(device), field))
			bind.custom_minimum_size = Vector2(128, 40)
			bind.add_theme_font_size_override("font_size", 16)
			bind.accessibility_name = Bindings.label(id) + " · " + L10n.t("Gamepad" if device else "Keyboard") + " · " + bind.text
			var clear := action(_grid, "Clear_" + field, L10n.t("Clear"), _assign.bind(id, bool(device), -1, bind))
			clear.add_theme_font_size_override("font_size", 15)
			clear.custom_minimum_size.y = 40
			clear.accessibility_name = clear.text + " · " + bind.accessibility_name
			clear.disabled = id in ["accept", "cancel", "leave"]
	_sections.grab_focus()


func _listen(id: String, pad: bool, field: String) -> void:
	_target = _grid.get_node(field)
	_id = id
	_pad = pad
	_target.text = "…"
	_status.text = L10n.t("Press a pad button. Hold %s or press Esc to cancel.") % Bindings.hint("cancel", 1) if pad else L10n.t("Press a key. Esc or the pad cancel button stops capture.")
	_cancel.show()
	body.mouse_filter = MOUSE_FILTER_STOP
	_grid.mouse_behavior_recursive = MOUSE_BEHAVIOR_DISABLED
	_sections.disabled = true
	_reset_button.disabled = true


func _input(event: InputEvent) -> void:
	if not _target or event is InputEventMouse:
		return
	get_viewport().set_input_as_handled()
	if event.is_echo():
		return
	if event is InputEventJoypadButton and event.button_index == Bindings.active.cancel[1]:
		if not _pad:
			if event.pressed:
				_stop()
			return
		if event.pressed:
			_held_device = event.device
			_cancel_time = 0.0
			set_process(true)
		elif event.device == _held_device:
			_assign(_id, true, event.button_index, _target)
		return
	if not event.is_pressed():
		return
	if event is InputEventKey and (event.keycode == KEY_ESCAPE or event.physical_keycode == KEY_ESCAPE):
		_stop()
	elif _pad and event is InputEventJoypadButton:
		_assign(_id, true, event.button_index, _target)
	elif not _pad and event is InputEventKey and not event.alt_pressed and not event.meta_pressed:
		if event.keycode not in [KEY_CTRL, KEY_SHIFT, KEY_ALT, KEY_META]:
			_assign(_id, false, Bindings.key_code(event), _target)


func _process(delta: float) -> void:
	_cancel_time += delta
	if _cancel_time >= 0.8:
		_stop()


func _stop() -> void:
	set_process(false)
	_held_device = -1
	_cancel.hide()
	_grid.mouse_behavior_recursive = MOUSE_BEHAVIOR_INHERITED
	_sections.disabled = false
	_reset_button.disabled = false
	_target.text = Bindings.hint(_id, int(_pad))
	_target.grab_focus()
	_target = null
	_status.text = L10n.t("Cancelled")


func _assign(id: String, pad: bool, code: int, target: Button) -> void:
	if _target:
		_stop()
	var issue := Bindings.conflict(settings.bindings, id, pad, code)
	if issue != "":
		_status.text = issue
		return
	settings.bindings[id][int(pad)] = code
	_commit(target.name)


func _reset() -> void:
	settings.bindings = Bindings.DEFAULTS.duplicate(true)
	_commit("")


func _commit(focus: String) -> void:
	Bindings.activate(settings.bindings)
	_status.text = L10n.t("Settings saved for all modes." if settings.save() else "Could not save. Settings apply until you quit.")
	_show_section(_index)
	if focus != "":
		_grid.get_node(focus).grab_focus()
	footer.text = L10n.t("Arrows / D-pad   Move       %s   Select") % Bindings.hint("accept")
	back_hint.text = L10n.t("%s   Back") % Bindings.hint("cancel")
