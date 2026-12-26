extends SceneTree
## Exercise the production scene with viewport key/pointer events. Run with
## -- --capture under a real display to write diagnostic frames to user://.

var workshop: Workshop
var ui: WorkshopView
var failures := 0
var requests: Array[RobotSpec] = []
var exits := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for slot in [1, 2, 3]:
		if FileAccess.file_exists("user://workshop_%d.json" % slot):
			push_error("Use a fresh XDG_DATA_HOME for tests")
			quit(1)
			return
	workshop = load("res://workshop/workshop.tscn").instantiate()
	root.add_child(workshop)
	current_scene = workshop
	ui = workshop.ui
	workshop.test_requested.connect(func(spec: RobotSpec): requests.append(spec))
	workshop.exit_requested.connect(func(): exits += 1)
	await process_frame
	await process_frame
	await _capture("start")
	var original := workshop.get_blueprint().to_dict()
	_click(ui.test)
	_click(ui.save)
	_expect(requests.size() == 1 and requests[0].weapon == &"flipper", "Test button emits spec")
	_expect(BlueprintStore.load_slot(1) != null, "Save from UI")
	_click(ui.palette.rail)
	_key(KEY_ENTER)
	_expect(workshop.get_blueprint().to_dict() == original and "overlap" in ui.message.text, "Reject overlap without edit")
	_expect("C3" in ui.message.text, "Error matches the labelled grid")
	for key in [KEY_RIGHT, KEY_RIGHT, KEY_RIGHT, KEY_UP, KEY_UP, KEY_R, KEY_ENTER]:
		_key(key)
	var fitted := workshop.get_blueprint().part_at(Vector2i(5, 1))
	_expect(fitted.get("definition") == "rail" and fitted.get("turns") == 1, "Navigate, rotate and fit via keyboard")
	_key(KEY_R)
	_expect("beyond" in ui.message.text, "Invalid turn refused")
	_key(KEY_V)
	await process_frame
	await _capture("angle")
	_key(KEY_V)
	await process_frame
	_click_cell(Vector2i(5, 0), MOUSE_BUTTON_RIGHT)
	_expect(workshop.get_blueprint().parts.size() == original.parts.size(), "Pointer removal")
	_click(ui.palette.brace)
	var before := workshop.get_blueprint().to_dict()
	_click_cell(Vector2i(0, 6))
	_expect("disconnected" in ui.message.text and workshop.get_blueprint().to_dict() == before, "Reject isolated part")
	_click(ui.categories[4])
	await process_frame
	_click(ui.palette.bulkhead)
	_click_cell(Vector2i(1, 6))
	before = workshop.get_blueprint().to_dict()
	_click(ui.palette.bulkhead)
	_click_cell(Vector2i(3, 6))
	_expect("Overweight" in ui.message.text and workshop.get_blueprint().to_dict() == before, "Reject excess mass")
	_key(KEY_Z, true)
	_click(ui.categories[0])
	await process_frame
	_click(ui.palette.brace)
	_click_cell(Vector2i(1, 5))
	_expect(workshop.get_blueprint().part_at(Vector2i(1, 5)).get("definition") == "brace", "Pointer placement")
	_click_cell(Vector2i(2, 0))
	_key(KEY_X)
	_expect(ui.test.disabled and ui.save.disabled, "Block incomplete assembly")
	_key(KEY_Z, true)
	_expect(not ui.test.disabled, "Undo missing weapon")
	_click(ui.load_build)
	_expect(workshop.get_blueprint().to_dict() == original, "Restore saved slot")
	ui.preset.item_selected.emit(2)
	ui.slot.select(1)
	_click(ui.save)
	_click(ui.test)
	_expect(requests.size() == 2 and requests[1].weapon == &"wedge", "Distinct wedge request")
	ui.preset.item_selected.emit(3)
	await process_frame
	ui.deck.move_cursor(Vector2i(2, 0))
	_key(KEY_ENTER)
	await process_frame
	_expect(ui.sockets[0].visible, "Mount exposes pivot")
	_click(ui.sockets[0])
	await process_frame
	_expect(ui.sockets[1].visible, "Inspect two named sockets")
	await _capture("fork")
	_click(ui.sockets[1])
	_key(KEY_G)
	var draft := workshop.get_blueprint()
	var host: String = draft.part_at(Vector2i(2, 0)).id
	var arm: String = draft.occupant(host, "pivot").get("id", "missing")
	_expect(draft.occupant(arm, "right").get("group") == 2, "Change individual trigger")
	_key(KEY_X)
	await process_frame
	_click(ui.sockets[1])
	await process_frame
	before = workshop.get_blueprint().to_dict()
	_click(ui.palette.fork)
	_expect("incompatible" in ui.message.text and workshop.get_blueprint().to_dict() == before, "Reject nested arm")
	_click(ui.palette.saw)
	draft = workshop.get_blueprint()
	_expect(draft.occupant(arm, "right").get("definition") == "saw", "Refit fork payload")
	var spec := RobotAssembly.build(draft)
	if spec != null:
		var visual := RobotVisuals.build(spec)
		if visual.by_id.has(arm) and not draft.occupant(arm, "left").is_empty():
			var left: String = draft.occupant(arm, "left").id
			_expect(visual.by_id[left].get_parent() == visual.by_id[arm], "Parent carries saw visual")
		visual.free()
	else:
		_expect(false, "Edited socket build is valid")
	ui.slot.select(1)
	_click(ui.load_build)
	_expect(workshop.get_blueprint().display_name == RobotBlueprint.PRESETS.wedge, "Second slot reload")
	ui.slot.select(2)
	_click(ui.load_build)
	_expect(workshop.get_blueprint().display_name == RobotBlueprint.PRESETS.wedge, "Missing save preserves draft")
	ui.preset.item_selected.emit(RobotBlueprint.PRESETS.size() + 1)
	_expect(workshop.get_blueprint().parts.is_empty() and ui.test.disabled, "Start from an empty deck")
	# The preset is just a list of ordinary components: rebuild it with the rack.
	for entry in RobotBlueprint.starter().parts:
		for i in WorkshopView.GROUPS.size():
			if entry.definition in WorkshopView.GROUPS.values()[i]:
				_click(ui.categories[i])
				break
		await process_frame
		_click(ui.palette[entry.definition])
		_click_cell(Vector2i(entry.x, entry.y))
	_expect(workshop.get_blueprint().parts == original.parts and not ui.test.disabled, "Rebuild flipper from scratch")
	var source := RobotBlueprint.starter()
	workshop.set_blueprint(source)
	source.parts.clear()
	_expect(not workshop.get_blueprint().parts.is_empty(), "No incoming alias")
	_key(KEY_V)
	_key(KEY_E)
	await process_frame
	await _capture("place")
	_key(KEY_ESCAPE)
	_key(KEY_ESCAPE)
	_expect(exits == 1, "Cancel, then exit")
	for slot in [1, 2]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://workshop_%d.json" % slot))
	print("Workshop scene: %d failures" % failures)
	quit(1 if failures else 0)


func _capture(label: String) -> void:
	if "--capture" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		var path := "user://%s.png" % label
		root.get_texture().get_image().save_png(path)
		print(ProjectSettings.globalize_path(path))


func _key(key: Key, ctrl: bool = false) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.pressed = pressed
		event.ctrl_pressed = ctrl
		root.push_input(event, true)


func _click(button: Button) -> void:
	_mouse(button.get_global_rect().get_center(), MOUSE_BUTTON_LEFT)


func _click_cell(cell: Vector2i, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	_mouse(ui.deck.global_position + ui.deck.screen_point(cell), button)


func _mouse(point: Vector2, button: MouseButton) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.button_index = button
		event.pressed = pressed
		root.push_input(event, true)


func _expect(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
