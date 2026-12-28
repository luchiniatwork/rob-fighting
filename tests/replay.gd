extends "res://tests/free_flow.gd"
## Real campaign and local results first. Controlled fixtures for the scrubbing,
## detachment, lifecycle and contact samples below. No engine time scaling.
var falls := 0
var impacts := 0
var machine_hits := 0
var changes: Array[bool] = []


func _run() -> void:
	if FileAccess.file_exists(PROFILE) or FileAccess.file_exists(CareerSave.MIRROR):
		push_error("Use fresh XDG_DATA_HOME")
		quit(1)
		return
	menu = MainMenu.new()
	root.add_child(menu)
	current_scene = menu
	await _wait(5)
	await _career_replay()
	var saved := _files()
	await _local_replay()
	menu.free()
	await _parts()
	await _machines()
	if not capture:
		await _limit()
	_check(saved == _files(), "free replays never write either career file")
	await _wait(28)
	print("Replay: %d failed" % failed)
	quit(1 if failed else 0)


func _files() -> Array:
	return [FileAccess.get_file_as_bytes(PROFILE), FileAccess.get_file_as_bytes(CareerSave.MIRROR)]


func _listen() -> void:
	reports.clear()
	changes.clear()
	impacts = 0
	machine_hits = 0
	falls = 0
	bout.finished.connect(func(report: Dictionary): reports.append(report))
	bout.pit_fall.connect(func(_slot: int, _point: Vector3): falls += 1)
	bout.impact.connect(func(_slot: int, _hit: CombatImpact, _result: Dictionary): impacts += 1)
	bout.hazard_hit.connect(func(_slot: int, _hit: CombatImpact, _result: Dictionary): machine_hits += 1)
	bout.replay_changed.connect(func(active: bool): changes.append(active))


func _career_replay() -> void:
	_click(_node("Career"))
	await _wait(4)
	var host := menu.get_node("Career") as Career
	for key in ["create", "pagesponsors", "signjack", "pagemarket", "kit", "pagescout", "fight"]:
		_click(host.view.buttons[key])
		await _wait(4)
	bout = host.bout
	_listen()
	await _wait(6)
	_key(KEY_W)
	await _wait(40)
	_tap(KEY_SPACE)
	await _wait(7)
	_key(KEY_W, false)
	_tap(KEY_P)
	_check(not bout.viewer and bout.report.is_empty(), "no replay or playback shortcut before a terminal result")
	if capture:
		RenderingServer.render_loop_enabled = false
	await _wait(660)
	if capture:
		RenderingServer.render_loop_enabled = true
	_check(bout.report.get("method") == "ko" and bout.report.winner == 0 and host.club.state.bouts == 1,
		"official AI qualifier won and settled through real controls")
	var paid := host.club.state.duplicate(true)
	var files := _files()
	var hits := impacts
	print("Official receipt: ", paid.last.prize, " + ", paid.last.fee, "; cash ", paid.cash, ", bouts ", paid.bouts)
	for pass_index in 2:
		_tap(KEY_H)
		var viewer := bout.viewer
		_check(viewer != null and viewer.speed == 0.25 and viewer._clip == 0, "quarter-speed event highlight")
		var mark := viewer._marks[0]
		await _wait((mark - viewer._from) * 4 + 25)
		_check("FLIPPER" in viewer._incident.text and viewer.models[1].global_position.y > 0.5,
			"recorded launch and caption, pass %d" % pass_index)
		if capture and not pass_index:
			await _capture("qualifier-highlight")
		_tap(KEY_ESCAPE)
		_check(not bout.viewer and not host.prompt and host.bout == bout, "close highlight to official result, not forfeit or debrief")
	_check(impacts == hits and reports.size() == 1 and host.club.state == paid and _files() == files,
		"two viewings neither replay damage nor settle twice")
	_tap(KEY_ESCAPE)
	await _wait(4)
	_check(not host.bout and host.view.page == "debrief" and host.club.state == paid and paid.last.fee == 85,
		"continue once to the original sponsor receipt")
	_click(host.view.buttons.exit)
	await _wait(5)


func _local_replay() -> void:
	_click(_node("Local"))
	await _wait(4)
	_select("Format", 1)
	_select("Terrain", 3)
	_select("Hazards", 3)
	_click(_node("Start"))
	bout = menu.bout
	_listen()
	bout.controls.assign([3, 7], true)
	await _wait(10)
	_pad(3, JOY_AXIS_LEFT_Y, -1.0)
	_button(7, JOY_BUTTON_X)
	await _wait(20)
	_check(bout.fighters[0].command.throttle == 1 and not bout.fighters[0].command.secondary
		and bout.fighters[1].command.secondary and bout.fighters[1].command.throttle == 0,
		"local pad 3 drives only P1; pad 7 owns P2")
	_button(7, JOY_BUTTON_X, false)
	await _wait(50)
	_pad(3, JOY_AXIS_LEFT_Y, 0.0)
	_key(KEY_F)
	await _wait(110)
	_key(KEY_F, false)
	_check(bout.report.get("method") == "pit_ko" and bout.report.winner == 0 and bout.report.ballots == []
		and falls == 1 and bout.report.fallen == [false, true], "pad push then keyboard brake: physical pit KO, not judging")
	var tape := bout.tape
	var last := tape.frame(tape.size() - 1)
	print("Pit KO at ", bout.report.elapsed, " s / ", tape.size(), " frames. Final ", last.bots[1].chassis.origin)
	var before := _state()
	if capture:
		await _capture("pit-verdict")
	_joy(JOY_BUTTON_X, 9)
	_check(not bout.viewer, "unassigned device cannot open replay")
	_joy(JOY_BUTTON_X, 7)
	var viewer := bout.viewer
	_check(viewer != null and viewer.speed == 1 and not bout._hud.visible and not bout.fighters[0].visible,
		"P2 opens full-speed replay with live actors hidden")
	_check(viewer.find_children("*", "CollisionObject3D", true, false).is_empty(), "viewer contains no physics bodies")
	await _wait(20)
	_joy(JOY_BUTTON_A, 3)
	var stopped := viewer.cursor
	await _wait(5)
	var index := floori(stopped)
	_check(stopped == viewer.cursor and index in range(18, 22), "P1 pauses a normal-speed recording")
	_check(viewer.models[0].global_transform.is_equal_approx(tape.frame(index).bots[0].chassis)
		and bout.arena.sliders[0].model.global_transform.is_equal_approx(tape.frame(index).gates[0])
		and bout.arena.sliders[0].global_transform.is_equal_approx(last.gates[0]), "painted bot and moving gate, frozen collision frame")
	_joy(JOY_BUTTON_DPAD_RIGHT, 7)
	_check(is_equal_approx(viewer.cursor - stopped, 60.0), "D-pad scrubs one second")
	_tap(KEY_P)
	_tap(KEY_SPACE)
	await _wait(20)
	_check(viewer.speed == 0.25 and absf(viewer.cursor - stopped - 65.0) < 0.6, "20 ticks advance five recorded frames")
	_joy(JOY_BUTTON_RIGHT_SHOULDER, 3)
	_check(viewer._marks[0] == tape.size() - 1 and viewer._clip == 0, "slow highlight seeks the fall")
	_tap(KEY_R)
	_tap(KEY_TAB)
	await _wait(340)
	_check(not viewer.playing and viewer.cursor == tape.size() - 1 and "PIT FALL" in viewer._incident.text,
		"end holds on the recorded pit event")
	if capture:
		await _capture("pit-highlight")
	_joy(JOY_BUTTON_A, 3)
	await _wait(15)
	_check(viewer.playing and viewer.cursor < tape.size() - 1, "play repeats the same clip")
	_joy(JOY_BUTTON_Y, 7)
	_check(not bout.viewer and bout._hud.visible and bout.arena.sliders[0].model.transform == Transform3D.IDENTITY,
		"return restores result and hazard visuals")
	_tap(KEY_V)
	_tap(KEY_H)
	var steady := bout.camera.global_transform
	_tap(KEY_RIGHT)
	await _wait(8)
	_check(bout.camera.global_transform == steady and bout.camera.reduced_motion, "Steady ignores recorded follow motion")
	_tap(KEY_ESCAPE)
	_check(changes == [true, false, true, false] and reports.size() == 1 and menu.series.wins == [1, 0]
		and menu.series.rounds == 1 and falls == 1 and _state() == before, "one verdict, no extra hits, wear, elapsed time or series wins")
	_tap(KEY_ESCAPE)
	await _wait(5)
	_check(_node("Next").has_focus() and menu.series.pads == [3, 7], "next round keeps host focus and seat order")
	_joy(JOY_BUTTON_A)
	await _wait(4)
	_check(menu.bout.tape != tape and menu.bout.tape.size() < 6 and menu.bout.report.is_empty(), "new bout, fresh tape")
	_tap(KEY_ESCAPE)
	await _wait(4)


func _state() -> Array:
	return [bout.report.duplicate(true), bout.time_left, bout._score.metrics.duplicate(true),
		bout.fighters[0].condition.snapshot(), bout.fighters[1].condition.snapshot(),
		bout.fighters[0].global_transform, bout.fighters[1].global_transform, impacts, machine_hits]


func _parts() -> void:
	bout = SCENE.instantiate()
	bout.configure(RobotAssembly.build(RobotBlueprint.starter("clamp")),
		RobotAssembly.build(RobotBlueprint.starter("flipper")), true)
	root.add_child(bout)
	await _wait(20)
	var left := bout.fighters[0]
	var right := bout.fighters[1]
	var jaw := left.condition.tools[0]
	var blade := right.condition.ramp
	_key(KEY_SPACE)
	await _wait(10)
	_tap(KEY_ENTER)
	await _wait(11)
	var raised := bout.tape.size() - 1
	var links := jaw.frames.duplicate()
	var wheel := right.running_gear.wheels.front() as RobotCondition.Module
	for item in [jaw, blade, wheel]:
		var body := left if item == jaw else right
		var at: Vector3 = item.frames[0].origin if item == jaw else item.pose.origin
		body.condition.strike(at, Vector3.DOWN, item.remaining, "hammer")
	_key(KEY_SPACE, false)
	_key(KEY_DOWN)
	await _wait(16)
	_key(KEY_DOWN, false)
	var hub_pose: Transform3D = right.debris.back().get_node("Hub").transform
	var loose := bout.tape.size() - 1
	_check(not jaw.intact() and not blade.intact(), "controlled release of both articulated and raised tools")
	if capture:
		RenderingServer.render_loop_enabled = false
	await _wait(245)
	if capture:
		RenderingServer.render_loop_enabled = true
	bout.time_left = 0.01
	await _wait(4)
	_check(left.debris.is_empty() and right.debris.is_empty(), "real debris expired before playback")
	var snapshot := _state()
	_tap(KEY_P)
	var viewer := bout.viewer
	viewer.playing = false
	var jaws := viewer.models[0].layout.by_id[jaw.data.id]
	var flipper := viewer.models[1].layout.by_id[blade.data.id]
	for index in [raised, loose, bout.tape.size() - 1, raised]:
		viewer.cursor = index
		viewer._paint()
		var bots := bout.tape.frame(index).bots
		if index == raised:
			var aligned := true
			for i in links.size():
				var node := jaws.get_node("Link%d" % i) as Node3D
				aligned = aligned and node.global_transform.is_equal_approx(bots[0].chassis * links[i])
			_check(jaws.visible and flipper.visible and aligned and not jaws.has_node("Link0/Tear"), "rewind restores intact links and blade")
		elif index == loose:
			_check(jaws.global_transform.is_equal_approx(bots[0].loose[jaw.data.id])
				and flipper.global_transform.is_equal_approx(bots[1].loose[blade.data.id])
				and flipper.get_node("Blade").transform.is_equal_approx(bots[1].loose_pivots[blade.data.id]),
				"replay detached bodies and raised blade in recorded frames")
			var hub := viewer.models[1].layout.by_id[wheel.data.id].get_node("Hub") as Node3D
			_check(hub.transform.is_equal_approx(hub_pose) and hub.global_transform.is_equal_approx(bots[1].loose[wheel.data.id] * hub_pose),
				"loose hub does not inherit surviving drive motion")
			if capture:
				await _capture("loose-replay")
		else:
			_check(not jaws.visible and not flipper.visible, "expired debris disappears at recorded time")
	_tap(KEY_ESCAPE)
	_check(_state() == snapshot, "rewinding does not repair actual damage or vote twice")
	_tap(KEY_R)
	_check(bout.tape.size() == 0 and bout.report.is_empty() and bout.fighters[0].condition.tools[0].intact(), "practice restart resets wear and footage")
	bout.free()


func _machines() -> void:
	bout = SCENE.instantiate()
	bout.hazards = true
	bout.drums = true
	bout.configure(RobotAssembly.build(RobotBlueprint.starter("saw")), RobotAssembly.build(RobotBlueprint.starter("wedge")), true)
	root.add_child(bout)
	_listen()
	await _wait(12)
	bout.fighters[1].position = bout.arena.plates[0].position + Vector3.UP * 0.35
	_key(KEY_E)
	_key(KEY_SPACE)
	await _wait(12)
	var index := bout.tape.size() - 1
	var sample := bout.tape.frame(index)
	_key(KEY_E, false)
	_key(KEY_SPACE, false)
	await _wait(32)
	bout.time_left = 0.01
	await _wait(4)
	var before := _state()
	var plate := bout.arena.plates[0]
	var drum := bout.arena.devices[0] as SideDrum
	var cooldown := plate.cooldown
	_tap(KEY_H)
	bout.viewer.playing = false
	bout.viewer.cursor = index
	bout.viewer._paint()
	_check(machine_hits == 1 and plate._piston.position.y > 0.1 and is_equal_approx(drum.rotor.rotation.y, sample.hazards[0].x),
		"recorded ram lift and drum angle")
	var layout := bout.viewer.models[0].layout
	_check(layout.find_child("Jet", true, false).visible and "FLOOR RAM" in bout.viewer._incident.text,
		"recorded flame and neutral ram event")
	if capture:
		await _capture("ram-replay")
	_tap(KEY_ESCAPE)
	_check(plate.cooldown == cooldown and _state() == before and machine_hits == 1 and reports.size() == 1,
		"no actuator, hazard, damage or payout tick on seek")
	bout.free()


func _limit() -> void:
	bout = SCENE.instantiate()
	bout.configure(RobotAssembly.build(RobotBlueprint.starter()), RobotAssembly.build(RobotBlueprint.starter("wedge")), true)
	root.add_child(bout)
	await _wait(ReplayTape.LIMIT + 100)
	var tape := bout.tape
	_check(tape.size() == ReplayTape.LIMIT and tape.frame(0).elapsed > 1.5 and tape.frame(tape.size() - 1).elapsed > 19,
		"long bout rolls in chronological order, capped at 1080 ticks")
	bout.free()
	bout = SCENE.instantiate()
	bout.trial = DriveTrial.new()
	root.add_child(bout)
	await _wait(15)
	_tap(KEY_H)
	_check(not bout.tape and not bout.viewer, "road test never records")
	bout.free()
