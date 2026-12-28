extends "res://tests/free_flow.gd"
## Use fresh data. No physical gamepad or display is required for the headless checks.


func _run() -> void:
	for slot in range(1, CareerSave.SLOTS + 1):
		var store := CareerSave.new(slot)
		if FileAccess.file_exists(FreeSettings.PATH) or FileAccess.file_exists(store.path) or FileAccess.file_exists(store.mirror):
			push_error("Use a fresh data directory")
			quit(1)
			return
	_preferences()
	menu = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(menu)
	current_scene = menu
	await _screen("desktop")
	_click(_node("Settings"))
	await _screen("settings")
	for step in 5:
		_joy(JOY_BUTTON_DPAD_DOWN)
		await _wait(2)
	_check(_node("Bindings").has_focus(), "D-pad reaches remapping after Mix")
	_joy(JOY_BUTTON_A)
	await _screen("controls")
	var panel := menu.desk as ControlDesk
	_joy(JOY_BUTTON_DPAD_DOWN)
	await _wait(2)
	_check(_node("p1_forward_key").has_focus(), "first keyboard binding via D-pad")
	_joy(JOY_BUTTON_A)
	_tap(KEY_ESCAPE)
	_check(not panel._target and _node("p1_forward_key").has_focus(), "capture cancelled without leaving page")
	_tap(KEY_ENTER)
	_tap(KEY_UP)
	_check(Bindings.active.p1_forward[0] == KEY_W and "P2" in panel._status.text, "reject cross-player keyboard clash")
	_tap(KEY_ENTER)
	_tap(KEY_I)
	_check(Bindings.active.p1_forward[0] == KEY_I and FreeSettings.new().bindings == Bindings.active, "custom keyboard saved")
	await _wait(3)
	_click(_node("Clear_p1_primary_pad"))
	_check(Bindings.active.p1_primary[1] == -1, "clear a pad binding")
	await _wait(3)
	_node("p1_primary_pad").grab_focus()
	_joy(JOY_BUTTON_A)
	_button(3, JOY_BUTTON_B)
	await _wait(55)
	_button(3, JOY_BUTTON_B, false)
	_check(not panel._target and Bindings.active.p1_primary[1] == -1, "hold cancel on pad to abort capture")
	_joy(JOY_BUTTON_A)
	_joy(JOY_BUTTON_X)
	_check(Bindings.active.p1_primary[1] == -1, "reject duplicate pad action")
	_joy(JOY_BUTTON_A)
	_joy(JOY_BUTTON_LEFT_SHOULDER)
	_check(FreeSettings.new().bindings.p1_primary[1] == JOY_BUTTON_LEFT_SHOULDER, "capture pad button; distinct replay context allowed")
	await _screen("pad")
	_select("Context", 1)
	await _wait(3)
	_click(_node("p2_forward_key"))
	_tap(KEY_J)
	_select("Context", 4)
	await _wait(3)
	_click(_node("accept_key"))
	_tap(KEY_N)
	await _wait(3)
	_click(_node("cancel_key"))
	_tap(KEY_C)
	await _wait(3)
	_click(_node("accept_pad"))
	_joy(JOY_BUTTON_START)
	await _wait(3)
	_check(FreeSettings.new().bindings.accept[1] == JOY_BUTTON_START, "menu button persisted")
	_joy(JOY_BUTTON_B)
	await _wait(3)
	_check(_node("Bindings").has_focus(), "return focus")
	_joy(JOY_BUTTON_START)
	await _wait(3)
	_check(menu.desk is ControlDesk, "remapped menu select opens page")
	_tap(KEY_ESCAPE)
	await _wait(3)
	await _exercise_display()
	await _play()
	await _text_entry()
	menu._controls()
	await _wait(4)
	_click(_node("ResetAll"))
	_check(Bindings.active == Bindings.DEFAULTS and FreeSettings.new().bindings == Bindings.DEFAULTS, "reset all persisted")
	menu.free()
	if capture:
		await create_timer(0.4).timeout
	print("Desktop: %d failed" % failed)
	quit(1 if failed else 0)


func _preferences() -> void:
	var base := FreeSettings.new()
	base.high_quality = true
	base.mix.effects = 30
	base.bindings.p2_primary[1] = JOY_BUTTON_RIGHT_SHOULDER
	_check(base.save() and FreeSettings.new().bindings == base.bindings, "persist v4")
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FreeSettings.PATH))
	for value: Variant in [KEY_W, KEY_R, -2, 1.25, 999999999, 0, "I", null, [], false]:
		raw.bindings.p2_left[0] = value
		raw.language = {"es": true}
		raw.fullscreen = "true"
		raw.resolution = "99999x99999"
		var file := FileAccess.open(FreeSettings.PATH, FileAccess.WRITE)
		file.store_string(JSON.stringify(raw))
		file.close()
		var settings := FreeSettings.new()
		_check(settings.bindings == Bindings.DEFAULTS and settings.language == "en" and not settings.fullscreen and settings.resolution == FreeSettings.DEFAULT_SIZE and settings.high_quality and settings.mix.effects == 30, "invalid binding or display resets safely: %s" % [value])
	for code in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_GUIDE, 999, -1]:
		_check(Bindings.conflict(base.bindings, "accept", true, code) != "", "preserve navigation")
	_check(Bindings.conflict(base.bindings, "p1_brake", true, JOY_BUTTON_Y) != "", "protect pause")
	var before := FileAccess.get_file_as_string(FreeSettings.PATH)
	DirAccess.make_dir_absolute(FreeSettings.PATH + ".tmp")
	_check(not base.save() and FileAccess.get_file_as_string(FreeSettings.PATH) == before, "blocked settings save leaves last file untouched")
	DirAccess.remove_absolute(FreeSettings.PATH + ".tmp")


func _exercise_display() -> void:
	_click(_node("Display"))
	await _wait(4)
	_select("Language", 1)
	await _screen("es-display")
	_check(FreeSettings.new().language == "es" and _node("Language").has_focus(), "switch language, keep focus")
	if capture:
		root.size = Vector2i(1024, 768)
		root.position = Vector2i(66, 49)
		await _wait(5)
		var before := Rect2i(root.position, root.size)
		_select("Resolution", 0)
		_click(_node("Apply"))
		await _wait(6)
		_tap(KEY_ESCAPE)
		await _wait(6)
		_check(Rect2i(root.position, root.size) == before and FreeSettings.new().resolution == FreeSettings.DEFAULT_SIZE,
			"cancel restores actual unsaved window geometry without committing it")
	_select("Resolution", 0)
	_click(_node("Apply"))
	await _wait(6)
	_click(_node("Keep"))
	await _screen("es-window")
	_check(FreeSettings.new().resolution == Vector2i(960, 540), "save resolution")
	if capture:
		_check(root.size == Vector2i(960, 540), "real window resize")
	_select("Mode", 1)
	_click(_node("Apply"))
	await _screen("es-full")
	_tap(KEY_ESCAPE)
	await _wait(5)
	_check(not FreeSettings.new().fullscreen and _node("Apply").has_focus(), "display revert restores safe focus")
	_select("Mode", 1)
	_click(_node("Apply"))
	await _wait(4)
	_click(_node("Keep"))
	await _wait(4)
	_check(FreeSettings.new().fullscreen, "confirm fullscreen")
	_select("Mode", 0)
	_click(_node("Apply"))
	await _wait(4)
	_click(_node("Keep"))
	await _wait(4)
	_tap(KEY_ESCAPE)
	await _screen("es-settings")
	_tap(KEY_ESCAPE)
	await _screen("es-home")


func _type(field: LineEdit, value: String) -> void:
	field.grab_focus()
	field.edit()
	field.select_all()
	for letter in value:
		for down in [true, false]:
			var event := InputEventKey.new()
			event.unicode = letter.unicode_at(0)
			event.keycode = letter.to_upper().unicode_at(0) as Key
			event.physical_keycode = event.keycode
			event.pressed = down
			Input.parse_input_event(event)
			Input.flush_buffered_events()
		await _wait(1)
	_check(field.text == value and field.is_editing(), "type %s despite Select N and Cancel C" % value)


func _text_entry() -> void:
	_node("Career").grab_focus()
	_tap(KEY_N)
	await _wait(4)
	var host := menu.get_node("Career") as Career
	await _type(host.view.title, "anca")
	_tap(KEY_ESCAPE)
	_check(host.view.buttons.create.has_focus(), "Esc leaves the team field")
	_tap(KEY_N)
	await _wait(4)
	_check(host.club.state.name == "anca", "registered the entire typed name")
	_click(host.view.buttons.edit)
	await _wait(4)
	var ui := host.practice.workshop.ui
	await _type(ui.title, "cannon")
	_click(ui.paint)
	await _wait(3)
	await _type(ui.config.custom, "acdcac")
	_tap(KEY_ENTER)
	await _wait(3)
	_click(ui.back)
	await _wait(5)
	var plan := host.club.plan()
	_check(plan.display_name == "cannon" and plan.finish.paint == "acdcac", "full robot name and custom paint persisted")
	for key in ["pageworks", "fundbench", "fundpatterns", "index1", "makecore"]:
		_click(host.view.buttons[key])
		await _wait(4)
	var labels := host.view.find_children("*", "Label", true, false)
	_check(labels.any(func(label: Label) -> bool: return label.text.begins_with("Fabricado: Núcleo")),
		"Spanish manufacturing notice names the translated part")
	_tap(KEY_C)
	await _wait(4)
	_check(host.view.page == "home", "printable Cancel restored outside text fields")
	_click(host.view.buttons.exit)
	await _wait(4)


func _play() -> void:
	_click(_node("Local"))
	await _screen("es-local")
	_click(_node("Start"))
	await _wait(4)
	bout = menu.bout
	bout.controls.assign([3, 7], true)
	bout._update_legend()
	_key(KEY_W)
	_button(9, JOY_BUTTON_LEFT_SHOULDER)
	_button(3, JOY_BUTTON_A)
	await _wait(3)
	_check(bout.fighters[0].command.throttle == 0 and not bout.fighters[0].command.primary and not bout.fighters[1].command.primary, "old and unassigned inputs ignored")
	_key(KEY_W, false)
	_key(KEY_I)
	_button(7, JOY_BUTTON_A)
	await _wait(5)
	_check(bout.fighters[0].command.throttle > 0 and not bout.fighters[0].command.primary and bout.fighters[1].command.primary and bout.fighters[1].command.throttle == 0, "remapped keyboard and P2 gamepad isolated")
	_key(KEY_I, false)
	_button(7, JOY_BUTTON_A, false)
	_button(3, JOY_BUTTON_LEFT_SHOULDER)
	_key(KEY_J)
	await _screen("es-drive")
	_check(bout.fighters[0].command.primary and not bout.fighters[1].command.primary and bout.fighters[1].command.throttle > 0 and "LB" in bout._hud._drive.text, "P1 pad and P2 keyboard match HUD")
	_button(3, JOY_BUTTON_LEFT_SHOULDER, false)
	_button(3, JOY_BUTTON_A, false)
	_button(9, JOY_BUTTON_LEFT_SHOULDER, false)
	_key(KEY_J, false)
	_tap(KEY_ESCAPE)
	await _wait(4)
	_tap(KEY_ESCAPE)
	await _wait(4)
