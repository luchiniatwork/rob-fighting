class_name WorkshopView
extends RefCounted
## Layout and theme for the workbench. Controls stay in the normal Tab order.

const BG := Color("0c131d")
const PANEL := Color("172231")
const WELL := Color("101a27")
const LINE := Color("324457")
const TEXT := Color("edf4f7")
const MUTED := Color("adc0d1")
const MINT := Color("62e8cf")
const AMBER := Color("ffbd67")
const BAD := Color("ff827a")
const GROUPS := {
	"Chassis": ["core", "rail", "brace", "spar", "fin"],
	"Power": ["pack", "cell", "pulse"],
	"Weapons": ["wedge", "flipper", "horizontal", "vertical", "lifter"],
	"Sockets": ["mount", "port", "duplex", "fork", "saw", "flame", "hammer"],
	"Armor": ["skin", "plate", "composite", "bulkhead", "flex", "cage"],
	"Drive": ["drive", "sprint", "torque", "cleat", "flux", "eco"],
	"Panels": ["steel_light", "steel_heavy", "carbon_light", "carbon_heavy", "ceramic_light", "ceramic", "ceramic_heavy"],
	"Jaws": ["press", "pincer", "hook"],
}

var back: Button
var title: LineEdit
var preset: OptionButton
var slot: OptionButton
var save: Button
var load_build: Button
var test: Button
var setup: Button
var paint: Button
var trial: Button
var catalog: VBoxContainer
var config := SetupPanel.new()
var categories: Array[Button] = []
var palette: Dictionary[String, Button] = {}
var brush: Label
var info: Label
var inspect: Button
var undo: Button
var view_angle: Button
var balance: Button
var position: Label
var deck := WorkshopDeck.new()
var hint: Label
var division: OptionButton
var mass: Label
var mass_bar: ProgressBar
var power: Label
var power_bar: ProgressBar
var runtime: Label
var price: Label
var offset: Label
var drive: Label
var steering: Label
var clearance: Label
var selected: Label
var details: Label
var sockets: Array[Button] = []
var parent: Button
var rotate: Button
var trigger: Button
var remove: Button
var state: Label
var message: Label


func build(root: Control, unrestricted := false) -> void:
	root.theme = make_theme()
	var background := ColorRect.new()
	background.color = BG
	root.add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var content := _vbox(root, 12)
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.offset_left = 16
	content.offset_right = -16
	content.offset_top = 14
	content.offset_bottom = -14
	_header(content, unrestricted)
	var main := _row(content, 12)
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var left := _panel(main, 254)
	catalog = _vbox(left, 4)
	catalog.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_catalog(catalog)
	left.add_child(config)
	config.size_flags_vertical = Control.SIZE_EXPAND_FILL
	config.build(self)
	var bench := _vbox(main, 6)
	bench.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_workbench(bench)
	_report(_panel(main, 300))
	var status := _row(content, 18)
	status.custom_minimum_size.y = 36
	state = _label(status, "", MINT, 15)
	message = _label(status, "", TEXT, 15)
	message.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	message.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_label(status, L10n.t("%s   Cancel / Back") % [Bindings.hint("cancel")], MUTED, 14)


func _header(content: VBoxContainer, unrestricted: bool) -> void:
	var header := _row(content, 8)
	header.custom_minimum_size.y = 44
	back = _button(header, L10n.t("‹  Back"))
	_label(header, L10n.t("  NO CAP  ") if unrestricted else L10n.t("  WORKSHOP  "), AMBER, 22)
	title = Bindings.text_field()
	title.placeholder_text = L10n.t("Robot name")
	title.tooltip_text = L10n.t("Name this design (up to 28 characters)")
	title.max_length = 28
	title.custom_minimum_size.x = 158
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	preset = _option(header)
	preset.add_item(L10n.t("New build…"))
	for id in RobotBlueprint.PRESETS:
		preset.add_item(L10n.t("New / ") + L10n.t(id.capitalize()))
	preset.add_item(L10n.t("Empty deck"))
	_label(header, "   /   ", LINE, 20)
	slot = _option(header)
	slot.custom_minimum_size.x = 156
	slot.fit_to_longest_item = false
	for i in BlueprintStore.SLOT_COUNT:
		slot.add_item(L10n.t("Slot %d") % (i + 1))
	save = _button(header, L10n.t("Save"))
	load_build = _button(header, L10n.t("Load"))
	test = _button(header, L10n.t("   Test arena   ›   "))
	test.add_theme_stylebox_override("normal", _box(AMBER, AMBER))
	test.add_theme_stylebox_override("hover", _box(Color("ffe1ad"), TEXT))
	test.add_theme_color_override("font_color", BG)
	test.add_theme_color_override("font_hover_color", BG)
	test.add_theme_color_override("font_focus_color", BG)
	var outline := _box(BG, TEXT, 0)
	outline.draw_center = false
	outline.set_border_width_all(2)
	outline.set_expand_margin_all(3)
	test.add_theme_stylebox_override("focus", outline)


func _catalog(left: VBoxContainer) -> void:
	_label(left, L10n.t("01    /    PARTS"), MINT, 16)
	var tabs := GridContainer.new()
	tabs.columns = 2
	left.add_child(tabs)
	for category in GROUPS:
		var tab := _button(tabs, L10n.t(category))
		tab.toggle_mode = true
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		categories.append(tab)
	var items := _vbox(left, 3)
	for group in GROUPS.values():
		for id in group:
			var def: Dictionary = PartCatalog.PARTS[id]
			var item := _button(items, L10n.t(def.label))
			item.custom_minimum_size.y = 30
			item.alignment = HORIZONTAL_ALIGNMENT_LEFT
			item.toggle_mode = true
			var dimensions := (L10n.t("PIVOT") if def.plug == "striker" else L10n.t(str(def.plug).to_upper())) if def.has("plug") else "%d × %d" % [def.cells.x, def.cells.y]
			var tag := _label(item, dimensions, MUTED, 13)
			tag.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
			tag.position.x -= 12
			tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
			palette[id] = item
	_space(left)
	brush = _label(left, "", AMBER, 16)
	info = _label(left, "", MUTED, 14)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.custom_minimum_size.y = 62
	inspect = _button(left, L10n.t("Select / inspect   [%s]") % [Bindings.hint("cancel")])


func _workbench(bench: VBoxContainer) -> void:
	var tools := _row(bench, 6)
	position = _label(tools, "", MINT, 15)
	position.custom_minimum_size.x = 42
	_label(tools, L10n.t("6 × 7    /    ▲ FRONT"), MUTED, 14)
	_space(tools)
	undo = _button(tools, L10n.t("Undo"))
	undo.tooltip_text = L10n.t("Undo the last edit, load or preset (%s)") % [Bindings.hint("undo")]
	balance = _button(tools, L10n.t("Balance"))
	balance.toggle_mode = true
	balance.button_pressed = true
	balance.tooltip_text = L10n.t("Show the center of mass on the deck")
	view_angle = _button(tools, L10n.t("View  [%s]") % [Bindings.hint("view")])
	var actions := _row(bench, 6)
	setup = _button(actions, L10n.t("Frame & drive  [%s]") % [Bindings.hint("frame")])
	paint = _button(actions, L10n.t("Paint  [%s]") % [Bindings.hint("paint")])
	trial = _button(actions, L10n.t("Road test  [%s]") % [Bindings.hint("trial")])
	trial.tooltip_text = L10n.t("Automatic turn, acceleration and wall-load endurance test")
	for action in [setup, paint, trial]:
		action.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	deck.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bench.add_child(deck)
	hint = _label(bench, "", TEXT, 15)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.custom_minimum_size.y = 26
	hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var keys := _label(bench, L10n.t("Arrows  Move   ·   %s  Fit   ·   %s/%s  Parts   ·   %s/%s  Menu/deck") % [Bindings.hint("accept"), Bindings.hint("prev_part"), Bindings.hint("next_part"), Bindings.hint("toolbar"), Bindings.hint("deck")], MUTED, 14)
	keys.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _report(right: VBoxContainer) -> void:
	var heading := _row(right)
	_label(heading, L10n.t("02    /    BUILD"), MINT, 16)
	_space(heading)
	division = _option(heading)
	for id in PartCatalog.CAPS_KG:
		division.add_item(L10n.t(id.capitalize()))
	mass = _stat(right, L10n.t("Mass"))
	mass_bar = _meter(right)
	power = _stat(right, L10n.t("Power"))
	power_bar = _meter(right)
	runtime = _stat(right, L10n.t("Full draw"))
	price = _stat(right, L10n.t("Parts value"))
	offset = _stat(right, L10n.t("Balance"))
	drive = _stat(right, L10n.t("Speed"))
	steering = _stat(right, L10n.t("Turn rate"))
	clearance = _stat(right, L10n.t("Clearance"))
	_space(right)
	var section := _row(right)
	_label(section, L10n.t("03    /    INSPECT"), MINT, 16)
	_space(section)
	parent = _button(section, L10n.t("↑ Parent"))
	selected = _label(right, "", AMBER, 17)
	details = _label(right, "", MUTED, 14)
	details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	details.custom_minimum_size.y = 44
	for i in 2:
		sockets.append(_button(right, ""))
	var actions := _row(right, 4)
	rotate = _button(actions, L10n.t("Turn  %s") % [Bindings.hint("rotate")])
	trigger = _button(actions, L10n.t("G1  %s") % [Bindings.hint("group")])
	remove = _button(actions, L10n.t("Remove  %s") % [Bindings.hint("remove")])
	for action in [rotate, trigger, remove]:
		action.size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _stat(root: VBoxContainer, label: String) -> Label:
	var row := _row(root)
	_label(row, label, MUTED)
	_space(row)
	return _label(row, "", TEXT)


func _meter(root: Control) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.custom_minimum_size.y = 6
	bar.show_percentage = false
	bar.max_value = 1.0
	bar.step = 0.001
	bar.add_theme_stylebox_override("background", _box(LINE, LINE, 0))
	root.add_child(bar)
	return bar


func meter(bar: ProgressBar, value: float, capacity: float) -> void:
	bar.value = value / maxf(capacity, 0.001)
	var color := BAD if value > capacity else (AMBER if bar.value > 0.90 else MINT)
	bar.add_theme_stylebox_override("fill", _box(color, color, 0))


func _panel(root: Control, width: int) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = width
	panel.add_theme_stylebox_override("panel", _box(PANEL, LINE, 14))
	root.add_child(panel)
	return _vbox(panel, 7)


func _vbox(root: Control, gap: int) -> VBoxContainer:
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", gap)
	root.add_child(vbox)
	return vbox


func _row(root: Control, gap: int = 5) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", gap)
	root.add_child(row)
	return row


func _space(root: Control) -> void:
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(spacer)


func _label(root: Control, value: String, color: Color, font_size: int = 15) -> Label:
	var label := Label.new()
	label.text = value
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", font_size)
	root.add_child(label)
	return label


func _button(root: Control, value: String) -> Button:
	var button := Button.new()
	button.text = value
	button.custom_minimum_size.y = 33
	root.add_child(button)
	return button


func _option(root: Control) -> OptionButton:
	var option := OptionButton.new()
	option.custom_minimum_size.y = 33
	root.add_child(option)
	return option


static func logo(root: Control) -> void:
	var badge := Control.new()
	badge.custom_minimum_size = Vector2(58, 38)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	root.add_child(badge)
	badge.draw.connect(func() -> void:
		for i in 3:
			var points := PackedVector2Array()
			for point in [Vector2(1, 34), Vector2(12, 4), Vector2(24, 4), Vector2(13, 34)]:
				points.append(point + Vector2(i * 16, 0))
			badge.draw_colored_polygon(points, MINT if i < 2 else AMBER))


static func make_theme() -> Theme:
	var theme := Theme.new()
	theme.default_font_size = 15
	var focus := _box(BG, TEXT)
	focus.draw_center = false
	focus.set_border_width_all(2)
	for type in ["Button", "OptionButton", "LineEdit"]:
		theme.set_stylebox("normal", type, _box(WELL, LINE))
		theme.set_stylebox("disabled", type, _box(PANEL, LINE))
		theme.set_stylebox("hover", type, _box(LINE, MUTED))
		theme.set_stylebox("pressed", type, _box(Color("15423f"), MINT))
		theme.set_stylebox("hover_pressed", type, _box(Color("205450"), MINT))
		theme.set_stylebox("focus", type, focus)
		theme.set_color("font_color", type, TEXT)
		theme.set_color("font_pressed_color", type, MINT)
		theme.set_color("font_disabled_color", type, Color("7a91a7"))
	return theme


static func _box(fill: Color, edge: Color, pad: int = 10) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(1)
	box.set_corner_radius_all(5)
	box.content_margin_left = pad
	box.content_margin_right = pad
	box.content_margin_top = mini(pad, 5) if pad < 14 else pad
	box.content_margin_bottom = box.content_margin_top
	return box
