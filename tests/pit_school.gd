extends "res://tests/free_flow.gd"
## Start the real menu; pass -- --capture with a display to exercise the mixer.


func _run() -> void:
	if FileAccess.file_exists(PROFILE) or FileAccess.file_exists(CareerSave.MIRROR) or FileAccess.file_exists(FreeSettings.PATH):
		push_error("Use fresh XDG_DATA_HOME")
		quit(1)
		return
	var old := FileAccess.open(FreeSettings.PATH, FileAccess.WRITE)
	old.store_string('{"version":1,"sound":true,"steady":false}')
	old.close()
	menu = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(menu)
	current_scene = menu
	await _inspect("home")
	for i in 4:
		_tap(KEY_DOWN)
	_check(_node("School").has_focus(), "keyboard reaches Pit school")
	_tap(KEY_ENTER)
	await _inspect("school")
	_check(_node("Drill").has_focus(), "lesson is first choice")
	_joy(JOY_BUTTON_A)
	await _inspect("lesson")
	bout = menu.bout
	bout.controls.assign([3], false)
	_check(bout._hud.markers and not bout.camera.reduced_motion and bout.effects.sound_enabled, "old settings file migrates")
	_tap(KEY_TAB)
	_tap(KEY_SPACE)
	await _wait(5)
	_check(not bout.local_versus and not bout.lesson.complete and bout.fighters[0].reloading > 0, "dry fire earns no hit")
	_joy(JOY_BUTTON_START)
	await _wait(10)
	_check(not bout.lesson.moved and absf(bout.fighters[1].position.x - 4.0) < 0.01, "reset restores idle target")
	_pad(3, JOY_AXIS_LEFT_Y, -1.0)
	await _wait(37)
	_check(bout.lesson.moved and not bout.lesson.complete, "stick drives through first checkpoint")
	if capture:
		_check(bout.machinery._voices[0].drive.playing, "motor loop under load")
	await _wait(28)
	_button(3, JOY_BUTTON_A)
	await _wait(9)
	_button(3, JOY_BUTTON_A, false)
	_pad(3, JOY_AXIS_LEFT_Y, 0.0)
	_check(bout.lesson.complete and bout.fighters[0].condition.ramp.hits > 0, "pad lands a real flip")
	await _inspect("hit")
	_tap(KEY_R)
	_check(not bout.lesson.complete and bout.effects._pieces.is_empty(), "reset clears lesson and effects")
	if capture:
		_check(not bout.machinery._voices[0].drive.playing and not bout.machinery._voices[0].piston.playing, "restart stops voices")
	await _wait(10)
	_mouse_hold("Forward", true)
	await _wait(68)
	_mouse_hold("Forward", false)
	_mouse_hold("Flip", true)
	_mouse_hold("Flip", false)
	await _wait(10)
	_check(bout.lesson.complete, "mouse-only drive and tap")
	_tap(KEY_V)
	await _wait(3)
	bout.camera.impact(1.0)
	_check(bout.camera._recoil == 0.0 and bout.effects.reduced_motion, "steady camera rejects impact recoil")
	await _wait(65)
	_check(bout.effects._pieces.is_empty(), "all fragments expire")
	_joy(JOY_BUTTON_Y)
	await _wait(4)
	_check(not menu.bout and _node("Drill").has_focus(), "pad exits to lesson menu")
	_joy(JOY_BUTTON_B)
	await _wait(4)
	_check(_node("School").has_focus() and not FileAccess.file_exists(PROFILE), "return focus; no career file")
	_click(_node("Settings"))
	await _wait(4)
	_select("Audio", 1)
	_select("Camera", 1)
	_select("Markers", 0)
	await _inspect("options")
	var saved := FreeSettings.new()
	_check(saved.steady and saved.quiet and saved.sound and not saved.markers, "all presentation options persist")
	_tap(KEY_ESCAPE)
	await _wait(4)
	await _career()
	menu.free()
	if capture:
		await create_timer(0.4).timeout
	print("Pit school: %d failed" % failed)
	quit(1 if failed else 0)


func _mouse_hold(title: String, down: bool) -> void:
	for button: Button in bout.lesson.find_children("*", "Button", true, false):
		if button.text.begins_with(title):
			var event := InputEventMouseButton.new()
			event.position = button.get_global_rect().get_center()
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = down
			root.push_input(event, true)
			return
	_check(false, "missing shortcut " + title)


func _inspect(title: String) -> void:
	await _wait(4)
	var bounds := root.get_visible_rect().grow(1.0)
	for node: Control in menu.find_children("*", "Control", true, false):
		if node.is_visible_in_tree() and node.get_viewport() == root and not bounds.encloses(node.get_global_rect()):
			_check(false, "%s overflow: %s %s" % [title, node.get_path(), node.get_global_rect()])
	if capture:
		await _capture("pit-" + title)


func _career() -> void:
	_click(_node("Career"))
	await _wait(5)
	var host := menu.get_node("Career") as Career
	for action in ["create", "edit"]:
		_click(host.view.buttons[action])
		await _wait(4)
	await _inspect("workshop")
	_click(host.practice.workshop.ui.test)
	await _wait(6)
	_check(host.practice.bout.camera.reduced_motion and host.practice.bout.effects.gain_db == -12.0, "career bench uses settings")
	_tap(KEY_ESCAPE)
	await _wait(4)
	_click(host.practice.workshop.ui.back)
	await _wait(5)
	for action in ["pagemarket", "kit", "pagescout", "fight"]:
		_click(host.view.buttons[action])
		await _wait(4)
	bout = host.bout
	_check(bout.camera.reduced_motion and not bout._hud.markers and bout.effects.gain_db == -12.0, "official fight uses settings")
	bout.controls.assign([3], false)
	var time := bout.time_left
	_tap(KEY_ESCAPE)
	await _inspect("confirm")
	_check(paused and bout.time_left == time and host.prompt.ui.buttons.resume.has_focus(), "pause before forfeit; safe default")
	_joy(JOY_BUTTON_DPAD_DOWN, 7)
	_joy(JOY_BUTTON_A, 7)
	_check(paused and host.prompt.ui.buttons.resume.has_focus(), "unassigned pad cannot confirm forfeit")
	_tap(KEY_ESCAPE)
	await _wait(5)
	_check(not paused and not host.prompt and bout.time_left < time and host.club.state.bouts == 0, "cancel returns to live bout")
	_tap(KEY_ESCAPE)
	await _wait(4)
	_click(host.prompt.ui.buttons.forfeit)
	await _wait(5)
	_check(not paused and not host.bout and host.club.state.bouts == 1 and host.club.state.last.prize == 0, "explicit mouse forfeit settles once")
