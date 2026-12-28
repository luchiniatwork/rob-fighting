class_name ReplayViewer
extends Node3D
## The result card owns entry/exit. This viewer never creates a physics body,
## runs a weapon or dispatches a gameplay signal. Seeking only paints a frame.
var tape: ReplayTape
var models: Array[ReplayModel] = []
var playing := false
var speed := 1.0
var cursor := 0.0
var _from := 0
var _to := 0
var _marks: Array[int]
var _clip := -1
var _arena: FoundryArena
var _camera: FightCamera
var _return_view: Transform3D
var _tags: Array[Label] = []
var _names: Array[String] = ["P1", "CPU"]
var _status := Label.new()
var _incident := Label.new()
var _rail := ColorRect.new()
var _progress := ColorRect.new()
var _last := -1


func open(recording: ReplayTape, specs: Array[RobotSpec], arena: FoundryArena,
		camera: FightCamera, local: bool, markers: bool, slow: bool) -> void:
	tape = recording
	_arena = arena
	_camera = camera
	_return_view = camera.global_transform
	_marks = tape.highlights()
	if local:
		_names[1] = "P2"
	for slot in 2:
		var model := ReplayModel.new()
		models.append(model)
		add_child(model)
		model.build(specs[slot], slot, arena.high_quality)
	_build_hud(markers)
	if slow:
		_highlight()
	else:
		_full()


func restore() -> void:
	_camera.global_transform = _return_view
	for gate in _arena.sliders:
		gate.model.transform = Transform3D.IDENTITY
	var last := tape.frame(tape.size() - 1)
	for i in _arena.devices.size():
		_arena.devices[i].display_pose(last.hazards[i])


func handle(command: String) -> void:
	if command == "highlight":
		_highlight()
	elif command == "full":
		_full()
	elif command == "replay":
		speed = 0.25 if speed == 1.0 else 1.0
	elif command == "play":
		if cursor >= _to:
			cursor = _from
			playing = true
		else:
			playing = not playing
	elif command == "previous":
		cursor = maxf(_from, cursor - 1.0 / tape.step)
	elif command == "next":
		cursor = minf(_to, cursor + 1.0 / tape.step)
	_paint()


func _full() -> void:
	_clip = -1
	_from = 0
	_to = tape.size() - 1
	cursor = _from
	speed = 1.0
	playing = true
	_paint()


func _highlight() -> void:
	_clip = (_clip + 1) % _marks.size()
	_from = maxi(0, _marks[_clip] - roundi(1.35 / tape.step))
	_to = mini(tape.size() - 1, _marks[_clip] + roundi(1.05 / tape.step))
	cursor = _from
	speed = 0.25
	playing = true
	_paint()


func _process(delta: float) -> void:
	if playing:
		cursor = minf(_to, cursor + speed * delta / tape.step)
		_paint()


func _paint() -> void:
	var index := floori(cursor)
	if cursor >= _to:
		playing = false
	var sample := tape.frame(index)
	var title := L10n.t("INSTANT REPLAY") if _clip < 0 else L10n.t("HIGHLIGHT  %d / %d") % [_clip + 1, _marks.size()]
	var mode := "1×" if speed == 1.0 else "¼×"
	if not playing:
		mode += L10n.t("   /   END · %s to repeat") % [Bindings.hint("play")] if index == _to else L10n.t("   /   PAUSED")
	_status.text = "%s      ·      %.2f s      ·      %s" % [title, sample.elapsed, mode]
	_progress.anchor_right = float(index + 1) / tape.size()
	if index == _last:
		return
	_last = index
	if _camera.reduced_motion:
		# Even a recording made in Follow may be watched in Steady. No
		# recorded recoil, snap zooms, footplate dust or flashing effects.
		var aspect := get_viewport().get_visible_rect().size.aspect()
		_camera.global_position = _camera.global_basis.z * maxf(22.5, 36.0 / aspect)
	else:
		_camera.global_transform = sample.camera
	for slot in 2:
		var bot := sample.bots[slot]
		models[slot].show_pose(bot, _camera.reduced_motion)
		if _arena.high_quality:
			models[slot].layout.reflect_rival(sample.bots[1 - slot].chassis.origin, FighterSkin.COLORS[1 - slot])
		var tag := _tags[slot]
		var pixel := _camera.unproject_position(bot.chassis.origin + _camera.global_basis.y * 1.2)
		tag.position = pixel - Vector2(tag.size.x / 2, tag.size.y)
	if _tags[0].get_rect().intersects(_tags[1].get_rect()):
		_tags[0].position.x -= _tags[0].size.x * 0.6
		_tags[1].position.x += _tags[1].size.x * 0.6
	for i in _arena.sliders.size():
		_arena.sliders[i].model.global_transform = sample.gates[i]
	for i in _arena.devices.size():
		var pose := sample.hazards[i]
		if _camera.reduced_motion and _arena.devices[i] is SideDrum:
			pose.x = 0.0
		_arena.devices[i].display_pose(pose)
	_incident.text = _caption(index)


func _caption(index: int) -> String:
	for i in range(index, maxi(-1, index - ceili(0.7 / tape.step)), -1):
		var labels := PackedStringArray()
		for event in tape.frame(i).events:
			var message := "%s   /   %s" % [_names[event.victim], L10n.t(event.kind).to_upper()]
			if event.damage > 0:
				message += "   −%.1f" % event.damage
			if not event.broken.is_empty():
				message += L10n.t("   LOST: ") + ", ".join(event.broken)
			labels.append(message)
		if not labels.is_empty():
			return "       ·       ".join(labels)
	return L10n.t("Recorded poses   /   No live play")


func _build_hud(markers: bool) -> void:
	var hud := CanvasLayer.new()
	add_child(hud)
	var screen := Control.new()
	hud.add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for slot in 2:
		var tag := Label.new()
		tag.text = _names[slot]
		tag.add_theme_stylebox_override("normal", WorkshopView._box(FightHud.INK, FightHud.TEAM[slot], 4))
		tag.visible = markers
		screen.add_child(tag)
		_tags.append(tag)
	var top := ColorRect.new()
	screen.add_child(top)
	top.color = FightHud.INK
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_bottom = 78
	_line(top, _status, 6, 21, FightHud.HOT)
	_line(top, _incident, 39, 17, Color.WHITE)
	var bottom := ColorRect.new()
	screen.add_child(bottom)
	bottom.color = FightHud.INK
	bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_top = -80
	bottom.add_child(_rail)
	_rail.color = Color("415166")
	_rail.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_rail.offset_bottom = 6
	_rail.add_child(_progress)
	_progress.color = WorkshopView.MINT
	_progress.anchor_bottom = 1
	for mark in _marks:
		var tick := ColorRect.new()
		_rail.add_child(tick)
		tick.color = FightHud.HOT
		tick.anchor_left = float(mark) / tape.size()
		tick.anchor_right = tick.anchor_left
		tick.offset_right = 3
		tick.offset_bottom = 10
	var keys := Label.new()
	_line(bottom, keys, 13, 18, Color.WHITE)
	keys.text = L10n.t("%s   Pause or play       %s / %s   Skip 1 s       %s   Speed       %s   Next highlight") % [Bindings.hint("play"), Bindings.hint("previous"), Bindings.hint("next"), Bindings.hint("replay"), Bindings.hint("highlight")]
	var back := Label.new()
	_line(bottom, back, 43, 17, FightHud.MUTED)
	back.text = L10n.t("%s   Full recording         %s   Return to result") % [Bindings.hint("full"), Bindings.hint("leave")]


func _line(parent: Control, label: Label, y: float, size_px: int, tint: Color) -> void:
	parent.add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	label.offset_top = y
	label.offset_bottom = y + 30
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.add_theme_font_size_override("font_size", size_px)
	label.add_theme_color_override("font_color", tint)
