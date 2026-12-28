class_name DrivingLesson
extends PanelContainer
## Live drills. The rival is idle, not frozen: every hit still has to
## connect through the normal actuator sweep. No writes to game or save state.
signal retry
signal leave
var kind := "flipper"
var complete := false
var _hold := 0.0
var _caught_x := INF
var moved := false
var _start := Vector3.ZERO
var _hint := Label.new()
var _held := CombatCommand.new()
var _tap := false


func _ready() -> void:
	theme = WorkshopView.make_theme()
	set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	offset_top = -80
	add_theme_stylebox_override("panel", WorkshopView._box(FightHud.INK, WorkshopView.LINE))
	var stack := VBoxContainer.new()
	add_child(stack)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_font_size_override("font_size", 19)
	_hint.add_theme_color_override("font_color", WorkshopView.AMBER)
	stack.add_child(_hint)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	stack.add_child(row)
	_button(row, "Reverse  S").button_down.connect(func(): _held.throttle = -1.0)
	_button(row, "Forward  W").button_down.connect(func(): _held.throttle = 1.0)
	_button(row, "Left  A").button_down.connect(func(): _held.steering = -1.0)
	_button(row, "Right  D").button_down.connect(func(): _held.steering = 1.0)
	_button(row, "Brake  F / B").button_down.connect(func(): _held.brake = true)
	_button(row, "Close  Space / A" if kind in RobotBlueprint.JAW_PLANS else "Flip  Space / A").button_down.connect(func():
		_held.primary = true
		_tap = true
	)
	_button(row, "Reset  R / Start").pressed.connect(retry.emit)
	_button(row, "Pit school  Esc / Y").pressed.connect(leave.emit)


func _button(row: HBoxContainer, title: String) -> Button:
	var button := Button.new()
	button.text = title
	# Mouse shortcuts complement the real keyboard and controller bindings.
	# No focused button may steal the weapon trigger (Space / A).
	button.focus_mode = FOCUS_NONE
	button.button_up.connect(func(): _held = CombatCommand.new())
	row.add_child(button)
	return button


func clear() -> void:
	_tap = false
	_held = CombatCommand.new()


func reset(start: Vector3) -> void:
	clear()
	complete = false
	moved = false
	_start = start
	_hold = 0.0
	_caught_x = INF


func apply(command: CombatCommand) -> void:
	if _held.throttle != 0.0:
		command.throttle = _held.throttle
	if _held.steering != 0.0:
		command.steering = _held.steering
	command.primary = command.primary or _held.primary or _tap
	_tap = false
	command.brake = command.brake or _held.brake


func position_for(slot: int, point: Vector3) -> Vector3:
	if kind in RobotBlueprint.JAW_PLANS:
		point.x = -1.25 if slot == 0 else 1.25
	elif kind == "gates" and slot == 1:
		point.z = -4.5
	return point


func coach(driver: Fighter, rival: Fighter, fallen: Array[bool]) -> void:
	if kind != "flipper":
		if not complete:
			_advanced(driver, rival, fallen)
		if complete:
			_hint.text = "DRILL COMPLETE   /   %s     ·     Reset for another run or return to drills." % kind.capitalize()
		return
	var offset := rival.position - driver.position
	var gap := offset.length()
	moved = moved or driver.position.slide(Vector3.UP).distance_to(_start.slide(Vector3.UP)) >= 1.0
	complete = moved and driver.condition.ramp.hits > 0
	if complete:
		_hint.text = "HIT CONFIRMED    /    You landed the flip! Reset for another run or return to Pit school for your next bout."
	elif not driver.condition.ramp.intact() or not driver.condition.can_drive():
		_hint.text = "Hardware disabled. Reset for a fresh robot at no cost."
	elif driver.global_basis.y.y < 0.58:
		_hint.text = "Overturned? Hold Space / pad A to self-right when the flipper reloads."
	elif not moved:
		_hint.text = "1 / 3    DRIVE    ·    You start on the left. Hold W or push the stick up. Steer with A / D or the stick."
	elif driver.reloading > 0:
		_hint.text = "Missed! Keep the blade under the target. Hold Space / pad A to fire again when ready."
	elif gap > 2.7 or -driver.global_basis.z.dot(offset.normalized()) < 0.8:
		_hint.text = "2 / 3    LINE UP    ·    Drive nose first into the stationary target. Steer with A / D or the stick.   %.1f m" % gap
	else:
		_hint.text = "3 / 3    FIRE    ·    Keep pushing. Hold Space or pad A to flip the target."


func _advanced(driver: Fighter, rival: Fighter, fallen: Array[bool]) -> void:
	if kind == "pits":
		complete = fallen[1] and driver.mobile and driver.position.x < FoundryArena.PIT_LIP
		_hint.text = "PIT PUSH   /   Drive the target over the red lip. Brake (F / B) after contact. Stay on the deck!"
		if rival.position.x > 4.05:
			_hint.text = "BRAKE   /   Hold F or pad B to stop on solid ground!"
		return
	if kind == "gates":
		var short := 3.0 - driver.position.x
		complete = short <= 0 and driver.position.x < 6.0 and absf(driver.position.z) < 1.0 \
			and driver.mobile and driver.linear_velocity.length() < 0.35 and driver.command.brake
		_hint.text = "CROSSING   /   Beat both gates down the middle. Brake (F / B) in the mint box.   %.1f m left" % maxf(0.0, short)
		return
	var jaw := driver.condition.tools[0]
	match kind:
		"crusher":
			complete = jaw.hits >= 2 and not jaw.firing and jaw.stroke == 0.0
			_hint.text = "CRUSH   /   Hold Space or A for two pressure hits, then release.   %d / 2 hits" % mini(jaw.hits, 2)
		"clamp":
			_hold = _hold + get_physics_process_delta_time() if jaw.gripping else 0.0
			complete = _hold >= 0.35
			_hint.text = "CLAMP   /   Hold Space or A. Maintain tooth contact for 0.35 s.   %.2f s held" % _hold
		"grappler":
			if not jaw.firing:
				_caught_x = INF
			elif jaw.gripping and is_inf(_caught_x):
				_caught_x = rival.position.x
			var pull := 0.0 if is_inf(_caught_x) else _caught_x - rival.position.x
			complete = pull >= 0.12
			_hint.text = "PULL   /   Hold Space or A. Draw the target back toward your side.   %.0f / 12 cm" % (100 * pull)
