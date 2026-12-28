class_name Bindings
extends RefCounted
## Physical keys, not translated labels. Pad IDs belong to CombatInput, never to disk.
## An action may share a button only with actions in disjoint contexts.
const DRIVE := ["forward", "reverse", "left", "right", "primary", "secondary", "brake"]
const ARENA := ["leave", "restart", "mode", "camera"]
const REPLAY := ["replay", "highlight", "play", "full", "previous", "next", "close"]
const MENU := ["accept", "cancel", "return", "toolbar", "deck", "quick", "remove"]
const BENCH := ["frame", "paint", "trial", "rotate", "group", "view", "undo", "prev_part", "next_part", "delete"]
# The alternate career Back action is not active over the editor.
const WORKSHOP := ["accept", "cancel", "toolbar", "deck", "quick", "remove"] + BENCH
const PAGES := ["Player 1", "Player 2", "Arena", "Replay", "Menu & workshop", "Workshop", "Parts"]
const TITLES := ["Forward", "Reverse", "Left", "Right", "Tool 1", "Tool 2", "Brake"]
const DEFAULTS := {
	"p1_forward": [KEY_W, JOY_BUTTON_DPAD_UP], "p2_forward": [KEY_UP, JOY_BUTTON_DPAD_UP],
	"p1_reverse": [KEY_S, JOY_BUTTON_DPAD_DOWN], "p2_reverse": [KEY_DOWN, JOY_BUTTON_DPAD_DOWN],
	"p1_left": [KEY_A, JOY_BUTTON_DPAD_LEFT], "p2_left": [KEY_LEFT, JOY_BUTTON_DPAD_LEFT],
	"p1_right": [KEY_D, JOY_BUTTON_DPAD_RIGHT], "p2_right": [KEY_RIGHT, JOY_BUTTON_DPAD_RIGHT],
	"p1_primary": [KEY_SPACE, JOY_BUTTON_A], "p2_primary": [KEY_ENTER, JOY_BUTTON_A],
	"p1_secondary": [KEY_E, JOY_BUTTON_X], "p2_secondary": [KEY_K, JOY_BUTTON_X],
	"p1_brake": [KEY_F, JOY_BUTTON_B], "p2_brake": [KEY_M, JOY_BUTTON_B],
	"leave": [KEY_ESCAPE, JOY_BUTTON_Y], "restart": [KEY_R, JOY_BUTTON_START],
	"mode": [KEY_TAB, JOY_BUTTON_BACK], "camera": [KEY_V, -1],
	"replay": [KEY_P, JOY_BUTTON_X], "highlight": [KEY_H, JOY_BUTTON_RIGHT_SHOULDER],
	"play": [KEY_SPACE, JOY_BUTTON_A], "full": [KEY_HOME, JOY_BUTTON_LEFT_SHOULDER],
	"previous": [KEY_LEFT, JOY_BUTTON_DPAD_LEFT], "next": [KEY_RIGHT, JOY_BUTTON_DPAD_RIGHT],
	"close": [-1, JOY_BUTTON_B],
	"accept": [KEY_ENTER, JOY_BUTTON_A], "cancel": [KEY_ESCAPE, JOY_BUTTON_B],
	"return": [-1, JOY_BUTTON_Y], "toolbar": [-1, JOY_BUTTON_LEFT_SHOULDER],
	"deck": [-1, JOY_BUTTON_RIGHT_SHOULDER], "quick": [-1, JOY_BUTTON_Y],
	"remove": [KEY_X, JOY_BUTTON_X], "delete": [KEY_DELETE, -1],
	"frame": [KEY_T, -1], "paint": [KEY_P, -1], "trial": [KEY_D, -1],
	"rotate": [KEY_R, -1], "group": [KEY_G, -1], "view": [KEY_V, -1],
	"undo": [KEY_MASK_CTRL | KEY_Z, -1], "prev_part": [KEY_Q, -1], "next_part": [KEY_E, -1],
}
const LABELS := {
	"leave": "Exit / pause", "restart": "Restart", "mode": "Toggle local", "camera": "Camera",
	"replay": "Replay / speed", "highlight": "Highlight", "play": "Pause / play", "full": "Full recording",
	"previous": "Previous / −1 s", "next": "Next / +1 s", "close": "Close replay",
	"accept": "Select / fit", "cancel": "Cancel / back", "return": "Career back",
	"toolbar": "Toolbar", "deck": "Deck", "quick": "Test / save plan", "remove": "Remove",
	"frame": "Frame & drive", "paint": "Paint", "trial": "Road test", "rotate": "Rotate",
	"group": "Trigger group", "view": "View", "undo": "Undo", "prev_part": "Previous part",
	"next_part": "Next part", "delete": "Remove (alternate)",
}
const BUTTONS := ["A", "B", "X", "Y", "Back", "Guide", "Start", "LS", "RS", "LB", "RB", "↑", "↓", "←", "→", "Misc", "P1", "P2", "P3", "P4", "Touch"]
const ARROWS := [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]
const SPECIAL := [KEY_ESCAPE, KEY_TAB, KEY_ENTER, KEY_KP_ENTER, KEY_BACKSPACE, KEY_DELETE, KEY_INSERT,
	KEY_HOME, KEY_END, KEY_PAGEUP, KEY_PAGEDOWN, KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]
static var active: Dictionary = DEFAULTS.duplicate(true)


static func page(index: int) -> Array:
	if index < 2:
		var ids := []
		for action in DRIVE:
			ids.append("p%d_%s" % [index + 1, action])
		return ids
	return [ARENA, REPLAY, MENU, BENCH.slice(0, 7), BENCH.slice(7)][index - 2]


static func label(id: String) -> String:
	if id in LABELS:
		return L10n.t(LABELS[id])
	return id.left(2).to_upper() + "  " + L10n.t(TITLES[DRIVE.find(id.substr(3))])


static func valid_code(value: Variant, pad: bool) -> bool:
	if not (value is int or value is float) or not is_finite(value) or value < -1 or value > KEY_MASK_CTRL + KEY_Z or value != floor(value):
		return false
	var code := int(value)
	if code == -1:
		return true
	if pad:
		return code < BUTTONS.size() and code != JOY_BUTTON_GUIDE
	return code in SPECIAL or code == (KEY_MASK_CTRL | KEY_Z) or (code >= KEY_SPACE and code <= KEY_QUOTELEFT) or (code >= KEY_F1 and code <= KEY_F12) or (code >= KEY_KP_0 and code <= KEY_KP_9)


static func conflict(map: Dictionary, id: String, pad: bool, code: int) -> String:
	if not valid_code(code, pad) or (code == -1 and id in ["accept", "cancel", "leave"]):
		return L10n.t("Reserved control")
	if code == -1:
		return ""
	if not pad and code == (KEY_MASK_CTRL | KEY_Z) and id != "undo":
		return L10n.t("Reserved control")
	var group: Array
	if id in MENU or id in BENCH:
		var direction := code >= JOY_BUTTON_DPAD_UP and code <= JOY_BUTTON_DPAD_RIGHT if pad else code in ARROWS or code == KEY_TAB
		var reserved := not pad and ((code in [KEY_ENTER, KEY_KP_ENTER] and id != "accept") or (code == KEY_ESCAPE and id != "cancel"))
		if direction or reserved:
			return L10n.t("Reserved control")
		group = WORKSHOP
		if id in ["accept", "cancel"]:
			group = WORKSHOP + ["return"]
		elif id == "return":
			group = ["accept", "cancel", "return"]
	else:
		if not pad and code == KEY_ESCAPE and id != "leave":
			return L10n.t("Reserved control")
		group = ARENA + REPLAY
		if id not in REPLAY:
			if id not in ARENA:
				group = ARENA.duplicate()
			for slot in 2:
				if not pad or id in ARENA or id in page(slot):
					group += page(slot)
	for other in group:
		if id != other and map[other][int(pad)] == code:
			return L10n.t("Already assigned: %s") % label(other)
	return ""


static func decode(raw: Variant) -> Dictionary:
	var result := DEFAULTS.duplicate(true)
	if not raw is Dictionary or raw.size() != DEFAULTS.size():
		return result
	for id in DEFAULTS:
		if not raw.get(id) is Array or raw[id].size() != 2:
			return DEFAULTS.duplicate(true)
		for device in 2:
			if not valid_code(raw[id][device], bool(device)):
				return DEFAULTS.duplicate(true)
			result[id][device] = int(raw[id][device])
	for id in result:
		for device in 2:
			if conflict(result, id, bool(device), result[id][device]) != "":
				return DEFAULTS.duplicate(true)
	return result


static func activate(map: Dictionary) -> void:
	active = map.duplicate(true)
	_menu_events(false)


# LineEdit handles ui_cancel before unhandled input. Let the editor own
# printable keys until editing ends, without losing Esc, Enter or the pad.
static func text_field() -> LineEdit:
	var field := LineEdit.new()
	field.editing_toggled.connect(_menu_events)
	return field


static func _menu_events(editing: bool) -> void:
	for id: String in ["accept", "cancel"]:
		var name := "ui_" + id
		InputMap.action_erase_events(name)
		var keys := [KEY_ENTER, KEY_KP_ENTER] if id == "accept" else [KEY_ESCAPE]
		if not editing and id == "accept" and active.accept[0] == KEY_ENTER and conflict(active, id, false, KEY_SPACE) == "":
			keys.append(KEY_SPACE)
		for code in keys:
			var safe := InputEventKey.new()
			safe.keycode = code
			InputMap.action_add_event(name, safe)
		if not editing and active[id][0] not in keys:
			var key := InputEventKey.new()
			key.physical_keycode = active[id][0]
			InputMap.action_add_event(name, key)
		var button := InputEventJoypadButton.new()
		button.device = -1
		button.button_index = active[id][1]
		InputMap.action_add_event(name, button)


static func key_code(event: InputEventKey) -> int:
	var code := int(event.physical_keycode if event.physical_keycode else event.keycode)
	return code | KEY_MASK_CTRL if event.ctrl_pressed else code


static func action(event: InputEvent, ids: Array) -> String:
	var pad := event is InputEventJoypadButton
	if not pad and not event is InputEventKey:
		return ""
	var code: int = event.button_index if pad else key_code(event)
	if code < 0:
		return ""
	for id in ids:
		if active[id][int(pad)] == code or (not pad and code == KEY_ESCAPE and id in ["leave", "cancel"]):
			return id
	return ""


static func title(code: int, pad: bool) -> String:
	if code < 0:
		return "—"
	if pad:
		return BUTTONS[code]
	if code == KEY_ESCAPE:
		return "Esc"
	if code in ARROWS:
		return ["←", "→", "↑", "↓"][ARROWS.find(code)]
	var shown := DisplayServer.keyboard_get_keycode_from_physical(code as Key) if DisplayServer.get_name() != "headless" else code
	var name := OS.get_keycode_string(shown as Key)
	return name if name.length() == 1 else L10n.t(name)


static func hint(id: String, device := -1) -> String:
	var pair: Array = active[id]
	if device != -1:
		return title(pair[device], bool(device))
	if pair[0] < 0:
		return title(pair[1], true)
	var key := title(pair[0], false)
	var pad := title(pair[1], true)
	return key if pair[1] < 0 or pad == key else key + " / " + pad


static func drive(slot: int, device := 0) -> String:
	var names := PackedStringArray()
	var actions := page(slot)
	for i in 4:
		names.append(hint(actions[i], device))
	return " ".join(names)
