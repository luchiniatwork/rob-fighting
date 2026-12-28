class_name Workshop
extends Control

signal test_requested(spec: RobotSpec)
signal trial_requested(spec: RobotSpec)
signal exit_requested

## Only the Free Mode sandbox opts out, before entering the tree.
var unrestricted_sandbox := false
var brands := SponsorBook.OFFERS.keys()
var extra_plans: Array[RobotBlueprint] = []
var ui := WorkshopView.new()
var _draft := RobotBlueprint.starter()
var _history: Array[RobotBlueprint] = []
var _report: Dictionary
var _selected := ""
var _socket := ""
var _category := 0
var _brush := ""
var _turns := 0
var _group := 1


## Pass a design before adding the scene or when switching to another library.
## Neither callers nor test fights share mutable state with the workshop.
func set_blueprint(draft: RobotBlueprint) -> void:
	_draft = draft.copy()
	_history.clear()
	_selected = ""
	_brush = ""
	_socket = ""
	if is_node_ready():
		_refresh()


func get_blueprint() -> RobotBlueprint:
	return _draft.copy()


func _ready() -> void:
	ui.build(self, unrestricted_sandbox)
	for design in extra_plans:
		ui.preset.add_item(L10n.t("Class / ") + design.display_name)
	ui.back.pressed.connect(exit_requested.emit)
	ui.test.pressed.connect(test_current)
	ui.trial.pressed.connect(_trial)
	ui.setup.pressed.connect(_settings.bind(false))
	ui.paint.pressed.connect(_settings.bind(true))
	ui.config.changed.connect(_configure)
	ui.config.closed.connect(_parts)
	ui.title.text_changed.connect(_rename)
	ui.title.text_submitted.connect(func(_text: String): ui.deck.grab_focus())
	ui.title.focus_exited.connect(func(): ui.title.text = _draft.display_name)
	ui.preset.item_selected.connect(_new_design)
	ui.save.pressed.connect(_save)
	ui.load_build.pressed.connect(_load)
	ui.division.item_selected.connect(_division)
	ui.undo.pressed.connect(_undo)
	ui.balance.pressed.connect(ui.deck.toggle_balance)
	ui.view_angle.pressed.connect(ui.deck.change_angle)
	ui.inspect.pressed.connect(_select.bind(""))
	ui.rotate.pressed.connect(_rotate)
	ui.trigger.pressed.connect(_trigger)
	ui.remove.pressed.connect(_remove)
	ui.parent.pressed.connect(_inspect_parent)
	for i in ui.categories.size():
		ui.categories[i].pressed.connect(_show_category.bind(i))
	for id in ui.palette:
		ui.palette[id].pressed.connect(_choose.bind(id))
	for i in ui.sockets.size():
		ui.sockets[i].pressed.connect(_choose_socket.bind(i))
	ui.deck.cell_changed.connect(_preview)
	ui.deck.picked.connect(_pick)
	_slots()
	_refresh()
	ui.deck.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo() or not is_visible_in_tree():
		return
	if event is InputEventKey:
		if event.alt_pressed or event.meta_pressed:
			return
		if ui.title.has_focus() or ui.config.custom.has_focus():
			if event.is_action_pressed("ui_cancel"):
				ui.deck.grab_focus()
				get_viewport().set_input_as_handled()
			return
	var action := Bindings.action(event, Bindings.WORKSHOP)
	match action:
		"cancel":
			if ui.config.visible:
				_parts()
			elif _brush != "" or _selected != "" or ui.title.has_focus():
				_select("")
			else:
				exit_requested.emit()
		"toolbar": ui.back.grab_focus()
		"deck": ui.deck.grab_focus()
		"quick": test_current()
		"undo": _undo()
		"frame": _settings(false)
		"paint": _settings(true)
		"trial": _trial()
		"prev_part", "next_part":
			_parts()
			var ids := PartCatalog.PARTS.keys()
			var step := 1 if action == "next_part" else -1
			var start := ids.find(_brush) if _brush != "" else (-1 if step > 0 else 0)
			var next: String = ids[posmod(start + step, ids.size())]
			for i in WorkshopView.GROUPS.size():
				if next in WorkshopView.GROUPS.values()[i]:
					_category = i
			_choose(next, false)
		"rotate": _rotate()
		"group": _trigger()
		"delete", "remove": _remove()
		"view": ui.deck.change_angle()
		_: return
	get_viewport().set_input_as_handled()


func _settings(paint: bool) -> void:
	_brush = ""
	_socket = ""
	ui.catalog.hide()
	ui.config.open(paint, _selected, _draft, brands)
	_refresh_tools()


func _parts() -> void:
	ui.config.hide()
	ui.catalog.show()
	ui.deck.grab_focus()


func _configure(field: String, value: String, source: Control) -> void:
	var next := _draft.copy()
	match field:
		"scope":
			ui.config.drive_id = value
			ui.config.refresh(_draft, brands)
			return
		"outline":
			next.outline = value
		"gear", "tyre":
			for part in next.parts:
				if PartCatalog.PARTS[part.definition].function != "drive":
					continue
				if ui.config.drive_id != "" and part.id != ui.config.drive_id:
					continue
				var setting: Dictionary = next.tuning.get(part.id, {"gear": "stock", "tyre": "stock"})
				setting[field] = value
				if setting.gear == "stock" and setting.tyre == "stock":
					next.tuning.erase(part.id)
				else:
					next.tuning[part.id] = setting
		_:
			next.finish[field] = value
	if not next.valid_options():
		_notify(L10n.t("Enter six hex digits for paint. Example: 36a284."), true)
	else:
		_commit_fit(next, _selected)
	ui.config.refresh(_draft, brands)
	source.grab_focus()


func _trial() -> void:
	var spec := RobotAssembly.build(_draft, not unrestricted_sandbox)
	if spec:
		trial_requested.emit(spec)


func _rename(value: String) -> void:
	if not value.strip_edges().is_empty():
		_draft.display_name = value.strip_edges()


func _new_design(index: int) -> void:
	ui.preset.select(0)
	if index == 0:
		return
	var draft := RobotBlueprint.new()
	draft.division = _draft.division
	if index <= RobotBlueprint.PRESETS.size():
		draft = RobotBlueprint.starter(RobotBlueprint.PRESETS.keys()[index - 1], _draft.division)
	elif index > RobotBlueprint.PRESETS.size() + 1:
		draft = extra_plans[index - RobotBlueprint.PRESETS.size() - 2].copy()
	_apply(draft)


func _division(index: int) -> void:
	var next := _draft.copy()
	next.division = PartCatalog.CAPS_KG.keys()[index]
	_apply(next, _selected)


func _slots() -> void:
	for i in BlueprintStore.SLOT_COUNT:
		var saved := BlueprintStore.load_slot(i + 1, false)
		var label := saved.display_name if saved else L10n.t("Empty")
		if saved and not RobotAssembly.build(saved, false):
			label = L10n.t("Check fit") + " · " + label
		elif saved and not RobotAssembly.build(saved):
			label = L10n.t("No cap · ") + label
		ui.slot.set_item_text(i, "%02d  /  %s" % [i + 1, label])


func _save() -> void:
	var slot := ui.slot.selected + 1
	if not unrestricted_sandbox and BlueprintStore.load_slot(slot) == null and BlueprintStore.load_slot(slot, false):
		_notify(L10n.t("No-cap slot. Open unrestricted sandbox or choose another slot."), true)
		return
	var error := BlueprintStore.save_slot(slot, _draft, not unrestricted_sandbox)
	if error != OK:
		_notify(L10n.t("Cannot save: ") + error_string(error), true)
		return
	_slots()
	_notify(L10n.t("Saved %s in slot %02d.") % [_draft.display_name, slot])


func _load() -> void:
	var slot := ui.slot.selected + 1
	var saved := BlueprintStore.load_slot(slot, not unrestricted_sandbox)
	if saved == null and not unrestricted_sandbox and BlueprintStore.load_slot(slot, false):
		_notify(L10n.t("Overweight design. Open unrestricted sandbox to load it."), true)
		return
	if saved == null:
		_notify(L10n.t("Slot %02d is empty or invalid. Draft unchanged.") % slot, true)
		return
	_apply(saved)
	if _report.errors.is_empty():
		_notify(L10n.t("Loaded %s. Undo restores the previous draft.") % _draft.display_name)


func test_current() -> void:
	var spec := RobotAssembly.build(_draft, not unrestricted_sandbox)
	if spec != null:
		_notify(L10n.t("%s ready for risk-free testing.") % spec.display_name)
		test_requested.emit(spec)


func _apply(draft: RobotBlueprint, select_id: String = "") -> void:
	_history.append(_draft)
	if _history.size() > 32:
		_history.pop_front()
	_draft = draft
	_selected = select_id
	_group = _draft.part(_selected).get("group", 1)
	_brush = ""
	_socket = ""
	_refresh()
	ui.deck.grab_focus()


func _undo() -> void:
	if not _history.is_empty():
		_draft = _history.pop_back()
		_selected = ""
		_brush = ""
		_socket = ""
		_refresh()
		ui.deck.grab_focus()


func _show_category(index: int) -> void:
	_category = index
	_brush = ""
	_refresh_tools()


func _choose(id: String, direct: bool = true) -> void:
	_brush = id
	_turns = 0
	if not PartCatalog.PARTS[id].has("plug"):
		_selected = ""
		_socket = ""
	elif direct and _selected != "" and _sockets(_selected).size() > 0:
		_attach(_selected)
		return
	_refresh_tools()
	ui.deck.grab_focus()


func _select(id: String) -> void:
	_selected = id
	_socket = ""
	_brush = ""
	if id != "":
		_group = _draft.part(id).group
	_refresh_tools()
	ui.deck.grab_focus()


func _pick(cell: Vector2i, hit: String, remove: bool) -> void:
	var id: String = hit if hit != "" else _draft.part_at(cell).get("id", "")
	if remove:
		if id != "":
			_delete(id)
		return
	if _brush == "":
		_select(id)
	elif PartCatalog.PARTS[_brush].has("plug"):
		_attach(_selected if hit == "" and not _sockets(_selected).is_empty() else id)
	else:
		var next := _draft.copy()
		var placed := next.place(_brush, cell, _turns, _group)
		_commit_fit(next, placed)


func _commit_fit(next: RobotBlueprint, select_id: String) -> void:
	var report := BlueprintValidator.check(next, not unrestricted_sandbox)
	if not report.fit_errors.is_empty():
		_refresh_tools()
		_notify(report.fit_errors[0], true)
		return
	_apply(next, select_id)


func _sockets(id: String) -> Dictionary:
	if id == "":
		return {}
	return PartCatalog.PARTS[_draft.part(id).definition].get("sockets", {})


func _choose_socket(index: int) -> void:
	var socket: String = _sockets(_selected).keys()[index]
	var child := _draft.occupant(_selected, socket)
	if not child.is_empty():
		_select(child.id)
		return
	_socket = socket
	_parts()
	_show_category(3)
	_notify(L10n.t("Choose a compatible tool for the %s socket from Parts.") % L10n.t(socket))


func _inspect_parent() -> void:
	_select(_draft.part(_selected).parent)


func _attach(host: String) -> void:
	var sockets := _sockets(host)
	if sockets.is_empty():
		_notify(L10n.t("Pick an arm base, fork or post first."), true)
		return
	var target := _socket if _selected == host else ""
	if target == "":
		for key in sockets:
			if _draft.occupant(host, key).is_empty():
				target = key
				break
	if target == "":
		_refresh_tools()
		_notify(L10n.t("All sockets occupied. Select a mounted part to remove it."), true)
		return
	var next := _draft.copy()
	var id := next.attach(_brush, host, target, _group)
	_commit_fit(next, id if PartCatalog.PARTS[_brush].has("sockets") else host)


func _rotate() -> void:
	if _brush != "":
		if not PartCatalog.PARTS[_brush].has("plug"):
			_turns = (_turns + 1) % 4
			_refresh_tools()
	elif _selected != "" and _draft.part(_selected).parent == "":
		var next := _draft.copy()
		var entry := next.part(_selected)
		entry.turns = (entry.turns + 1) % 4
		_commit_fit(next, _selected)


func _trigger() -> void:
	if _selected != "" and _brush == "":
		var next := _draft.copy()
		var entry := next.part(_selected)
		entry.group = 3 - entry.group
		_group = entry.group
		_apply(next, _selected)
	else:
		_group = 3 - _group
		_refresh_tools()


func _remove() -> void:
	if _selected != "":
		_delete(_selected)
	elif _brush == "":
		var entry := _draft.part_at(ui.deck.cursor)
		if not entry.is_empty():
			_delete(entry.id)


func _delete(id: String) -> void:
	var next := _draft.copy()
	var host: String = next.part(id).parent
	next.remove(id)
	_apply(next, host)


func _refresh() -> void:
	_report = RobotAssembly.preview(_draft, not unrestricted_sandbox)
	var spec: RobotSpec = _report.spec
	ui.deck.show_robot(spec)
	ui.title.text = _draft.display_name
	ui.undo.disabled = _history.is_empty()
	ui.division.select(PartCatalog.CAPS_KG.keys().find(_draft.division))
	ui.mass_bar.visible = not unrestricted_sandbox
	if unrestricted_sandbox:
		ui.mass.text = L10n.t("%s  /  No cap") % PartCatalog.weight_text(_report.mass_kg)
	else:
		ui.mass.text = "%s / %s" % [PartCatalog.weight_text(_report.mass_kg), PartCatalog.weight_text(_report.cap_kg)]
		ui.meter(ui.mass_bar, _report.mass_kg, _report.cap_kg)
	ui.power.text = "%d / %d W" % [_report.draw_w, _report.supply_w]
	ui.meter(ui.power_bar, _report.draw_w, _report.supply_w)
	ui.runtime.text = "%d s  ·  %d Wh" % [int(_report.endurance_s), _report.capacity_wh]
	ui.price.text = "$%d" % _report.cost
	var com := spec.center_of_mass
	ui.offset.text = "%.1f %s  /  %.1f %s cm" % [absf(com.x * 100), L10n.t("L") if com.x < 0 else L10n.t("R"), absf(com.z * 100), L10n.t("F") if com.z < 0 else L10n.t("B")]
	ui.offset.tooltip_text = L10n.t("Center of mass: left/right, front/back from the middle of the hull")
	ui.drive.text = "%.1f m/s  ·  %.1f m/s²" % [spec.top_speed, spec.acceleration]
	ui.steering.text = "%.2f rad/s" % spec.turn_rate
	ui.clearance.text = L10n.t("Fit OK") if _report.fit_errors.is_empty() else L10n.t("Check fit")
	var ready: bool = _report.errors.is_empty()
	ui.state.text = L10n.t("✓  READY") if ready else L10n.t("!  CHECK BUILD")
	ui.state.add_theme_color_override("font_color", WorkshopView.MINT if ready else WorkshopView.BAD)
	ui.state.tooltip_text = "\n".join(_report.errors)
	ui.test.disabled = not ready
	ui.save.disabled = not ready
	ui.trial.disabled = not ready
	if ui.config.visible:
		ui.config.refresh(_draft, brands)
	_refresh_tools()


func _refresh_tools() -> void:
	for i in ui.categories.size():
		ui.categories[i].set_pressed_no_signal(i == _category)
	for id in ui.palette:
		ui.palette[id].visible = id in WorkshopView.GROUPS.values()[_category]
		ui.palette[id].set_pressed_no_signal(id == _brush)
		var part_def: Dictionary = PartCatalog.PARTS[id]
		ui.palette[id].tooltip_text = _description(part_def)
	var placing := _brush != ""
	var payload: bool = placing and PartCatalog.PARTS[_brush].has("plug")
	ui.brush.text = L10n.t("Select a part")
	ui.info.text = L10n.t("Pick a component above or inspect one on the deck. The crosshair marks balance.")
	if placing:
		var def: Dictionary = PartCatalog.PARTS[_brush]
		ui.brush.text = "%s  /  %s" % [L10n.t(def.label), L10n.t("Socket") if payload else "%d°" % (_turns * 90)]
		ui.info.text = _description(def)
	var entry := _draft.part(_selected)
	var sockets := _sockets(_selected)
	ui.parent.visible = not entry.is_empty() and entry.parent != ""
	ui.remove.disabled = entry.is_empty()
	ui.rotate.disabled = payload or (not placing and (entry.is_empty() or entry.parent != ""))
	ui.trigger.text = "G%d  [%s]" % [_group if placing or entry.is_empty() else entry.group, Bindings.hint("group")]
	ui.trigger.tooltip_text = L10n.t("Switch trigger group 1 / 2")
	ui.selected.text = L10n.t("No selection")
	ui.details.text = L10n.t("Inspect a part to change its rotation, trigger or attachments.")
	if not entry.is_empty():
		var def: Dictionary = PartCatalog.PARTS[entry.definition]
		ui.selected.text = "%s   /   %s" % [L10n.t(def.label), entry.id]
		ui.details.text = "%s  ·  %s\n%s" % [L10n.t(def.function.capitalize()), L10n.t(entry.socket) if entry.parent != "" else "%d°" % (entry.turns * 90), _description(def, _draft.tuning.get(entry.id, {}))]
	for i in ui.sockets.size():
		ui.sockets[i].visible = i < sockets.size()
		if i < sockets.size():
			var socket: String = sockets.keys()[i]
			var child := _draft.occupant(_selected, socket)
			var label := L10n.t("+ Fit tool") if child.is_empty() else "%s   G%d" % [L10n.t(PartCatalog.PARTS[child.definition].label), child.group]
			ui.sockets[i].text = "%s%s   /   %s" % ["› " if socket == _socket else "", L10n.t(socket.capitalize()), label]
	_preview(ui.deck.cursor)
	if _report.errors.is_empty():
		_notify(L10n.t("%d parts connected. Test runs do not spend funds or wear parts.") % _draft.parts.size())
	else:
		_notify(_report.errors[0], true)


func _description(def: Dictionary, tuning: Dictionary = {}) -> String:
	var kg: float = _report.cap_kg * def.weight / 1000.0
	var watts: int = def.get("supply", 0) - def.get("watts", 0)
	var hint: String = L10n.t(def.get("hint", ""))
	if def.function == "drive":
		var motor := PartCatalog.motor(def, tuning)
		watts = -motor.watts
		hint = "%.0f N  ·  %.1f m/s  ·  %d:1  ·  %s" % [motor.thrust, motor.speed, PartCatalog.GEARS[tuning.get("gear", "stock")].ratio, L10n.t(tuning.get("tyre", "stock"))]
	elif def.has("mm"):
		hint = "%s  ·  %d mm" % [L10n.t(def.material.capitalize()), def.mm]
	return L10n.t("%s  ·  $%d  ·  %+d W\n%d armor  ·  %.2f m high") % [PartCatalog.weight_text(kg), def.cost, watts, def.armor, def.height if def.has("height") else def.size.y] \
		+ ("\n" + hint if hint else "")


func _preview(cell: Vector2i) -> void:
	ui.position.text = "%s%d" % [String.chr(65 + cell.x), cell.y + 1]
	var footprint := Vector2i.ZERO
	var reason := ""
	if _brush == "":
		ui.hint.text = L10n.t("Click to inspect  ·  Select a part from the rack to fit it")
	elif PartCatalog.PARTS[_brush].has("plug"):
		ui.hint.text = L10n.t("Choose an edge-facing arm base") if PartCatalog.PARTS[_brush].plug in ["striker", "jaw"] else L10n.t("Click a base, fork or post to attach %s") % L10n.t(PartCatalog.PARTS[_brush].label)
	else:
		footprint = PartCatalog.footprint(_brush, _turns)
		var next := _draft.copy()
		next.place(_brush, cell, _turns, _group)
		var errors: PackedStringArray = BlueprintValidator.check(next, not unrestricted_sandbox).fit_errors
		if not errors.is_empty():
			reason = errors[0]
		ui.hint.text = reason if reason != "" else L10n.t("Click to fit  ·  %s rotates clockwise  ·  %s cancels") % [Bindings.hint("rotate"), Bindings.hint("cancel")]
	ui.hint.add_theme_color_override("font_color", WorkshopView.BAD if reason != "" else WorkshopView.TEXT)
	ui.deck.highlight(_selected, footprint, reason == "")


func _notify(value: String, error: bool = false) -> void:
	ui.message.text = value
	ui.message.tooltip_text = value
	ui.message.add_theme_color_override("font_color", WorkshopView.BAD if error else WorkshopView.TEXT)
