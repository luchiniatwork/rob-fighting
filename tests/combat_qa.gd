extends "res://tests/combat.gd"
## Reuse the event helpers, but run separate scenarios in the real match scene.
## godot --headless --path . --fixed-fps 60 --script res://tests/combat_qa.gd
## For PNGs in user:// replace --headless with --resolution 960x720 and append -- --capture.

const TICK := 1.0 / 60.0
var capture := "--capture" in OS.get_cmdline_user_args()


func _run() -> void:
	bout = SCENE.instantiate()
	bout.finished.connect(func(value: Dictionary) -> void: reports.append(value))
	bout.exit_requested.connect(func() -> void: exits += 1)
	root.add_child(bout)
	await _ai_fight()
	await _hotplug()
	await _rematch_inputs()
	await _horn()
	await _managed()
	bout.free()
	print("Combat QA: %d failed" % failed)
	quit(1 if failed else 0)


func _ai_fight() -> void:
	await _wait(10)
	_key(KEY_W)
	await _wait(32)
	var wedge := bout.fighters[1]
	_check(wedge.position.x < 2.0 and wedge.command.throttle > 0.5, "AI meets P1 head-on")
	await _wait(3) # Catch the rising nose before it sails over the shorter, open chassis.
	_tap(KEY_SPACE)
	await _wait(7)
	_key(KEY_W, false)
	await _wait(20)
	_check(wedge.position.y > 1.0 and _framed(), "live AI launch stays in view")
	if capture:
		await _capture("qa-ai-launch")
	await _wait(110)
	_check(wedge.basis.y.y < -0.9 and bout.immobilized[1] > 1.0, "overturned CPU is counted")
	if capture:
		await _capture("qa-ai-count")
		# Only shorten the rendered run; headless plays the entire KO.
		bout.immobilized[1] = CombatMatch.COUNT - 2 * TICK
		await _wait(4)
	else:
		await _wait(510)
	_check(reports.size() == 1 and bout.report.get("method") == "ko"
		and bout.report.get("winner") == 0 and wedge.freeze, "P1 beats CPU by KO")
	_tap(KEY_R)
	_check(not bout.local_versus and not is_instance_valid(wedge) and bout.report.is_empty()
		and reports.size() == 1 and reports[0].get("winner") == 0, "rematch preserves host report")


func _hotplug() -> void:
	_tap(KEY_TAB)
	_tap(KEY_V)
	await _wait(10)
	# Simulate connection notifications; they don't add devices to Godot's OS list.
	bout.controls.assign([], true)
	Input.joy_connection_changed.emit(7, true)
	Input.joy_connection_changed.emit(3, true)
	_pad(7, JOY_AXIS_LEFT_Y, -1.0)
	_key(KEY_D)
	await _wait(2)
	var left := bout.fighters[0]
	var right := bout.fighters[1]
	_check(left.command.steering > 0.9 and right.command.throttle > 0.9, "hotplug retains keyboard and first P2 pad")
	_button(3, JOY_BUTTON_A)
	Input.joy_connection_changed.emit(3, false)
	_button(3, JOY_BUTTON_Y)
	_button(3, JOY_BUTTON_Y, false)
	_button(3, JOY_BUTTON_A, false)
	await _wait(2)
	_check(exits == 0 and left.reloading == 0.0 and right.command.throttle > 0.9,
		"lost pad cannot exit or leave a queued flip; P2 keeps driving")
	Input.joy_connection_changed.emit(3, true)
	_button(3, JOY_BUTTON_B)
	await _wait(2)
	_check(left.command.brake and not right.command.brake and not left.command.primary,
		"reconnect restores the vacant lane without replaying fire")
	bout.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await _wait(2)
	_check(not left.command.brake and left.command.steering == 0.0 and right.command.throttle == 0.0,
		"focus loss clears held keyboard, button and stick")
	_key(KEY_D, false)
	_button(3, JOY_BUTTON_B, false)
	_pad(7, JOY_AXIS_LEFT_Y, 0.0)
	left.position = Vector3(-8.6, 0.5, 5.5)
	right.position = Vector3(8.6, 0.5, -5.5)
	await _wait(5)
	_check(_framed(), "steady camera covers opposite corners after focus loss")
	if capture:
		await _capture("qa-dual-steady")
	_button(7, JOY_BUTTON_START)
	_button(7, JOY_BUTTON_START, false)
	bout.controls.assign([], true)
	Input.joy_connection_changed.emit(3, true)
	_button(3, JOY_BUTTON_DPAD_UP)
	await _wait(3)
	_check(not is_instance_valid(left) and bout.camera.reduced_motion and bout.local_versus
		and bout.fighters[0].command.throttle == 0.0 and bout.fighters[1].command.throttle > 0.9,
		"Start keeps mode and camera; sole reconnect drives P2")
	_button(3, JOY_BUTTON_DPAD_UP, false)
	_button(3, JOY_BUTTON_Y)
	_button(3, JOY_BUTTON_Y, false)
	_check(exits == 1, "assigned pad requests exit exactly once")


func _rematch_inputs() -> void:
	bout.controls.assign([], true)
	Input.joy_connection_changed.emit(7, true)
	Input.joy_connection_changed.emit(3, true)
	_pad(7, JOY_AXIS_LEFT_Y, -1.0)
	_key(KEY_W)
	_tap(KEY_SPACE)
	_tap(KEY_R)
	await _wait(12)
	var left := bout.fighters[0]
	_check(left.command.throttle > 0.9 and left.position.x > -4.0,
		"holding W across a restart drives the new robot")
	_check(bout.controls.pads == [3, 7] and bout.fighters[1].command.throttle > 0.9,
		"rematch preserves hotplug ownership and held stick")
	_check(left.reloading == 0.0, "a queued tap does not fire in the next round")
	_key(KEY_W, false)
	_pad(7, JOY_AXIS_LEFT_Y, 0.0)
	bout.controls.assign([3, 7], true)
	_tap(KEY_SPACE)
	Input.joy_connection_changed.emit(3, false)
	await _wait(2)
	_check(left.reloading > 2.0, "losing a pad preserves a queued keyboard flip")
	Input.joy_connection_changed.emit(7, false)


func _managed() -> void:
	bout.free()
	bout = SCENE.instantiate()
	bout.managed_round = true
	bout.exit_requested.connect(func() -> void: exits += 1)
	root.add_child(bout)
	bout.controls.assign([7], false)
	var entrant := bout.fighters[0]
	await _wait(8)
	_tap(KEY_R)
	_button(7, JOY_BUTTON_BACK)
	_button(7, JOY_BUTTON_BACK, false)
	_check(not bout.local_versus and is_instance_valid(entrant), "hosted round prevents restart and player swaps")
	bout.time_left = TICK
	await _wait(3)
	_tap(KEY_TAB)
	_button(7, JOY_BUTTON_START)
	_button(7, JOY_BUTTON_START, false)
	_check(not bout.report.is_empty() and is_instance_valid(entrant), "hosted decision survives keyboard and pad shortcuts")
	var previous := exits
	_tap(KEY_ESCAPE)
	_check(exits == previous + 1, "host controls the transition after a result")


func _horn() -> void:
	for ticks_left in [1, 2]:
		_tap(KEY_R)
		await _wait(10)
		var left := bout.fighters[0]
		_invert(left)
		await _wait(20)
		_check(not left.mobile and bout.fighters[1].mobile, "only P1 lacks traction")
		bout.immobilized[0] = CombatMatch.COUNT - ticks_left * TICK
		bout.time_left = TICK
		var previous := reports.size()
		await _wait(3)
		_check(reports.size() == previous + 1 and bout.time_left == 0.0, "one result at the horn")
		if ticks_left == 1:
			_check(bout.report.get("method") == "ko" and bout.report.get("winner") == 1
				and bout.report.get("ballots") == [], "KO on the last tick outranks judging")
		else:
			_check(bout.report.get("method") == "decision" and bout.report.get("ballots", []).size() == 3,
				"count one tick short still goes to three judges")
			if capture:
				await _capture("qa-horn")
