extends "res://tests/free_flow.gd"
## Locale and non-default controls in the real hosts, with isolated slot files.
var guard := {}


func _run() -> void:
	if FileAccess.file_exists(FreeSettings.PATH):
		push_error("Use fresh data")
		quit(1)
		return
	for slot in range(1, 4):
		var club := CareerTeam.new(slot)
		if FileAccess.file_exists(club.store.path) or FileAccess.file_exists(club.store.mirror):
			push_error("Use fresh data")
			quit(1)
			return
		_check(club.create("Control" if slot == 1 else "Team %d" % slot), "register independent team")
		for file in [club.store.path, club.store.mirror]:
			guard[file] = FileAccess.get_file_as_bytes(file)
	var settings := FreeSettings.new()
	settings.language = "es"
	settings.resolution = Vector2i(1024, 768) if "--square" in OS.get_cmdline_user_args() else Vector2i(960, 540)
	settings.bindings.leave = [KEY_U, JOY_BUTTON_LEFT_STICK]
	settings.bindings.replay = [KEY_C, JOY_BUTTON_RIGHT_STICK]
	settings.bindings.play[0] = KEY_Z
	settings.bindings.accept = [KEY_N, JOY_BUTTON_START]
	settings.bindings.cancel = [KEY_C, JOY_BUTTON_BACK]
	settings.bindings.paint[0] = KEY_L
	settings.bindings.toolbar[1] = JOY_BUTTON_LEFT_STICK
	settings.bindings.quick[1] = JOY_BUTTON_RIGHT_STICK
	settings.bindings.p1_primary[0] = KEY_O
	_check(settings.save() and FreeSettings.new().bindings == settings.bindings, "persist across contexts")
	var english := RingVoice.clip(&"fight")
	menu = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(menu)
	current_scene = menu
	await _look("main")
	_check("Ajustes" in _node("Settings").text and RingVoice.clip(&"fight") != english, "reboot into Spanish including ring calls")
	_check("Coloca un núcleo" in str(BlueprintValidator.check(RobotBlueprint.new()).errors), "dynamic validation in Spanish")
	for definition in PartCatalog.PARTS.values():
		_check(Spanish.TEXT.has(definition.label), "part name: " + definition.label)
	_click(_node("Settings"))
	await _wait(4)
	_click(_node("Bindings"))
	await _look("bindings")
	for i in range(1, Bindings.PAGES.size()):
		_select("Context", i)
		await _look("context%d" % i)
	_joy(JOY_BUTTON_BACK)
	await _wait(3)
	_tap(KEY_C)
	await _wait(4)
	_click(_node("School"))
	await _look("school")
	_tap(KEY_N)
	await _look("drill")
	_check("PILOTA" in menu.bout.lesson._hint.text, "translated lesson coaching")
	_tap(KEY_U)
	await _wait(3)
	_tap(KEY_C)
	await _wait(3)
	await _replay()
	for path in guard:
		_check(FileAccess.get_file_as_bytes(path) == guard[path], "career bytes untouched: " + path)
	await _office()
	menu.free()
	if capture:
		await create_timer(0.45).timeout
	print("Spanish: %d failed" % failed)
	quit(1 if failed else 0)


func _replay() -> void:
	_click(_node("Local"))
	await _wait(4)
	_select("Terrain", 3)
	_select("Hazards", 3)
	_click(_node("Start"))
	bout = menu.bout
	bout.controls.assign([3, 7], true)
	await _wait(10)
	_pad(3, JOY_AXIS_LEFT_Y, -1.0)
	await _wait(70)
	_pad(3, JOY_AXIS_LEFT_Y, 0.0)
	_key(KEY_F)
	await _wait(110)
	_key(KEY_F, false)
	_check(bout.report.get("method") == "pit_ko" and "foso" in bout._hud._details.text, "real fall, translated result")
	await _look("result")
	_joy(JOY_BUTTON_RIGHT_STICK, 9)
	_tap(KEY_P)
	_check(not bout.viewer, "unassigned pad and retired key ignored")
	_joy(JOY_BUTTON_RIGHT_STICK, 7)
	await _wait(6)
	_tap(KEY_Z)
	_check(bout.viewer and not bout.viewer.playing, "remapped replay and pause")
	await _look("replay")
	_tap(KEY_U)
	_check(not bout.viewer and menu.series.wins == [1, 0], "replay does not settle twice")
	_tap(KEY_U)
	await _look("series")
	_click(_node("Menu"))
	await _wait(4)


func _office() -> void:
	_click(_node("Career"))
	await _look("slots")
	var host := menu.get_node("Career") as Career
	_joy(JOY_BUTTON_START)
	await _look("hq")
	_check(host.club.state.name == "Control" and host.club.store.slot == 1, "localized registration retains exact team name")
	for page: String in ["sponsors", "hangar", "events", "calendar", "loan", "works", "market"]:
		_click(host.view.buttons["page" + page])
		await _look(page)
	for i in WorkshopView.GROUPS.size():
		var category: String = WorkshopView.GROUPS.keys()[i]
		_check(host.view.buttons["index%d" % i].text.ends_with(Spanish.TEXT[category]),
			"translated Supply tab: " + category)
	_click(host.view.buttons.buycore)
	await _wait(4)
	var labels := host.view.find_children("*", "Label", true, false)
	_check(labels.any(func(label: Label) -> bool: return label.text.begins_with("Compra: Núcleo")),
		"Spanish purchase notice names the translated part")
	_click(host.view.buttons.kit)
	await _wait(4)
	_click(host.view.buttons.pagehome)
	await _wait(4)
	_click(host.view.buttons.edit)
	await _look("workshop")
	var ui := host.practice.workshop.ui
	_tap(KEY_P)
	_check(not ui.config.visible, "old workshop key removed")
	_tap(KEY_L)
	await _look("paint")
	_check(ui.config.visible and ui.config.fields.paint.has_focus(), "new paint key and focus")
	_joy(JOY_BUTTON_BACK)
	await _wait(3)
	_joy(JOY_BUTTON_LEFT_STICK)
	_joy(JOY_BUTTON_DPAD_RIGHT)
	_joy(JOY_BUTTON_DPAD_RIGHT)
	_check(ui.test.has_focus(), "remapped toolbar + D-pad reaches Test")
	_joy(JOY_BUTTON_RIGHT_STICK)
	await _wait(5)
	_check(not host.practice and host.club.plan().display_name == "Kickstand", "remapped save plan preserves identity")
	_click(host.view.buttons.pagescout)
	await _look("scout")
	_click(host.view.buttons.fight)
	bout = host.bout
	bout.controls.assign([3], false)
	await _wait(4)
	_joy(JOY_BUTTON_LEFT_STICK, 7)
	_joy(JOY_BUTTON_Y)
	_check(not paused, "unassigned pause and retired Y ignored")
	_joy(JOY_BUTTON_LEFT_STICK)
	await _look("pause")
	_joy(JOY_BUTTON_DPAD_DOWN, 7)
	_joy(JOY_BUTTON_START, 7)
	_check(paused and host.prompt.ui.buttons.resume.has_focus(), "remapped pause: other pad cannot forfeit")
	_joy(JOY_BUTTON_BACK)
	_check(not paused, "remapped cancel resumes")
	_tap(KEY_U)
	await _wait(4)
	_click(host.prompt.ui.buttons.forfeit)
	await _look("receipt")
	_check(host.club.state.bouts == 1 and "ABANDONO" in host.club.state.last.headline, "one localized receipt")
	L10n.use("en")
	var restored := CareerTeam.new()
	restored.resume()
	_check(restored.state == host.club.state, "receipt remains a snapshot after language switch")
	for path: String in guard:
		if path not in [host.club.store.path, host.club.store.mirror]:
			_check(FileAccess.get_file_as_bytes(path) == guard[path], "other slot intact: " + path)


func _look(title: String) -> void:
	await _wait(5)
	var bounds := root.get_visible_rect().grow(1.0)
	for node: Control in menu.find_children("*", "Control", true, false):
		if node.is_visible_in_tree() and node.get_viewport() == root and not bounds.encloses(node.get_global_rect()):
			_check(false, "%s overflow: %s %s" % [title, node.get_path(), node.get_global_rect()])
	if capture:
		await _capture("es-" + title)
