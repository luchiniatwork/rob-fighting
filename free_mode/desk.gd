class_name FreeDesk
extends ColorRect
## Shared menu chrome. Keep the working area within the 1280 x 720 logical
## minimum; expand the outer rails instead of stretching text on wide screens.
const Ink := preload("res://workshop/workshop_view.gd")
var body: HBoxContainer
var back: Callable
var footer: Label
var back_hint: Label


func build(section: String, go_back := Callable()) -> void:
	back = go_back
	color = Ink.BG
	theme = Ink.make_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var layout := VBoxContainer.new()
	center.add_child(layout)
	layout.custom_minimum_size = Vector2(1160, 638)
	layout.add_theme_constant_override("separation", 16)
	var head := HBoxContainer.new()
	layout.add_child(head)
	head.add_theme_constant_override("separation", 18)
	Ink.logo(head)
	label(head, "ROB FIGHTING", Ink.TEXT, 30)
	label(head, " / ", Ink.LINE, 30)
	label(head, section.to_upper(), Ink.MINT, 20).size_flags_horizontal = SIZE_EXPAND_FILL
	if back.is_valid():
		action(head, "Back", L10n.t("‹   Back"), back)
	else:
		label(head, L10n.t("DESKTOP     /     LOCAL PLAY"), Ink.MUTED, 15)
	_rule(layout)
	body = HBoxContainer.new()
	body.add_theme_constant_override("separation", 18)
	body.size_flags_vertical = SIZE_EXPAND_FILL
	layout.add_child(body)
	_rule(layout)
	var bottom := HBoxContainer.new()
	layout.add_child(bottom)
	footer = label(bottom, L10n.t("Arrows / D-pad   Move       %s   Select") % [Bindings.hint("accept")], Ink.MUTED, 16)
	footer.size_flags_horizontal = SIZE_EXPAND_FILL
	back_hint = label(bottom, L10n.t("%s   Back") % [Bindings.hint("cancel")] if back.is_valid() else L10n.t("PIT SCHOOL     /     START HERE TO LEARN"), Ink.MUTED, 16)


func _rule(parent: Control) -> void:
	var line := ColorRect.new()
	line.color = Ink.LINE
	line.custom_minimum_size.y = 2
	parent.add_child(line)


func column(width := 0) -> VBoxContainer:
	var box := PanelContainer.new()
	body.add_child(box)
	box.add_theme_stylebox_override("panel", Ink._box(Ink.PANEL, Ink.LINE, 22))
	if width > 0:
		box.custom_minimum_size.x = width
	else:
		box.size_flags_horizontal = SIZE_EXPAND_FILL
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 11)
	box.add_child(stack)
	return stack


func label(parent: Control, value: String, ink := Ink.TEXT, font_size := 18) -> Label:
	var line := Label.new()
	line.text = value
	line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	line.add_theme_color_override("font_color", ink)
	line.add_theme_font_size_override("font_size", font_size)
	parent.add_child(line)
	return line


func note(parent: Control, value: String) -> Label:
	var line := label(parent, value, Ink.MUTED, 17)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return line


func space(parent: Control) -> void:
	var spacer := Control.new()
	spacer.size_flags_vertical = SIZE_EXPAND_FILL
	parent.add_child(spacer)


func action(parent: Control, id: String, title: String, callback: Callable, primary := false) -> Button:
	var button := Button.new()
	button.name = id
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.text = title
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size.y = 46
	button.add_theme_font_size_override("font_size", 19)
	button.pressed.connect(callback)
	parent.add_child(button)
	if primary:
		button.add_theme_stylebox_override("normal", Ink._box(Ink.AMBER, Ink.AMBER))
		button.add_theme_stylebox_override("hover", Ink._box(Color("ffda9a"), Ink.TEXT))
		var focus := Ink._box(Ink.BG, Ink.TEXT, 0)
		focus.draw_center = false
		focus.set_border_width_all(2)
		focus.set_expand_margin_all(3)
		button.add_theme_stylebox_override("focus", focus)
		button.add_theme_color_override("font_color", Ink.BG)
		button.add_theme_color_override("font_focus_color", Ink.BG)
		button.add_theme_color_override("font_hover_color", Ink.BG)
	return button


func option(parent: Control, id: String, choices: Array, index: int, change: Callable) -> OptionButton:
	var selector := OptionButton.new()
	selector.name = id
	selector.fit_to_longest_item = false
	selector.clip_text = true
	selector.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	selector.custom_minimum_size.y = 42
	selector.add_theme_font_size_override("font_size", 17)
	for choice in choices:
		selector.add_item(choice)
	selector.select(index)
	selector.item_selected.connect(change)
	parent.add_child(selector)
	return selector


func picker(parent: Control, library: FreeLibrary, id: String, current: String, allow_heavy: bool,
		paint: Color, changed: Callable) -> OptionButton:
	var ids := library.designs.keys()
	var names: Array[String] = []
	for key in ids:
		names.append(library.label(key))
	var view := RobotShowcase.new()
	var stats := Label.new()
	var tools := Label.new()
	var update := func(index: int) -> void:
		var key: String = ids[index]
		var draft := library.copy(key, true)
		var report := RobotAssembly.preview(draft, false)
		view.display(report.spec, paint)
		stats.text = L10n.t("%s   /   %s   /   %d parts") % [L10n.t(draft.division.capitalize()),
			PartCatalog.weight_text(report.mass_kg), draft.parts.size()]
		var arsenal := PackedStringArray()
		for part in report.records:
			if part.weapon != "":
				arsenal.append(L10n.t(PartCatalog.PARTS[part.definition].label))
		tools.text = "  ·  ".join(arsenal)
		tools.tooltip_text = tools.text
		changed.call(key)
	var selector := option(parent, id, names, ids.find(current), update)
	for i in ids.size():
		if not allow_heavy and not library.can_enter(ids[i]):
			selector.set_item_disabled(i, true)
	parent.add_child(view)
	for line in [stats, tools]:
		parent.add_child(line)
		line.add_theme_color_override("font_color", Ink.TEXT if line == stats else Ink.MUTED)
		line.add_theme_font_size_override("font_size", 16)
		line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	update.call(selector.selected)
	return selector


func model(parent: Control, spec: RobotSpec, paint := RobotVisuals.DEFAULT_PAINT) -> RobotShowcase:
	var view := RobotShowcase.new()
	parent.add_child(view)
	view.display(spec, paint)
	return view
