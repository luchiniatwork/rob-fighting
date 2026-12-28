extends SceneTree
## godot --headless --path . --fixed-fps 60 --script res://tests/combat.gd
## Omit --headless and append -- --capture for a short rendered run. PNGs
## go to user://, never the project. Pad events are simulated in both modes.
const SCENE := preload("res://combat/match.tscn")

var bout: CombatMatch
var failed := 0
var reports: Array[Dictionary] = []
var exits := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, subject: String) -> void:
	if condition:
		print("PASS  ", subject)
	else:
		failed += 1
		push_error("FAIL  " + subject)


func _key(code: Key, down := true) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _tap(code: Key) -> void:
	_key(code)
	_key(code, false)


func _pad(device: int, axis: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = device
	event.axis = axis
	event.axis_value = value
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _button(device: int, code: JoyButton, down := true) -> void:
	var event := InputEventJoypadButton.new()
	event.device = device
	event.button_index = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _wait(ticks: int) -> void:
	for i in ticks:
		await physics_frame


func _run() -> void:
	bout = SCENE.instantiate()
	bout.finished.connect(func(value: Dictionary) -> void: reports.append(value))
	bout.exit_requested.connect(func() -> void: exits += 1)
	root.add_child(bout)
	_check(not bout.local_versus and bout.time_left == 180.0, "direct launch: 3:00 player vs AI")
	if "--capture" in OS.get_cmdline_user_args():
		await _render()
	else:
		await _drive()
		await _pads()
		await _flip()
		await _recovery()
		await _timeout()
		await _configured_match()
	bout.free()
	print("Combat checks: %d failed" % failed)
	quit(1 if failed else 0)


func _drive() -> void:
	await _wait(90)
	_check(bout.fighters[0].position.x < -5.0, "AI closes and pushes the player")
	_tap(KEY_TAB)
	_check(bout.local_versus, "Tab starts local versus")
	await _wait(660)
	_check(bout.report.is_empty() and bout.immobilized == [0.0, 0.0], "idle players are not counted out")
	var left := bout.fighters[0]
	var right := bout.fighters[1]
	_check(left.get_shape_owners().size() >= 6 and not left.freeze, "dynamic compound chassis")
	_key(KEY_UP)
	await _wait(23)
	_key(KEY_UP, false)
	_check(right.position.x < 3.4 and absf(left.position.x + 4.0) < 0.01, "keyboard P2 drives independently")
	_key(KEY_D)
	_key(KEY_M)
	await _wait(38)
	_key(KEY_D, false)
	_key(KEY_M, false)
	_check(left.basis.z.z < -0.6 and right.linear_velocity.length() < 0.4, "P1 steers while P2 brakes")
	_tap(KEY_R)
	await _wait(10)
	_key(KEY_W)
	# Brake on approach: a full-speed charge now scoops the wedge off
	# both of its wheels. This drill requires a *grounded* wall pin.
	await _wait(48)
	_key(KEY_F)
	await _wait(18)
	_key(KEY_F, false)
	await _wait(129)
	_key(KEY_W, false)
	_check(bout.fighters[1].position.x > 8.8 and bout.fighters[1].position.x < 10.0, "collision pushes wedge into solid perimeter")
	_check(bout.fighters[0].mobile and bout.fighters[1].mobile and bout.fighters[0].touching_rival(), "a wall pin alone does not start the count")
	_tap(KEY_R)
	await _wait(10)
	bout.fighters[0].position = Vector3(-8.8, 0.5, 5.5)
	bout.fighters[1].position = Vector3(8.8, 1.8, -5.5)
	await _wait(3)
	_check(_framed(), "camera frames both at opposite corners")
	_tap(KEY_V)
	await _wait(5)
	_check(bout.camera.reduced_motion and _framed(), "steady view keeps both in frame")
	_tap(KEY_V)


func _framed() -> bool:
	var viewport := root.get_visible_rect().size
	for body in bout.fighters:
		for shape in body.get_children():
			if shape is CollisionShape3D:
				var at: Vector2 = bout.camera.unproject_position(shape.global_position) / viewport
				if at.x < 0.02 or at.x > 0.98 or at.y < 0.12 or at.y > 0.88:
					return false
	return true


func _pads() -> void:
	_tap(KEY_R)
	await _wait(12)
	bout.controls.assign([3, 7], true)
	_pad(3, JOY_AXIS_LEFT_Y, -1.0)
	_pad(7, JOY_AXIS_LEFT_X, -1.0)
	_button(7, JOY_BUTTON_A)
	_button(9, JOY_BUTTON_BACK)
	await _wait(26)
	var left := bout.fighters[0]
	var right := bout.fighters[1]
	_check(bout.local_versus and left.position.x > -3.0 and absf(left.position.z) < 0.05, "first pad drives P1 only; unassigned pad ignored")
	_check(right.command.primary and not left.command.primary and absf(right.position.x - 4.0) < 0.05 and right.angular_velocity.y > 0.5, "second pad turns and fires P2 only")
	bout.controls.disconnect_pad(3)
	await _wait(2)
	_check(left.command.throttle == 0.0 and right.command.steering < -0.9, "disconnect clears only the lost device")
	bout.controls.connect_pad(9, true)
	_check(bout.controls.pads == [9, 7], "new pad fills a vacancy without displacing P2")
	_button(7, JOY_BUTTON_A, false)
	bout.controls.assign([7], true)
	_key(KEY_S)
	_pad(7, JOY_AXIS_LEFT_Y, -1.0)
	_pad(7, JOY_AXIS_LEFT_X, 0.1)
	await _wait(3)
	_check(left.command.throttle < -0.9 and right.command.throttle > 0.9 and is_zero_approx(right.command.steering), "keyboard plus single P2 pad; deadzone")
	_key(KEY_S, false)
	_pad(7, JOY_AXIS_LEFT_Y, 0.0)
	_button(7, JOY_BUTTON_START)
	_button(7, JOY_BUTTON_START, false)
	_check(bout.time_left > 179.9 and bout.local_versus, "pad Start restarts the same mode")


func _strike() -> void:
	await _wait(10)
	_key(KEY_W)
	# Fire on physical contact, not when the old padded strike box was in range.
	for i in 90:
		if bout.fighters[0].touching_rival():
			break
		await physics_frame
	_key(KEY_SPACE)
	await _wait(6)
	_key(KEY_W, false)
	_key(KEY_SPACE, false)
	await _wait(24)


func _flip() -> void:
	_tap(KEY_R)
	await _wait(12)
	_tap(KEY_SPACE)
	await _wait(2)
	_check(bout.fighters[0].reloading > 2.0 and bout.fighters[1].mobile, "out-of-reach strike spends a charge without hitting")
	_tap(KEY_R)
	await _strike()
	var target := bout.fighters[1]
	_check(target.position.y > 1.0 and not target.mobile and _framed(), "timed strike physically launches the opponent")
	var landing := 0.0
	for i in 95:
		await physics_frame
		landing = maxf(landing, target.landing_speed())
	_check(landing > 1.6 and target.landing_speed() < 0.1, "landing feedback distinguishes a hard fall from resting")
	_check(target.basis.y.y < -0.85 and bout.immobilized[1] > 1.0, "overturned wedge starts a count despite sliding")
	await _wait(460)
	_check(bout.report.is_empty() and bout.immobilized[1] > 9.0, "no early knockout")
	await _wait(45)
	_check(reports.size() == 1 and bout.report.get("method") == "ko" and bout.report.get("winner") == 0 and bout.report.get("ballots") == [], "ten-second KO, once, without judging")
	_tap(KEY_R)
	_check(bout.report.is_empty() and bout.time_left == 180.0 and bout.fighters[0].reloading == 0.0, "restart restores fresh fighters and clock")
	await _strike()
	_check(bout.fighters[1].position.y > 1.0, "repeat the launch after a rematch")


func _invert(body: Fighter) -> void:
	body.position.y = 0.45
	body.rotation.z = PI


func _recovery() -> void:
	_tap(KEY_R)
	await _wait(10)
	var left := bout.fighters[0]
	_invert(left)
	await _wait(150)
	_check(bout.immobilized[0] > 2.0, "inverted flipper is counted")
	_key(KEY_SPACE)
	await _wait(4)
	_key(KEY_SPACE, false)
	await _wait(115)
	_check(left.mobile and bout.immobilized[0] == 0.0, "self-right restores grip and clears count")
	left.position.y = -4
	await _wait(35)
	_check(left.position.y > 0.2 and left.mobile and bout.time_left < 175.5, "out-of-bounds rescue without resetting time")
	_tap(KEY_R)
	await _wait(15)
	for body in bout.fighters:
		_invert(body)
	await _wait(620)
	_check(bout.report.get("method") == "double_ko" and bout.report.get("winner") == -1, "simultaneous count-outs draw")


func _timeout() -> void:
	_tap(KEY_R)
	await _wait(10)
	_key(KEY_W)
	await _wait(19)
	_key(KEY_W, false)
	await _wait(60 * 180 - 35)
	_check(bout.report.is_empty() and bout.time_left < 0.2, "clock runs a full 180 seconds")
	await _wait(12)
	_check(bout.report.get("method") == "decision" and bout.report.get("winner") == 0 and bout.report.get("ballots", []).size() == 3, "timeout uses three votes, not a KO")
	_tap(KEY_TAB)
	await _wait(3)
	_check(not bout.local_versus and bout.report.is_empty(), "Tab returns to AI play after timeout")
	_tap(KEY_ESCAPE)
	_check(exits == 1, "host receives exit_requested")


func _configured_match() -> void:
	bout.free()
	bout = SCENE.instantiate()
	var custom := RobotSpec.new()
	custom.display_name = "Workshop"
	custom.top_speed = 3.0
	custom.mass = 25.0
	custom.center_of_mass = Vector3(0.02, -0.1, 0.0)
	custom.parts = [{"id": "axle-1"}]
	bout.configure(custom, RobotSpec.new(), true)
	root.add_child(bout)
	await _wait(12)
	var left := bout.fighters[0]
	_check(bout.local_versus and left.mass == 25.0 and left.center_of_mass == custom.center_of_mass, "configured before add_child; mass and balance applied")
	_key(KEY_W)
	_key(KEY_ENTER)
	await _wait(50)
	_key(KEY_W, false)
	_key(KEY_ENTER, false)
	_check(left.linear_velocity.length() < 3.1 and left.linear_velocity.length() > 2.2 and bout.fighters[1].reloading > 1.2, "custom speed and P2 active tool; empty parts accepted")
	_check(custom.parts == [{"id": "axle-1"}], "no writes to source parts")


func _capture(file: String) -> void:
	await RenderingServer.frame_post_draw
	var path := "user://combat-%s.png" % file
	_check(root.get_texture().get_image().save_png(path) == OK, ProjectSettings.globalize_path(path))


func _render() -> void:
	await _wait(5)
	await _capture("start")
	_tap(KEY_TAB)
	await _strike()
	_check(_framed() and bout.fighters[1].position.y > 1.0, "rendered local launch")
	await _capture("strike")
	await _wait(110)
	await _capture("count")
	bout.immobilized[1] = 9.95
	await _wait(6)
	await _capture("result")
	_tap(KEY_R)
	_tap(KEY_V)
	await _wait(30)
	bout.controls.assign([3, 7], true)
	bout.get_node("HUD").legend(bout.controls.pads, true)
	await _capture("steady")
	bout.time_left = 0.035
	await _wait(5)
	await _capture("decision")
