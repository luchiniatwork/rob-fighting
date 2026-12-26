extends "res://tests/combat.gd"

var capture := "--capture" in OS.get_cmdline_user_args()


func _run() -> void:
	var workshop: Workshop = load("res://workshop/workshop.tscn").instantiate()
	root.add_child(workshop)
	await _wait(4)
	var ui := workshop.ui
	var seen := {}
	for category in ui.categories:
		category.pressed.emit()
		await _wait(3)
		for id in ui.palette:
			var item := ui.palette[id]
			if item.visible:
				item.pressed.emit()
				seen[id] = true
				await _wait(2)
				_check(root.get_visible_rect().encloses(item.get_global_rect()) and item.button_pressed
					and root.get_visible_rect().encloses(ui.inspect.get_global_rect()), "select " + id)
	_check(seen.size() == PartCatalog.PARTS.size() and seen.size() >= 30, "complete catalog")
	ui.preset.item_selected.emit(4)
	ui.categories[3].pressed.emit()
	await _wait(3)
	if capture:
		await _capture("hammer-workshop")
	workshop.free()
	var draft := RobotBlueprint.starter("hammer")
	var pivot := draft.part_at(Vector2i(2, 0))
	var hammer := draft.occupant(pivot.id, "pivot")
	pivot.turns = 2
	_check("edge" in str(BlueprintValidator.check(draft).errors), "no swing through deck")
	pivot.turns = 0
	pivot.definition = "port"
	hammer.socket = "tip"
	_check("incompatible" in str(BlueprintValidator.check(draft).errors), "no hammer on light socket")
	pivot.definition = "mount"
	hammer.socket = "pivot"
	hammer.group = 2
	var parts := BlueprintValidator.check(draft)
	_check(parts.draw_w == 630 and parts.cost == 1136 and is_equal_approx(parts.mass_kg, 23.16), "mounted striker costs mass and power once")
	var weak := draft.copy()
	weak.part_at(Vector2i(2, 4)).definition = "cell"
	_check("Power shortfall" in str(BlueprintValidator.check(weak).errors), "mounted hammer has a real supply requirement")
	var framed := draft.copy()
	framed.place("spar", Vector2i(1, 6))
	_check(RobotAssembly.build(framed) != null, "box spar bridges three rear cells")
	await _fight(draft)
	var body := bout.fighters[0]
	var target := bout.fighters[1]
	var head := body.condition.modules[hammer.id]
	_tap(KEY_SPACE)
	await _wait(4)
	_check(head.stroke == 0, "independent trigger")
	_tap(KEY_E)
	await _wait(7)
	_check(head.stroke > 0.25 and "Hammer" in bout._hud._status(body), "tap commits swing with HUD")
	if capture:
		await _capture("hammer-strike")
	await _wait(30)
	_check(head.hits == 1 and bout._score.metrics[0].damage > 20, "swept overhead hit once")
	_tap(KEY_E)
	await _wait(18)
	_check(head.hits == 1, "cannot fire on return")
	var socket := body.condition.modules[pivot.id]
	body.condition.strike(socket.pose.origin, Vector3.DOWN, 100, "hammer")
	_check(not head.intact() and "LOST" in bout._hud._status(body), "disabled mount takes hammer offline")
	bout.free()
	await _fight(RobotBlueprint.starter("lifter"))
	body = bout.fighters[0]
	target = bout.fighters[1]
	var ramp := body.condition.ramp
	_key(KEY_W)
	await _wait(24)
	_key(KEY_SPACE)
	await _wait(42)
	_check(ramp.stroke == 1.0 and "100% up" in bout._hud._status(body), "hold at full travel")
	_check(ramp.hits == 1, "one tool hit per physical lift, not per frame")
	_check(target.position.y > 0.80 and not target.mobile, "physical cradle displaces opponent")
	if capture:
		await _capture("cradle-up")
	_key(KEY_SPACE, false)
	_key(KEY_W, false)
	await _wait(38)
	_check(ramp.stroke == 0.0 and ramp.pose.is_equal_approx(ramp.data.transform), "release returns blade to parked profile")
	body.condition.strike(ramp.pose.origin, Vector3.DOWN, 180, "hammer")
	_key(KEY_SPACE)
	await _wait(12)
	_check(not ramp.intact() and ramp.stroke == 0, "broken lift cannot raise")
	_key(KEY_SPACE, false)
	bout.free()
	print("Actuators: %d failed" % failed)
	quit(1 if failed else 0)


func _fight(draft: RobotBlueprint) -> void:
	bout = SCENE.instantiate()
	bout.configure(RobotAssembly.build(draft), RobotAssembly.build(RobotBlueprint.starter("hammer")), true)
	root.add_child(bout)
	var gap := 2.02 if draft.display_name == "Deadfall" else 2.9
	bout.fighters[0].position.x = -gap * 0.5
	bout.fighters[1].position.x = gap * 0.5
	await _wait(12)
