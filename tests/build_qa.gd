extends "res://tests/practice.gd"
## Run at --fixed-fps 60 with a fresh XDG_DATA_HOME. Optional -- --capture
## needs a display. Use the shipped Practice scene, including editor and HUD.

const SAVE := "user://workshop_4.json"
const CORRUPT := "user://workshop_5.json"
var sound_started := false


func _run() -> void:
	for path in [SAVE, SAVE + ".tmp", CORRUPT]:
		if FileAccess.file_exists(path):
			push_error("Use a fresh XDG_DATA_HOME for build QA")
			quit(1)
			return
	await _open_workshop()
	await _rewire()
	await _rotated_tools()
	_check_design_limits()
	await _held_controls_and_status()
	await _reload_and_exit()
	if not capture:
		await _pin_requires_contact()
		for kind in ["horizontal", "vertical"]:
			await _crossing(kind)
	for path in [SAVE, CORRUPT]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	host.free()
	print("Build QA: %d failed" % failed)
	quit(1 if failed else 0)


func _open_workshop() -> void:
	change_scene_to_packed(PRACTICE)
	await scene_changed
	host = current_scene as Practice
	await _wait(4)


func _reject_bad_slot(draft: RobotBlueprint, arm: String) -> void:
	var ui := host.workshop.ui
	ui.slot.select(4)
	var occupied := draft.copy()
	occupied.attach("saw", arm, "left")
	var cycle := draft.copy()
	cycle.part(arm).parent = cycle.occupant(arm, "left").id
	var orphan := draft.copy()
	orphan.part(arm).parent = "p9999"
	var cases := {"duplicate socket": occupied, "attachment cycle": cycle, "orphaned fork": orphan}
	for reason in cases:
		var invalid: RobotBlueprint = cases[reason]
		var file := FileAccess.open(CORRUPT, FileAccess.WRITE)
		file.store_string(JSON.stringify(invalid.to_dict()))
		file.close()
		_click(ui.load_build)
		_check("invalid" in ui.message.text and host.workshop.get_blueprint().to_dict() == draft.to_dict(),
			reason + " cannot replace the active design")
	ui.slot.select(3)
	# Adding a jet and swapping one grip drive for a sprint exceeds power, not mass.
	var overloaded := draft.copy()
	var post := overloaded.place("port", Vector2i(2, 6), 2)
	overloaded.attach("flame", post, "tip")
	overloaded.part_at(Vector2i(0, 2)).definition = "sprint"
	var errors: PackedStringArray = BlueprintValidator.check(overloaded).errors
	_check(errors.size() == 1 and "Power shortfall" in errors[0]
		and BlueprintStore.save_slot(4, overloaded) != OK and BlueprintStore.load_slot(4).to_dict() == draft.to_dict(),
		"overdrawn mixed payload cannot overwrite a good save")


func _rewire() -> void:
	var editor := host.workshop
	var ui := editor.ui
	ui.preset.item_selected.emit(3)
	ui.slot.select(3)
	_click(ui.save)
	var saved := editor.get_blueprint()
	var base: String = saved.part_at(Vector2i(2, 0)).id
	var arm: String = saved.occupant(base, "pivot").id
	var left: String = saved.occupant(arm, "left").id
	var right: String = saved.occupant(arm, "right").id
	_reject_bad_slot(saved, arm)
	ui.deck.grab_focus()
	_tap(KEY_UP)
	_tap(KEY_UP)
	_tap(KEY_ENTER)
	await _wait(2)
	_click(ui.sockets[0])
	await _wait(2)
	_click(ui.sockets[1])
	_tap(KEY_G)
	var modified := editor.get_blueprint()
	_check(modified.part(right).group == 2 and modified.part(left).group == 1,
		"workshop rewires only the selected saw")
	if capture:
		await _capture("qa-group")
	_click(ui.test)
	bout = host.bout
	bout.impact.connect(_on_impact)
	var tools := bout.fighters[0].condition.modules
	_key(KEY_E)
	await _wait(10)
	_check(tools[right].spin > 0 and tools[left].spin == 0 and tools[arm].stroke == 0,
		"unsaved wiring reaches the arena independently of its parent")
	_key(KEY_SPACE)
	await _wait(52)
	if capture:
		await _capture("qa-clash")
	await _wait(37)
	_key(KEY_SPACE, false)
	_key(KEY_E, false)
	_check(tools[left].hits > 0 and tools[right].hits > 0, "both groups cut the approaching CPU")
	if DisplayServer.get_name() != "headless":
		_check(sound_started, "impact played the sound stream on a rendered display")
	bout.time_left = 0.05
	await _wait(5)
	var report := bout.report
	var votes: Array = report.ballots
	_check(report.method == "decision" and report.metrics[0].damage > report.metrics[1].damage
		and votes[0].vote == 0 and votes[1].vote == 1 and votes[2].vote == 1 and report.winner == 1,
		"CPU wins on aggression and control despite taking more damage")
	if capture:
		await _capture("qa-decision")
	_tap(KEY_ESCAPE)
	await _wait(3)
	_check(editor.visible and ui.deck.has_focus() and editor.get_blueprint().to_dict() == modified.to_dict()
		and BlueprintStore.load_slot(4).to_dict() == saved.to_dict(), "draft and older save stay distinct after damage")
	_click(ui.undo)
	_check(editor.get_blueprint().to_dict() == saved.to_dict(), "undo still reverses the pre-bout edit")
	await _open_workshop()
	host.workshop.ui.slot.select(3)
	_click(host.workshop.ui.load_build)
	_check(host.workshop.get_blueprint().to_dict() == saved.to_dict(), "fresh workshop reads the untouched slot")


func _on_impact(_slot: int, _hit: CombatImpact, _result: Dictionary) -> void:
	var sound := bout.effects.get_child(0) as AudioStreamPlayer
	sound_started = sound_started or sound.playing


func _rotated_tools() -> void:
	var draft := RobotBlueprint.starter()
	draft.remove(draft.part_at(Vector2i(2, 0)).id)
	var base := draft.place("mount", Vector2i(2, 6), 2)
	var arm := draft.attach("fork", base, "pivot")
	var left := draft.attach("saw", arm, "left")
	var right := draft.attach("saw", arm, "right", 2)
	var post := draft.place("port", Vector2i(5, 1), 1)
	var jet := draft.attach("flame", post, "tip", 2)
	# Children precede parents in this file. Both control and pose must follow IDs.
	draft.parts.reverse()
	var ui := host.workshop.ui
	host.workshop.set_blueprint(draft)
	_click(ui.save)
	ui.preset.item_selected.emit(1)
	_click(ui.load_build)
	_check(host.workshop.get_blueprint().to_dict() == draft.to_dict(), "rotated tool graph survives slot overwrite")
	_click(ui.test)
	bout = host.bout
	_tap(KEY_TAB)
	var actor := bout.fighters[0]
	var victim := bout.fighters[1]
	actor.rotation.y = PI / 2
	victim.rotation.y = -PI / 2
	actor.position.x = -1.14
	victim.position.x = 1.14
	await _wait(12)
	_key(KEY_SPACE)
	_key(KEY_E)
	await _wait(34)
	var modules := actor.condition.modules
	_check(modules[left].hits > 0 and modules[right].hits > 0 and modules[jet].hits == 0
		and modules[jet].firing and victim.condition.power == 0, "rear saws break the battery; side jet misses")
	if capture:
		await _capture("qa-rear")
	_key(KEY_SPACE, false)
	_key(KEY_E, false)
	if not capture:
		await _wait(602)
		_check(bout.report.method == "ko" and bout.report.winner == 0 and bout.report.ballots.is_empty(),
			"rear attack wins by count-out without ballots")
	_tap(KEY_R)
	actor = bout.fighters[0]
	victim = bout.fighters[1]
	actor.rotation.y = 0
	victim.rotation.y = -PI / 2
	actor.position.x = -1.3
	victim.position.x = 1.3
	await _wait(12)
	modules = actor.condition.modules
	var mount := modules[base]
	var point := actor.to_global(mount.pose.origin + Vector3(0, 0.05, -0.1))
	var result := actor.receive(CombatImpact.new("horizontal", point, -actor.global_basis.y, mount.remaining))
	_key(KEY_E)
	await _wait(40)
	_check(result.broken == [base] and result.failures == 1 and modules[arm].disabled_by == base
		and modules[right].disabled_by == arm and modules[right].spin == 0 and modules[jet].hits > 0,
		"one mount failure removes two generations without disabling the side jet on the same trigger")
	if capture:
		await _capture("qa-side")
	await _wait(60)
	_key(KEY_E, false)
	_check(modules[jet].cooldown > 2 and not modules[jet].firing, "side jet overheats")
	bout.time_left = 0.04
	await _wait(5)
	var damage: Dictionary = bout.report.damage[0]
	_check(damage[base].failed and damage[left].lost and not damage[left].failed and damage[left].damage == 0
		and not damage[jet].lost, "report distinguishes detached tools from directly broken parts")
	_tap(KEY_ESCAPE)
	await _wait(3)
	_check(BlueprintStore.load_slot(4).to_dict() == draft.to_dict(), "no mount, fuel or blade wear leaks to disk")


func _check_design_limits() -> void:
	var draft := RobotBlueprint.new()
	draft.place("core", Vector2i(2, 3))
	draft.place("pack", Vector2i(2, 5))
	for side in 2:
		draft.place("plate", Vector2i(1 + 3 * side, 3))
		draft.place("drive", Vector2i(5 * side, 2))
	var mount := draft.place("mount", Vector2i(2, 2))
	var arm := draft.attach("fork", mount, "pivot")
	draft.attach("flame", arm, "left")
	_check(RobotAssembly.build(draft) != null, "unobstructed jet on moving arm fits")
	draft.place("rail", Vector2i(2, 1))
	draft.place("brace", Vector2i(2, 0))
	var errors: PackedStringArray = BlueprintValidator.check(draft).errors
	_check("No clearance: Flame jet" in " ".join(errors), "reserve the lowered jet's clearance above the rail and brace")

	var data := RobotBlueprint.starter("saw").to_dict()
	data.next_id = 100000000
	var loaded := RobotBlueprint.from_dict(data)
	loaded.place("brace", Vector2i(2, 6))
	_check(BlueprintStore.save_slot(5, loaded) == OK and BlueprintStore.load_slot(5).to_dict() == loaded.to_dict(),
		"valid saves stay editable at the ID limit")


func _held_controls_and_status() -> void:
	var draft := RobotBlueprint.starter("saw")
	for part in draft.parts:
		if part.socket == "right":
			part.group = 2
	var post := draft.place("port", Vector2i(2, 6), 2)
	draft.attach("flame", post, "tip", 1)
	host.workshop.set_blueprint(draft)
	_click(host.workshop.ui.test)
	bout = host.bout
	_key(KEY_W)
	_key(KEY_SPACE)
	_key(KEY_E)
	await _wait(4)
	_tap(KEY_TAB)
	await _wait(5)
	var command := bout.fighters[0].command
	_check(command.throttle > 0.9 and command.primary and command.secondary, "mode switch preserves held controls")
	_key(KEY_W, false)
	await _wait(16)
	var label: Label = bout._hud._tool[0]
	var font := label.get_theme_font("font")
	var fits := true
	for line in label.text.split("\n"):
		var width := font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x
		fits = fits and width <= label.size.x
	_check(fits and label.text.count("Flame") == 2 and label.get_visible_line_count() >= label.text.count("\n") + 1,
		"both trigger groups and jets fit on the HUD")
	if capture:
		await _capture("qa-many-tools")
	_key(KEY_SPACE, false)
	_key(KEY_E, false)
	bout.controls.assign([7], true)
	_pad(7, JOY_AXIS_LEFT_Y, -1.0)
	_button(7, JOY_BUTTON_X)
	bout.controls.switch_mode([7], false)
	var solo := bout.controls.command(0)
	_check(solo.secondary and solo.throttle > 0.9 and not bout.controls.command(1).secondary,
		"held inputs follow the sole pad from local P2 to solo P1")
	_button(7, JOY_BUTTON_X, false)
	_pad(7, JOY_AXIS_LEFT_Y, 0)
	_tap(KEY_ESCAPE)
	await _wait(3)


func _reload_and_exit() -> void:
	host.workshop.set_blueprint(RobotBlueprint.starter())
	_click(host.workshop.ui.test)
	bout = host.bout
	_tap(KEY_TAB)
	await _wait(10)
	var actor := bout.fighters[0]
	var blade := actor.condition.ramp
	actor.receive(CombatImpact.new("horizontal", actor.to_global(blade.pose.origin), -actor.global_basis.y, 39.0))
	_tap(KEY_SPACE)
	await _wait(2)
	var seconds := actor.reloading / blade.integrity()
	_check(is_equal_approx(blade.integrity(), 0.5) and ("%.1f s" % seconds) in bout._hud._tool[0].text,
		"flipper ETA includes loss of actuator strength")
	_tap(KEY_ESCAPE)
	_tap(KEY_ESCAPE)
	await _wait(3)
	_check(not host.bout and host.workshop.visible, "same-frame exit requests close the bout only once")


func _pin_requires_contact() -> void:
	_click(host.workshop.ui.test)
	bout = host.bout
	_tap(KEY_TAB)
	var driver := bout.fighters[0]
	var rival := bout.fighters[1]
	driver.position = Vector3(5.9, 0.34, 0)
	rival.position = Vector3(8.9, 0.34, 0)
	rival.rotation.y = 0
	_key(KEY_W)
	_key(KEY_F)
	await _wait(180)
	var facts: Dictionary = bout._score.metrics[0]
	_check(facts.control_s == 0.0 and facts.hits == 0, "no control awarded for braking near a rival by the wall")
	_key(KEY_F, false)
	await _wait(100)
	_check(facts.control_s > 0.0, "actual contact pushing the rival against the wall scores control")
	_key(KEY_W, false)
	_tap(KEY_ESCAPE)
	await _wait(3)


func _crossing(kind: String) -> void:
	var draft := RobotBlueprint.starter()
	for y in [0, 1]:
		draft.remove(draft.part_at(Vector2i(2, y)).id)
	var id := draft.place(kind, Vector2i(1 if kind == "horizontal" else 2, 0), 0, 2)
	host.workshop.set_blueprint(draft)
	_click(host.workshop.ui.test)
	bout = host.bout
	_tap(KEY_TAB)
	var victim := bout.fighters[1]
	var tool := bout.fighters[0].condition.modules[id]
	# Only clip the drum's exposed teeth, not its new solid hub.
	var spacing := 1.0525 if kind == "vertical" else 1.02
	bout.fighters[0].position.x = -spacing
	victim.position.x = spacing
	victim.rotation.y = -PI / 2
	victim.position.z = -1.75
	_key(KEY_E)
	await _wait(80)
	_check(tool.spin == 1 and tool.hits == 0, kind + " runs on group 2 outside contact")
	# Stress the relative sweep: travel farther than the swept target in one tick.
	victim.linear_velocity = Vector3.BACK * 220.0
	await _wait(4)
	_key(KEY_E, false)
	_check(victim.position.z > 1.5 and tool.hits == 1 and victim.condition.power == 0,
		kind + " crosses and disables the battery once between samples")
	_tap(KEY_ESCAPE)
	await _wait(3)
