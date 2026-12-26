class_name FightHud
extends CanvasLayer

const INK := Color("101a28")
const MUTED := Color("bfd0e1")
const HOT := Color("ffcb66")
const TEAM := [Color("55eeff"), Color("ff995a")]

var _local := false
var _tools: Array[String] = []
var _title: Array[Label] = []
var _tool: Array[Label] = []
var _timer: Label
var _mode: Label
var _drive: Label
var _actions: Label
var _veil: ColorRect
var _headline: Label
var _details: Label


func _ready() -> void:
	var screen := Control.new()
	add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_header(screen)
	_footer(screen)
	_result_card(screen)


func _header(screen: Control) -> void:
	var bar := _panel(screen, INK, 0, 82)
	for slot in 2:
		var group := Control.new()
		bar.add_child(group)
		group.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE if not slot else Control.PRESET_RIGHT_WIDE)
		group.offset_left = -475 if slot else 0
		group.offset_right = 0 if slot else 475
		var side := HORIZONTAL_ALIGNMENT_RIGHT if slot else HORIZONTAL_ALIGNMENT_LEFT
		var accent := _panel(group, TEAM[slot], 16, 50)
		accent.anchor_right = 0
		accent.offset_left = 449 if slot else 20
		accent.offset_right = accent.offset_left + 6
		_title.append(_line(group, 7, 36, 26, TEAM[slot], side))
		_tool.append(_line(group, 42, 26, 17, MUTED, side))
		var rail := _panel(group, TEAM[slot], 80, 3)
		rail.offset_left = 72 if slot else 0
		rail.offset_right = 0 if slot else -72
	_timer = _line(bar, 1, 53, 40, Color.WHITE)
	_mode = _line(bar, 51, 23, 15, HOT)


func _footer(screen: Control) -> void:
	var bar := _panel(screen, INK, -75, 75, true)
	_drive = _line(bar, 7, 30, 18, Color.WHITE)
	_actions = _line(bar, 38, 27, 16, MUTED)


func _result_card(screen: Control) -> void:
	_veil = _panel(screen, Color(0.02, 0.04, 0.08, 0.55), 0, 0)
	_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var card := ColorRect.new()
	_veil.add_child(card)
	card.color = INK
	card.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	card.offset_left = -330
	card.offset_right = 330
	card.offset_top = -148
	card.offset_bottom = 148
	_panel(card, HOT, 0, 4)
	_line(card, 19, 28, 17, HOT).text = "B O U T    /    R E S U L T"
	_headline = _line(card, 50, 50, 33, Color.WHITE)
	_details = _line(card, 104, 113, 19, MUTED)
	_line(card, 239, 35, 17, Color.WHITE).text = "R   Rematch      /      TAB   Change mode      /      ESC   Exit"


func _panel(parent: Control, color: Color, y: int, height: int, bottom := false) -> ColorRect:
	var box := ColorRect.new()
	parent.add_child(box)
	box.color = color
	box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE if bottom else Control.PRESET_TOP_WIDE)
	box.offset_top = y
	box.offset_bottom = y + height
	return box


func _line(parent: Control, y: int, height: int, font_size: int, color: Color,
		align := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var label := Label.new()
	parent.add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	label.offset_top = y
	label.offset_bottom = y + height
	label.offset_left = 41
	label.offset_right = -41
	label.horizontal_alignment = align
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", font_size)
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return label


func begin(specs: Array[RobotSpec], local: bool) -> void:
	_local = local
	_veil.hide()
	_headline.add_theme_color_override("font_color", Color.WHITE)
	_mode.text = "LOCAL  VS" if local else "PLAYER  VS  AI"
	_tools.clear()
	for slot in 2:
		var key := "ENTER" if slot else "SPACE"
		match specs[slot].weapon:
			&"flipper": _tools.append(key + "  Flip")
			&"wedge": _tools.append("Wedge passive")
			_: _tools.append("Drive test")
		var name_tag := "P1" if not slot else ("P2" if local else "CPU")
		_title[slot].text = "%s   /   %s" % [name_tag, specs[slot].display_name.to_upper()]


func legend(pads: Array[int], steady: bool) -> void:
	var connected := pads.count(-1) < pads.size()
	var instructions := "P1   WASD  Drive    %s    F  Brake" % _tools[0]
	if _local:
		instructions += "       /       P2   Arrows  Drive    %s    M  Brake" % _tools[1]
	if connected:
		var assignment := "P1 + P2" if pads[0] >= 0 and pads[1] >= 0 else ("P1" if pads[0] >= 0 else "P2")
		instructions += "     /     %s  Pad: stick · A tool · B brake" % assignment
	_drive.text = instructions
	var toggle := "Play vs AI" if _local else "Local versus"
	var view := "Follow camera" if steady else "Steady camera"
	if connected:
		_actions.text = "TAB / Back   %s         R / Start   Restart         V   %s         ESC / Y   Exit" % [toggle, view]
	else:
		_actions.text = "TAB   %s            R   Restart            V   %s            ESC   Exit" % [toggle, view]


func refresh(seconds: float, fighters: Array[Fighter], counts: Array[float]) -> void:
	var remaining := ceili(seconds)
	_timer.text = "%d:%02d" % [remaining / 60, remaining % 60]
	for slot in 2:
		var body := fighters[slot]
		var text := "WEDGE   /   Passive"
		if body.spec.weapon == &"flipper":
			text = "FLIPPER   /   Ready" if body.reloading <= 0 else "FLIPPER   /   %.1f s" % body.reloading
		elif body.spec.weapon != &"wedge":
			text = body.spec.weapon.to_upper() + "   /   Drive test only"
		var counting := counts[slot] >= 0.35
		if counting:
			text = "COUNT OUT   /   %d s" % ceili(CombatMatch.COUNT - counts[slot])
			if body.spec.weapon == &"flipper" and body.reloading <= 0:
				text += "   ·   Tool to self-right"
		_tool[slot].text = text
		var color: Color = HOT if counting else MUTED
		if _tool[slot].get_theme_color("font_color") != color:
			_tool[slot].add_theme_color_override("font_color", color)


func show_result(report: Dictionary) -> void:
	_veil.show()
	if report.winner < 0:
		_headline.text = "DOUBLE KNOCKOUT"
		_details.text = "Both robots were counted out. Draw."
		return
	var slot: int = report.winner
	_headline.text = _title[slot].text + "   WINS"
	_headline.add_theme_color_override("font_color", TEAM[slot])
	_details.text = "Knockout   /   No controlled mobility for 10 seconds"
	if report.method == "decision":
		var votes := 0
		var lines := PackedStringArray()
		for ballot: Dictionary in report.ballots:
			votes += int(ballot.vote == slot)
			lines.append("%s   /   %s   ·   %s" % [ballot.judge, _title[ballot.vote].text.get_slice(" ", 0), ballot.reason])
		_details.text = "Time   /   Decision   %d – %d\n" % [votes, 3 - votes] + "\n".join(lines)
