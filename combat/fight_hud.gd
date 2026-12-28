class_name FightHud
extends CanvasLayer

const INK := Color("101a28")
const MUTED := Color("bfd0e1")
const HOT := Color("ffcb66")
const TEAM := [Color("55eeff"), Color("ff995a")]
const ROWS := 6

var markers := false
var _tags: Array[Label] = []
var _local := false
var _count_s := CombatMatch.COUNT
var _title: Array[Label] = []
var _energy: Array[Label] = []
var _tool: Array[Label] = []
var _last_tools: Array[String] = ["", ""]
var _alert: Array[Label] = []
var _until: Array[float] = [0.0, 0.0]
var _damage_text: Array[String] = ["", ""]
var _timer: Label
var _readings: Array[Label] = []
var _mode: Label
var _drive: Label
var _actions: Label
var _cue: Label
var _result_actions: Label
var _veil: ColorRect
var _headline: Label
var _details: Label
var _columns: Array[Label] = []
var _summary: Array[Label] = []
var _rows: Array[Array] = [[], []]
var _page := 0
var _paging: Label


func _ready() -> void:
	var screen := Control.new()
	add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for slot in 2:
		var tag := Label.new()
		tag.add_theme_stylebox_override("normal", WorkshopView._box(INK, TEAM[slot], 4))
		tag.add_theme_color_override("font_color", Color.WHITE)
		tag.add_theme_font_size_override("font_size", 18)
		tag.visible = markers
		screen.add_child(tag)
		_tags.append(tag)
	_header(screen)
	var bar := _panel(screen, INK, -75, 75, true)
	_drive = _line(bar, 7, 30, 18, Color.WHITE)
	_actions = _line(bar, 38, 27, 16, MUTED)
	_cue = _line(bar, 38, 27, 17, HOT)
	_result_card(screen)


func track(camera: Camera3D, fighters: Array[Fighter]) -> void:
	if not markers or _veil.visible:
		return
	for slot in 2:
		var body := fighters[slot]
		var lift := 1.00 if body.global_basis.y.y > 0.7 else 1.35
		var point := camera.unproject_position(body.global_position + camera.global_basis.y * lift)
		var tag := _tags[slot]
		tag.position = (point - Vector2(tag.size.x * 0.5, tag.size.y + 4)).round()
		tag.position.y = maxf(98, tag.position.y)
	if _tags[0].get_rect().intersects(_tags[1].get_rect()):
		_tags[0].position.x -= _tags[0].size.x * 0.5 + 3
		_tags[1].position.x += _tags[1].size.x * 0.5 + 3


func _header(screen: Control) -> void:
	var bar := _panel(screen, INK, 0, 94)
	for slot in 2:
		var group := Control.new()
		bar.add_child(group)
		group.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE if not slot else Control.PRESET_RIGHT_WIDE)
		group.offset_left = -548 if slot else 0
		group.offset_right = 0 if slot else 548
		var side := HORIZONTAL_ALIGNMENT_RIGHT if slot else HORIZONTAL_ALIGNMENT_LEFT
		var accent := _panel(group, TEAM[slot], 13, 63)
		accent.anchor_right = 0
		accent.offset_left = 522 if slot else 20
		accent.offset_right = accent.offset_left + 6
		_title.append(_line(group, 1, 29, 22, TEAM[slot], side))
		_energy.append(_line(group, 4, 25, 15, MUTED,
			HORIZONTAL_ALIGNMENT_LEFT if slot else HORIZONTAL_ALIGNMENT_RIGHT))
		if slot:
			_title[slot].offset_left += 156
		else:
			_title[slot].offset_right -= 156
		_tool.append(_line(group, 29, 40, 15, Color.WHITE, side))
		_tool[slot].add_theme_constant_override("line_spacing", 0)
		_alert.append(_line(group, 68, 22, 15, HOT, side))
		var rail := _panel(group, TEAM[slot], 92, 3)
		rail.offset_left = 72 if slot else 0
		rail.offset_right = 0 if slot else -72
	_timer = _line(bar, 6, 53, 40, Color.WHITE)
	_mode = _line(bar, 56, 23, 15, HOT)


func _result_card(screen: Control) -> void:
	_veil = _panel(screen, Color(0.02, 0.04, 0.08, 0.55), 0, 0)
	_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var card := ColorRect.new()
	_veil.add_child(card)
	card.color = INK
	card.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	card.offset_left = -478
	card.offset_right = 478
	card.offset_top = -250
	card.offset_bottom = 250
	_panel(card, HOT, 0, 4)
	_line(card, 12, 24, 16, HOT).text = L10n.t("B O U T    /    R E S U L T")
	_headline = _line(card, 34, 42, 30, Color.WHITE)
	_details = _line(card, 78, 110, 18, MUTED)
	_panel(card, Color("223345"), 196, 250)
	for slot in 2:
		var column := Control.new()
		card.add_child(column)
		column.position = Vector2(478 * slot, 0)
		column.size = Vector2(478, 500)
		_summary.append(_line(column, 203, 29, 17, TEAM[slot], HORIZONTAL_ALIGNMENT_LEFT))
		_columns.append(_line(column, 237, 175, 16, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT))
		_columns[slot].vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_paging = _line(card, 406, 29, 15, MUTED)
	_result_actions = _line(card, 452, 36, 17, Color.WHITE)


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


func _tag(slot: int) -> String:
	return "P1" if not slot else ("P2" if _local else "CPU")


func begin(specs: Array[RobotSpec], local: bool, count_s := CombatMatch.COUNT) -> void:
	_count_s = count_s
	_local = local
	_veil.hide()
	rival_cue("")
	_until.fill(0.0)
	_headline.add_theme_color_override("font_color", Color.WHITE)
	_mode.text = L10n.t("LOCAL  VS") if local else L10n.t("PLAYER  VS  AI")
	for slot in 2:
		_tags[slot].text = _tag(slot)
		_title[slot].text = "%s   /   %s" % [_tag(slot), specs[slot].display_name.to_upper()]


func show_trial(trial: DriveTrial) -> void:
	if _readings.is_empty():
		var board := PanelContainer.new()
		add_child(board)
		board.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
		board.offset_top = 110
		board.offset_left = -464
		board.offset_right = 464
		board.add_theme_stylebox_override("panel", WorkshopView._box(INK, MUTED, 12))
		var grid := GridContainer.new()
		grid.columns = 7
		grid.add_theme_constant_override("v_separation", 6)
		board.add_child(grid)
		for i in 28:
			var label := Label.new()
			grid.add_child(label)
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			label.add_theme_color_override("font_color", [MUTED, HOT, TEAM[0], Color.WHITE][i / 7])
			_readings.append(label)
		var titles := [L10n.t("ROAD TEST"), L10n.t("Launch m/s²"), L10n.t("Turn rad/s"), L10n.t("Thrust N"), L10n.t("Draw W"), L10n.t("Stall %"), L10n.t("Runtime s")]
		for i in titles.size():
			_readings[i].text = titles[i]
	_mode.text = L10n.t("ROAD TEST")
	_timer.text = "%d:%02d" % [int(trial.elapsed) / 60, int(trial.elapsed) % 60]
	_title[1].text = L10n.t("IDLE TARGET")
	_actions.text = L10n.t("Auto drive · Tools idle      ~  Projected from 2 s wall sample      %s  Repeat      %s  Workshop") % [Bindings.hint("restart"), Bindings.hint("leave")]
	_drive.text = L10n.t("Turning in place") if trial.turning else L10n.t("Reverse launch   /   Holding against the wall until the pack runs out")
	if trial.done:
		_drive.text = L10n.t("Pack empty   /   %.2f Wh used   ·   %.1f W run mean   ·   Table shows the 2 s wall sample") % [trial.measured.energy_wh, trial.measured.mean_w]
	var rows := [trial.predicted, trial.measured, trial.previous]
	for row in 3:
		var values: Dictionary = rows[row]
		var base := (row + 1) * 7
		_readings[base].text = [L10n.t("Predicted"), L10n.t("Measured"), L10n.t("Previous")][row]
		var fields := ["accel", "turn", "force", "watts", "stall_pct", "runtime"]
		for i in fields.size():
			var field: String = fields[i]
			var reading := "—"
			if values.has(field):
				reading = ("%.2f" if i < 2 else "%.1f") % values[field]
			elif field == "runtime" and values.has("projected"):
				reading = "~ %.1f" % values.projected
			_readings[base + 1 + i].text = reading


func objective(rule: CombatMatch.Objective, bank: Array[float]) -> void:
	_mode.text = L10n.t("FIRST BLOOD") if rule == CombatMatch.Objective.FIRST_DAMAGE else \
		L10n.t("KING   %.1f  :  %.1f  /  5s") % [bank[0], bank[1]]


func lesson_result(complete: bool) -> void:
	_headline.text = L10n.t("DRILL COMPLETE") if complete else L10n.t("DRILL ENDED   /   TRY AGAIN")
	_result_actions.text = L10n.t("%s   Reset      ·      %s   Pit school") % [Bindings.hint("restart"), Bindings.hint("leave")]


func lesson_mode() -> void:
	_mode.text = L10n.t("PIT SCHOOL")
	_tags[1].text = L10n.t("TARGET")
	_title[1].text = L10n.t("TARGET   /   SLIPSTREAM")


func legend(pads: Array[int], steady: bool, managed_round := false, recorded := false) -> void:
	var connected := pads.count(-1) < pads.size()
	var lanes := PackedStringArray()
	for slot in (2 if _local else 1):
		var prefix := "p%d_" % (slot + 1)
		var device := -1 if pads[slot] >= 0 else 0
		var movement := Bindings.drive(slot)
		if device == -1:
			movement += L10n.t(" / stick")
		lanes.append(L10n.t("P%d  %s  Drive   %s + %s  Tools   %s  Brake") % [slot + 1, movement,
			Bindings.hint(prefix + "primary", device), Bindings.hint(prefix + "secondary", device), Bindings.hint(prefix + "brake", device)])
	_drive.text = "     ·     ".join(lanes)
	_drive.add_theme_font_size_override("font_size", 16 if connected and _local else 18)
	var toggle := L10n.t("Play vs AI" if _local else "Local versus")
	var view := L10n.t("Follow camera" if steady else "Steady view / reduce motion")
	var playback := L10n.t("%s Replay   %s Highlights    ·    ") % [Bindings.hint("replay"), Bindings.hint("highlight")] if recorded else ""
	var leave := Bindings.hint("leave")
	var camera := Bindings.hint("camera")
	if managed_round:
		_actions.text = L10n.t("%s   %s          %s   Pause / exit") % [camera, view, leave]
		_result_actions.text = playback + L10n.t("%s   Continue") % leave
		return
	var restart := Bindings.hint("restart")
	var mode := Bindings.hint("mode")
	_result_actions.text = playback + L10n.t("%s Rematch    %s Mode    %s Exit") % [restart, mode, leave]
	_actions.text = L10n.t("%s   %s       %s   Restart       %s   %s       %s   Exit") % [mode, toggle, restart, camera, view, leave]


func rival_cue(text: String) -> void:
	_cue.text = text
	_actions.visible = text.is_empty()


func feedback(slot: int, target: Fighter, hit: CombatImpact, result: Dictionary) -> void:
	# A following glancing contact must not erase the break on the same tick.
	if result.broken.is_empty() and _until[slot] > 0.5 and L10n.t(" LOST") in _damage_text[slot]:
		return
	var text := L10n.t("Glancing") if hit.glancing else L10n.t("Direct")
	if hit.kind == "flame":
		text = L10n.t("Heat")
	else:
		text += " " + L10n.t(hit.kind)
	if not result.parts.is_empty():
		var damaged: String = result.broken.back() if not result.broken.is_empty() else result.parts.front()
		var part := target.condition.modules[damaged].data
		text += "   /   " + L10n.t(PartCatalog.PARTS[part.definition].label)
		if target.condition.modules[damaged].bent:
			text += L10n.t(" BENT")
		elif target.condition.modules[damaged].dented:
			text += L10n.t(" DENT")
		if not result.broken.is_empty():
			text = L10n.t(PartCatalog.PARTS[part.definition].label) + L10n.t(" LOST")
			if result.broken.size() > 1:
				text += "  +%d" % (result.broken.size() - 1)
	_damage_text[slot] = text
	_until[slot] = 1.5


func _status(body: Fighter) -> String:
	var labels := PackedStringArray()
	if not body.spec.has_layout() and body.spec.weapon == &"wedge":
		return L10n.t("WEDGE   /   Passive")
	if body.spec.weapon == &"flipper":
		var ramp := body.condition.ramp
		var ready := L10n.t("Ready")
		if ramp and not ramp.intact():
			ready = L10n.t("LOST")
		elif body.condition.power <= 0.0:
			ready = L10n.t("Offline")
		elif body.reloading > 0.0:
			ready = "%.1f s" % (body.reloading / body.flipper_strength())
		labels.append(L10n.t("%d  Flipper  %s") % [ramp.data.group if ramp else 1, ready])
	for item in body.condition.tools:
		var part := item.data
		if part.weapon == "flipper":
			continue
		if part.function == "arm":
			labels.append(L10n.t("%d  Arm") % part.group if item.intact() else L10n.t("Arm LOST"))
			continue
		var state := L10n.t("Passive")
		if not item.intact():
			state = L10n.t("LOST")
		elif body.condition.power <= 0.0 and part.weapon != "wedge":
			state = L10n.t("Offline")
		elif item.stalled:
			state = L10n.t("STALL")
		elif part.has("link"):
			state = L10n.t("Grip") if item.gripping else ("%d%%" % roundi(item.stroke * 100) if item.stroke else L10n.t("Hold"))
		elif part.weapon == "hammer":
			state = L10n.t("Strike") if item.firing else ("%.1fs" % item.cooldown if item.cooldown > 0 else L10n.t("Ready"))
		elif part.weapon == "lifter":
			state = L10n.t("%d%% up") % roundi(item.stroke * 100.0) if item.stroke > 0 else L10n.t("Hold to raise")
		elif part.weapon == "flame":
			state = L10n.t("%.1fs fuel") % item.fuel if item.fuel > 0 else L10n.t("Empty")
			if item.cooldown > 0.0 and item.fuel > 0.0:
				state = L10n.t("Cool %.1fs") % item.cooldown
		elif part.weapon != "wedge":
			state = "%d%%" % roundi(item.spin * 100.0)
		var name_tag := L10n.t("Wedge") if part.weapon == "wedge" else "%d  %s" % [part.group, L10n.t(part.weapon.capitalize())]
		labels.append("%s %s" % [name_tag, state])
	var distinct := PackedStringArray()
	for label in labels:
		var repeats := labels.count(label)
		var line := label if repeats == 1 else "%s ×%d" % [label, repeats]
		if line not in distinct:
			distinct.append(line)
	return "  ·  ".join(distinct)


func _show_tools(slot: int, status: String) -> void:
	if status == _last_tools[slot]:
		return
	_last_tools[slot] = status
	var label := _tool[slot]
	var font := label.get_theme_font("font")
	var size := label.get_theme_font_size("font_size")
	var lines := PackedStringArray()
	var line := ""
	# Wrap at tool boundaries, never between a trigger and its fuel or speed.
	for entry in status.split("  ·  "):
		var joined := entry if line.is_empty() else line + "  ·  " + entry
		if not line.is_empty() and font.get_string_size(joined, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > label.size.x:
			lines.append(line)
			line = entry
		else:
			line = joined
	lines.append(line)
	label.text = "\n".join(lines)


func refresh(seconds: float, fighters: Array[Fighter], counts: Array[float]) -> void:
	var remaining := ceili(seconds)
	_timer.text = "%d:%02d" % [remaining / 60, remaining % 60]
	for slot in 2:
		var body := fighters[slot]
		var state := body.condition
		if body.spec.has_layout():
			_energy[slot].text = "%.1f Wh  /  %d W" % [state.energy_wh, roundi(state.draw_w)]
		else:
			_energy[slot].text = ""
		_show_tools(slot, _status(body))
		_until[slot] -= get_physics_process_delta_time()
		var status := ""
		if not state.control:
			status = L10n.t("Control lost")
		elif state.power <= 0.0:
			status = L10n.t("Pack empty") if state.energy_wh <= 0 and state.capacity_wh > 0 else L10n.t("No power")
		elif not state.can_drive():
			status = L10n.t("Drive lost")
		elif counts[slot] >= 0.35 and body.spec.weapon == &"flipper" and (not state.ramp or state.ramp.intact()):
			status = L10n.t("Use flipper to self-right")
		elif counts[slot] >= 0.35:
			status = L10n.t("No traction")
		else:
			if _until[slot] > 0.0:
				status = _damage_text[slot]
			elif state.tools.any(func(item: RobotCondition.Module) -> bool: return item.stalled):
				status = L10n.t("Stall: release and back away")
			elif body.running_gear and body.running_gear.wheels.any(func(w: RobotCondition.Module) -> bool: return w.stalled):
				status = L10n.t("Drive stalled")
			elif state.power < 1.0:
				status = L10n.t("Power limited to ") + _output(state.power)
			if state.drive.x < 0.995 or state.drive.y < 0.995:
				if not status.is_empty():
					status += "    /    "
				status += L10n.t("Drive L %s  R %s") % [_output(state.drive.x), _output(state.drive.y)]
		if not state.can_drive() and _until[slot] > 0.0 and L10n.t(" LOST") in _damage_text[slot]:
			status += "   /   " + _damage_text[slot]
		if counts[slot] >= 0.35:
			status = L10n.t("COUNT OUT   %d s    /    %s") % [ceili(_count_s - counts[slot]), status]
		_alert[slot].text = status


func _output(value: float) -> String:
	return "%d%%" % maxi(1, roundi(value * 100)) if value > 0 else L10n.t("OUT")


func show_result(report: Dictionary) -> void:
	_veil.show()
	_damage(report)
	if report.winner < 0:
		_headline.text = L10n.t("DOUBLE KNOCKOUT")
		_details.text = L10n.t("Both robots out on the same tick (pit or count). Draw.")
		if report.method == "trade":
			_headline.text = L10n.t("FIRST BLOOD   /   DRAW")
			_details.text = L10n.t("Both robots dealt damage on the same tick.")
		return
	var slot: int = report.winner
	_headline.text = _title[slot].text + L10n.t("   WINS")
	_headline.add_theme_color_override("font_color", TEAM[slot])
	_details.text = L10n.t("Knockout   /   No controlled mobility for %d seconds") % _count_s
	if report.method == "pit_ko":
		_details.text = L10n.t("Pit knockout   /   %s fell below the deck") % _tag(1 - slot)
	elif report.method == "first_damage":
		_details.text = L10n.t("First blood   /   First damage to the rival")
	elif report.method == "king":
		_details.text = L10n.t("King   /   Five seconds in sole control of the ring")
	elif report.method == "decision":
		var votes := 0
		var lines := PackedStringArray()
		for ballot: Dictionary in report.ballots:
			votes += int(ballot.vote == slot)
			lines.append("%s   /   %s   ·   %s" % [L10n.t(ballot.judge), _tag(ballot.vote), ballot.reason])
		var verdict := L10n.t("UNANIMOUS") if votes == 3 else L10n.t("SPLIT")
		_details.text = L10n.t("%s   /   Decision   %d – %d\n") % [verdict, votes, 3 - votes] + "\n".join(lines)


func _damage(report: Dictionary) -> void:
	for slot in 2:
		_rows[slot].clear()
		var lost := 0
		for id in report.damage[slot]:
			var part: Dictionary = report.damage[slot][id]
			if part.damage <= 0.0 and not part.lost:
				continue
			var label: String = L10n.t(PartCatalog.PARTS[part.definition].label)
			var state := L10n.t("%d%% hit") % ceili(100.0 * part.damage / part.armor)
			var cause: String = L10n.t(part.last_hit)
			if part.lost:
				lost += 1
				state = L10n.t("LOST")
				if part.disabled_by != "":
					cause = L10n.t("mount ") + part.disabled_by
			_rows[slot].append("%s   %s   /   %s · %s" % [id, label, state, cause])
		_summary[slot].text = L10n.t("%s    DAMAGE   /   %d affected    ·    %d lost") % [_tag(slot), _rows[slot].size(), lost]
		if _rows[slot].is_empty():
			_rows[slot].append(L10n.t("No component damage"))
	_page = 0
	page(0)


func page(change: int) -> void:
	var pages := ceili(float(maxi(_rows[0].size(), _rows[1].size())) / ROWS)
	_page = posmod(_page + change, pages)
	for slot in 2:
		_columns[slot].text = "\n".join(_rows[slot].slice(_page * ROWS, (_page + 1) * ROWS))
	_paging.text = "" if pages == 1 else L10n.t("%s  /  %s   ·   Damage page %d of %d") % [Bindings.hint("previous"), Bindings.hint("next"), _page + 1, pages]
