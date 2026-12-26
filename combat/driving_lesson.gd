class_name DrivingLesson
extends PanelContainer
## A live flipper drill. The rival is idle, not frozen: every hit still has to
## connect through the normal actuator sweep. No writes to game or save state.
signal retry
signal leave
var complete := false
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
	_button(row, "Flip  Space / A").button_down.connect(func():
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


func apply(command: CombatCommand) -> void:
	if _held.throttle != 0.0:
		command.throttle = _held.throttle
	if _held.steering != 0.0:
		command.steering = _held.steering
	command.primary = command.primary or _held.primary or _tap
	_tap = false
	command.brake = command.brake or _held.brake


func coach(driver: Fighter, rival: Fighter) -> void:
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
