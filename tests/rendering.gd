extends "res://tests/free_flow.gd"
## Use a clean XDG_DATA_HOME. On a display add -- --capture at fixed 60 Hz.
## The comparison poses are staged. All damage goes through Fighter.receive.


func _run() -> void:
	if FileAccess.file_exists(FreeSettings.PATH) or FileAccess.file_exists(PROFILE):
		push_error("Use fresh XDG_DATA_HOME")
		quit(1)
		return
	await _options()
	for high in [false, true]:
		for venue in FoundryArena.NAMES.size():
			await _compare(venue, high)
		await _effects(high)
	print("Rendering: %d failed" % failed)
	quit(1 if failed else 0)


func _options() -> void:
	menu = load("res://core/main_menu.tscn").instantiate()
	root.add_child(menu)
	await _screen("components")
	_click(_node("Settings"))
	await _wait(4)
	for i in 3:
		_tap(KEY_DOWN)
	var graphics := _node("Graphics") as OptionButton
	_check(graphics.has_focus() and graphics.selected == 0, "keyboard reaches Low graphics")
	_joy(JOY_BUTTON_A)
	await _wait(4)
	_check(graphics.get_popup().visible, "pad opens quality popup")
	await process_frame
	_button(3, JOY_BUTTON_DPAD_DOWN)
	await _wait(4)
	_button(3, JOY_BUTTON_DPAD_DOWN, false)
	await _wait(3)
	_check(graphics.get_popup().get_focused_item() == 1, "pad reaches High")
	_joy(JOY_BUTTON_A)
	await _screen("graphics")
	_check(graphics.selected == 1 and FreeSettings.new().high_quality, "controller selects and persists High")
	_tap(KEY_ESCAPE)
	await _wait(3)
	_click(_node("School"))
	await _wait(4)
	_tap(KEY_ENTER)
	await _wait(6)
	_check(menu.bout.arena.high_quality and menu.bout._skins[0].high_quality, "lesson uses saved arena and skin preset")
	_tap(KEY_ESCAPE)
	await _wait(4)
	menu.free()
	await process_frame


func _start(venue: int, high: bool) -> void:
	bout = SCENE.instantiate()
	var other := RobotAssembly.build(RobotBlueprint.starter())
	# As in the career garage, fit a used part before building the fighter.
	other.parts[1].armor *= 0.75
	bout.configure(RobotAssembly.build(RobotBlueprint.starter("saw")), other, true)
	bout.venue = venue
	bout.hazards = true
	bout.drums = true
	bout.set_presentation(false, false, 0, true, high)
	root.add_child(bout)
	await _wait(8)


func _part(body: Fighter, definition: String) -> RobotCondition.Module:
	for item in body.condition.modules.values():
		if item.data.definition == definition:
			return item
	return null


func _hit(body: Fighter, item: RobotCondition.Module, amount: float, source := "hammer") -> void:
	var hit := CombatImpact.new(source, body.to_global(item.pose.origin), -body.global_basis.y, amount)
	var result := body.receive(hit)
	_check(item.data.id in result.parts, "localized " + source + " hit on " + item.data.definition)


func _compare(venue: int, high: bool) -> void:
	await _start(venue, high)
	var tag: String = FoundryArena.NAMES[venue] + ("-high" if high else "-low")
	var skin := bout._skins[0]
	var layout := skin.layout
	var body := bout.fighters[0]
	var world := bout.arena.find_children("*", "WorldEnvironment", true, false)[0] as WorldEnvironment
	var crowd := bout.arena.find_child("Spectators", true, false) as MultiMeshInstance3D
	_check(world.environment.adjustment_enabled == high and world.environment.glow_enabled == high
		and (crowd.multimesh.instance_count > 100) == high, tag + " lighting and gallery budget")
	_check(layout._finish.get_shader_parameter("reflect_rig") == high
		and layout._finish.get_shader_parameter("tooling").get_width() == 128, tag + " mapped components")
	_check(layout.by_id.size() == body.condition.modules.size() and layout._groups.values().all(
		func(group: Array) -> bool: return not group.is_empty()), "one render group hierarchy per module")
	_check(bout._skins[1]._tears.size() == 1 and bout._skins[1]._effects.traces.is_empty(),
		"installed wear is visible without a fresh fire")
	# Force the widest shared-camera fit with both fighters near opposite
	# corners. Keep the real HUD, team labels and all six active hazards.
	_tap(KEY_V)
	for slot in 2:
		var actor := bout.fighters[slot]
		actor.freeze = true
		actor.position = Vector3(-5.25, 0.35, 5.5) if slot == 0 else Vector3(5.25, 0.35, -5.5)
	bout.camera.frame(bout.fighters, 0.0, true)
	await _wait(3)
	var camera := bout.camera.global_transform
	var upright := body.transform
	_check(_framed() and bout.arena.devices.size() == 6 and bout._hud.markers, "wide framing and hazard set")
	if capture:
		await _capture(tag + "-intact")
	_invert(body)
	await _wait(3)
	_check(body.global_basis.y.y < -0.99 and _framed(), "underside in frame")
	if capture:
		await _capture(tag + "-flipped")
	body.transform = upright
	var pack := _part(body, "pack")
	var flank := _part(body, "composite")
	var drive := body.running_gear.wheels.back() as RobotCondition.Module
	_hit(body, pack, 19.0, "flame")
	_hit(body, flank, 48.0)
	_hit(body, drive, drive.remaining)
	await _wait(23)
	var scar := skin._tears[pack.data.id]
	_check(scar.exposed and scar.has_node("Lead1") and scar.get_parent() == layout.by_id[pack.data.id]
		and not skin._tears.has(_part(body, "core").data.id), "torn leads stay with the hit pack")
	_check(flank.bent and layout.by_id[flank.data.id].transform.is_equal_approx(flank.pose)
		and not layout.by_id[drive.data.id].visible, "bent flank follows collision pose; broken drive gone")
	_check(camera.is_equal_approx(bout.camera.global_transform) and skin._effects.traces.is_empty(),
		"Steady comparison holds camera and suppresses moving effects")
	if capture:
		await _capture(tag + "-damaged")
	bout.free()
	await process_frame


func _effects(high: bool) -> void:
	await _start(0, high)
	var skin := bout._skins[0]
	var body := bout.fighters[0]
	var fx := skin._effects
	var tag := "high" if high else "low"
	_key(KEY_W)
	for i in 19:
		await process_frame
		if not fx.traces.is_empty():
			break
	_check(fx.find_child("Dust*", true, false) != null and fx.traces.all(func(t: ModuleEffects.Trace) -> bool:
		var contact := body.condition.modules[t.id].contact
		return t.mesh.global_position.distance_to(contact) < 0.2),
		"loaded wheel dust starts at its world-space contact")
	await _wait(8)
	_key(KEY_W, false)
	if capture:
		await _capture(tag + "-dust")
	_tap(KEY_R)
	await _wait(5)
	skin = bout._skins[0]
	fx = skin._effects
	body = bout.fighters[0]
	var pack := _part(body, "pack")
	_hit(body, pack, 19.0, "flame")
	_key(KEY_E)
	await _wait(16)
	var jet := _part(body, "flame")
	var plume := skin.layout.by_id[jet.data.id].get_node("Jet") as Node3D
	_check(plume.visible and fx.find_child("Smoke*", true, false) and fx.find_child("Fire*", true, false),
		"plume reach and localized smoke and fire")
	var tear := skin._tears[pack.data.id]
	_check(fx.traces.all(func(t: ModuleEffects.Trace) -> bool:
		return t.mesh.global_position.distance_to(tear.global_position) < 0.6 and t.id == pack.data.id),
		"active smoke and fire originate at the struck pack")
	if capture:
		await _capture(tag + "-heat")
	for i in 48:
		if fx.find_child("Arc*", true, false):
			break
		await process_frame
	_check(fx.find_child("Arc*", true, false) != null and fx.traces.size() <= (18 if high else 8),
		"bounded electrical discharge on live torn leads")
	if capture:
		await _capture(tag + "-arc")
	_key(KEY_E, false)
	_hit(body, jet, jet.remaining)
	_hit(body, pack, pack.remaining)
	_check(body.debris.size() == 2 and fx.traces.is_empty(), "breaking parts clears live effects immediately")
	for scrap in body.debris:
		_check(not scrap.has_node("Jet") and not scrap.find_child("Arc*", true, false)
			and scrap.find_children("*", "Sprite3D", true, false).is_empty(), "no stale FX on " + scrap.part_id)
	_tap(KEY_R)
	await _wait(5)
	skin = bout._skins[0]
	body = bout.fighters[0]
	pack = _part(body, "pack")
	_check(skin._tears.is_empty() and skin.layout._worn.is_empty(), "restart clears visual damage")
	_hit(body, pack, 19.0, "flame")
	await _wait(11)
	_tap(KEY_V)
	await _wait(3)
	_check(skin._effects.traces.is_empty() and skin._tears[pack.data.id].exposed,
		"switch to Steady cancels ongoing emissions, keeps damage")
	bout.free()
	await process_frame
