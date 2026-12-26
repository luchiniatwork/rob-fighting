class_name CareerWidgets
extends Control
## Small industrial dashboard controls. Pages share the workshop palette,
## actual assembled 3D models and standard keyboard/controller focus traversal.
signal action(command: String, argument: String)

const BG := WorkshopView.BG
const PANEL := WorkshopView.PANEL
const WELL := WorkshopView.WELL
const LINE := WorkshopView.LINE
const TEXT := WorkshopView.TEXT
const MUTED := WorkshopView.MUTED
const MINT := WorkshopView.MINT
const AMBER := WorkshopView.AMBER
const BAD := WorkshopView.BAD
const FILL := Control.SIZE_EXPAND_FILL
var buttons: Dictionary[String, Button] = {}
var primary: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = BG
	add_child(bg)
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	theme = Theme.new()
	theme.default_font_size = 16
	var focus := box(BG, TEXT, 0)
	focus.draw_center = false
	focus.set_border_width_all(3)
	for type in ["Button", "LineEdit"]:
		theme.set_stylebox("focus", type, focus)
		theme.set_stylebox("normal", type, box(WELL, LINE, 9))
		theme.set_stylebox("hover", type, box(LINE, MUTED, 9))
		theme.set_stylebox("pressed", type, box(Color("15423f"), MINT, 9))
		theme.set_stylebox("disabled", type, box(WELL, WELL, 9))
		theme.set_color("font_color", type, TEXT)
		theme.set_color("font_disabled_color", type, MUTED)
		theme.set_color("font_pressed_color", type, MINT)


func box(fill: Color, edge: Color, pad: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	style.set_content_margin_all(pad)
	return style


func column(root: Control, gap := 10) -> VBoxContainer:
	var node := VBoxContainer.new()
	node.add_theme_constant_override("separation", gap)
	root.add_child(node)
	return node


func row(root: Control, gap := 12) -> HBoxContainer:
	var node := HBoxContainer.new()
	node.add_theme_constant_override("separation", gap)
	root.add_child(node)
	return node


func space(root: Control) -> void:
	var node := Control.new()
	node.size_flags_horizontal = FILL
	node.size_flags_vertical = FILL
	root.add_child(node)


func card(root: Control, ratio := 1.0, gap := 10) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", box(PANEL, LINE, 18))
	panel.size_flags_horizontal = FILL
	panel.size_flags_vertical = FILL
	panel.size_flags_stretch_ratio = ratio
	root.add_child(panel)
	return column(panel, gap)


func label(root: Control, value: String, color := TEXT, font := 16, wrap := false) -> Label:
	var node := Label.new()
	node.text = value
	node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	node.add_theme_font_size_override("font_size", font)
	node.add_theme_color_override("font_color", color)
	if wrap:
		node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(node)
	return node


func nameplate(root: Control, value: String, font := 28) -> Label:
	var node := label(root, value, TEXT, font)
	node.tooltip_text = value
	node.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	node.size_flags_horizontal = FILL
	return node


func stat(root: Control, key: String, value: String, color := TEXT) -> void:
	var line := row(root)
	label(line, key, MUTED)
	space(line)
	label(line, value, color)


func rule(root: Control, color := LINE) -> void:
	var node := ColorRect.new()
	node.custom_minimum_size.y = 2
	node.color = color
	root.add_child(node)


func logo(root: Control) -> void:
	var badge := Control.new()
	badge.custom_minimum_size = Vector2(58, 38)
	badge.size_flags_vertical = SIZE_SHRINK_CENTER
	root.add_child(badge)
	badge.draw.connect(func() -> void:
		for i in 3:
			var points := PackedVector2Array()
			for point in [Vector2(1, 34), Vector2(12, 4), Vector2(24, 4), Vector2(13, 34)]:
				points.append(point + Vector2(i * 16, 0))
			badge.draw_colored_polygon(points, MINT if i < 2 else AMBER))


func button(root: Control, value: String, command: String, argument := "", enabled := true, highlight := false) -> Button:
	var node := Button.new()
	node.text = value
	node.disabled = not enabled
	node.custom_minimum_size.y = 40
	node.mouse_default_cursor_shape = CURSOR_POINTING_HAND if enabled else CURSOR_ARROW
	if enabled and highlight:
		node.add_theme_stylebox_override("normal", box(AMBER, AMBER, 9))
		node.add_theme_stylebox_override("hover", box(Color("ffe1ad"), TEXT, 9))
		node.add_theme_color_override("font_color", BG)
		node.add_theme_color_override("font_focus_color", BG)
		node.add_theme_color_override("font_hover_color", BG)
		var outline := box(BG, TEXT, 0)
		outline.draw_center = false
		outline.set_border_width_all(2)
		outline.set_expand_margin_all(4)
		node.add_theme_stylebox_override("focus", outline)
		primary = node
	node.pressed.connect(action.emit.bind(command, argument))
	buttons[command + argument] = node
	root.add_child(node)
	return node


func preview(root: Control, draft: RobotBlueprint) -> void:
	var deck := WorkshopDeck.new()
	deck.size_flags_vertical = FILL
	deck.custom_minimum_size.y = 135
	root.add_child(deck)
	deck.focus_mode = FOCUS_NONE
	deck.mouse_filter = MOUSE_FILTER_IGNORE
	deck.show_robot(RobotAssembly.preview(draft).spec)
	deck.toggle_balance()
	deck.change_angle()


func pager(root: Control, page: int, total: int, count: int) -> void:
	if total <= count:
		return
	var line := row(root)
	var pages := ceili(float(total) / count)
	button(line, "‹  Prev", "index", str(page - 1), page > 0)
	space(line)
	label(line, "%02d   /   %02d" % [page + 1, pages], MUTED, 15)
	space(line)
	button(line, "Next  ›", "index", str(page + 1), page < pages - 1)
