class_name CombatInput
extends RefCounted
## Keyboard lanes are always available. Never transfer controls from
## one robot to the other due to a connection change mid-round.
const KEYS := [
	[KEY_W, KEY_S, KEY_A, KEY_D, KEY_SPACE, KEY_E, KEY_F],
	[KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_ENTER, KEY_K, KEY_M],
]
const PAD := [
	JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT,
	JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_A, JOY_BUTTON_X, JOY_BUTTON_B,
]

var pads: Array[int] = [-1, -1]
var _keys: Dictionary = {}
# One bit per group; keyboard and pad taps survive independent disconnects.
var _key_trigger: Array[int] = [0, 0]
var _pad_trigger: Array[int] = [0, 0]
var _buttons: Array[Dictionary] = [{}, {}]
var _sticks: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]


func assign(devices: Array[int], local: bool) -> void:
	clear()
	pads.assign([-1, -1])
	if devices.is_empty():
		return
	if local and devices.size() == 1:
		pads[1] = devices[0]
	else:
		pads[0] = devices[0]
		if local:
			pads[1] = devices[1]


# Series transitions create a new scene. Preserve surviving devices even
# if hotplug changed their enumeration order while the score was visible.
func resume(devices: Array[int], local: bool, previous: Array[int]) -> void:
	if previous.size() != 2:
		assign(devices, local)
		return
	clear()
	for slot in 2:
		pads[slot] = previous[slot] if previous[slot] in devices else -1
	for device in devices:
		connect_pad(device, local)


# A single pad moves from P1 to P2 in versus. Keep each device's held
# actions with that device; do not replay taps or retain removed devices.
func switch_mode(devices: Array[int], local: bool) -> void:
	var keys := _keys.duplicate()
	var previous := pads.duplicate()
	var buttons := _buttons.duplicate(true)
	var sticks := _sticks.duplicate()
	assign(devices, local)
	_keys = keys
	for slot in 2:
		var old := previous.find(pads[slot])
		if pads[slot] >= 0 and old >= 0:
			_buttons[slot] = buttons[old]
			_sticks[slot] = sticks[old]


# Rematches discard single taps, not held controls or device ownership.
func clear_taps() -> void:
	_key_trigger.fill(0)
	_pad_trigger.fill(0)


func clear() -> void:
	_keys.clear()
	clear_taps()
	for slot in 2:
		_buttons[slot].clear()
		_sticks[slot] = Vector2.ZERO


func connect_pad(device: int, local: bool) -> void:
	if device in pads:
		return
	if local and pads[1] == -1:
		pads[1] = device
	elif pads[0] == -1:
		pads[0] = device


func disconnect_pad(device: int) -> void:
	var slot := pads.find(device)
	if slot >= 0:
		_pad_trigger[slot] = 0
		_buttons[slot].clear()
		_sticks[slot] = Vector2.ZERO
		pads[slot] = -1


func handle(event: InputEvent) -> void:
	if event is InputEventKey:
		var code: int = event.physical_keycode if event.physical_keycode else event.keycode
		_keys[code] = event.pressed
		# Keep quick taps between physics ticks; ignore keyboard repeat.
		if event.pressed and not event.echo:
			for player in 2:
				for index in 2:
					if code == KEYS[player][4 + index]:
						_key_trigger[player] |= 1 << index
		return
	var slot := pads.find(event.device)
	if slot < 0 or event.device < 0:
		return
	if event is InputEventJoypadButton:
		_buttons[slot][event.button_index] = event.pressed
		for index in 2:
			if event.button_index == PAD[4 + index] and event.pressed:
				_pad_trigger[slot] |= 1 << index
	elif event is InputEventJoypadMotion:
		if event.axis == JOY_AXIS_LEFT_X:
			_sticks[slot].x = _deadzone(event.axis_value)
		elif event.axis == JOY_AXIS_LEFT_Y:
			_sticks[slot].y = _deadzone(event.axis_value)


func command(slot: int) -> CombatCommand:
	var result := CombatCommand.new()
	var digital := Vector2(
		_strength(slot, 3) - _strength(slot, 2),
		_strength(slot, 1) - _strength(slot, 0)
	)
	result.throttle = clampf(-digital.y - _sticks[slot].y, -1.0, 1.0)
	result.steering = clampf(digital.x + _sticks[slot].x, -1.0, 1.0)
	var taps := _key_trigger[slot] | _pad_trigger[slot]
	result.primary = (taps & 1) != 0 or _strength(slot, 4) > 0.0
	result.secondary = (taps & 2) != 0 or _strength(slot, 5) > 0.0
	_key_trigger[slot] = 0
	_pad_trigger[slot] = 0
	result.brake = _strength(slot, 6) > 0.0
	return result


func _strength(slot: int, action: int) -> float:
	return 1.0 if _keys.get(KEYS[slot][action], false) or _buttons[slot].get(PAD[action], false) else 0.0


func _deadzone(value: float) -> float:
	return signf(value) * maxf(0.0, absf(value) - 0.18) / 0.82
