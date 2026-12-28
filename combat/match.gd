class_name CombatMatch
extends Node3D
## Host: configure before add_child. Slot 0 is left/P1; 1 is right/P2 or CPU.
## Reports are per-round values, independent of the host and of career state.
signal finished(report: Dictionary)
signal exit_requested
signal impact(attacker: int, hit: CombatImpact, result: Dictionary)

signal hazard_hit(victim: int, hit: CombatImpact, result: Dictionary)
signal pit_fall(slot: int, point: Vector3)
signal replay_changed(active: bool)

enum Objective { STANDARD, FIRST_DAMAGE, KING }
const HOLD_SECONDS := 5.0
const DURATION := 180.0
const COUNT := 10.0

var fighters: Array[Fighter] = []
var controls := CombatInput.new()
var previous_pads: Array[int] = []
var local_versus := false
## The series or career host owns rematches and opponent selection.
## Set before add_child. The exit signal returns control to that host.
var managed_round := false
var lesson: DrivingLesson
var trial: DriveTrial
## Set per scene before add_child. Standalone and official defaults stay intact.
var duration_s := DURATION
var count_s := COUNT
var difficulty := ArenaDriver.Skill.CLUB
var venue := FoundryArena.Venue.FOUNDRY
var hazards := false
var drums := false
var pits := false
var gates := false
var objective := Objective.STANDARD
var occupation: Array[float] = [0.0, 0.0]
var fallen: Array[bool] = [false, false]
var tactic := ArenaDriver.Tactic.PRESS
var reply := RivalRead.Reply.CUT_LEFT
var time_left := DURATION
var immobilized: Array[float] = [0.0, 0.0]
var report: Dictionary = {}
var tape: ReplayTape
var viewer: ReplayViewer
var _specs: Array[RobotSpec] = []
var _ai: ArenaDriver
var _score: BoutScore
var effects := ImpactEffects.new()
var machinery := MachineAudio.new()
var stage := ArenaAudio.new()
var _mix := {}
var _master_db := 0.0
var _sound := true
var _skins: Array[FighterSkin] = []

@onready var arena: FoundryArena = $Arena
@onready var camera: FightCamera = $Camera
@onready var _hud: FightHud = $HUD


func configure(left: RobotSpec, right: RobotSpec, local_versus: bool = false) -> void:
	_specs.assign([left, right])
	self.local_versus = local_versus


func set_presentation(steady: bool, sound: bool, gain_db := 0.0, markers := false,
		high_quality := false, mix := {}) -> void:
	$Arena.high_quality = high_quality
	$Camera.reduced_motion = steady
	_mix = mix.duplicate()
	_master_db = gain_db
	_sound = sound
	effects.gain_db = SoundBank.gain(gain_db, mix.get("effects", 100))
	effects.sound_enabled = sound and is_finite(effects.gain_db)
	$HUD.markers = markers


func _enter_tree() -> void:
	$Arena.venue = venue
	$Arena.hazards = hazards
	$Arena.drums = drums
	$Arena.pits = pits
	$Arena.gates = gates
	$Arena.ring = objective == Objective.KING
	$Arena.finish_box = lesson and lesson.kind == "gates"


func _ready() -> void:
	if _specs.is_empty():
		configure(RobotAssembly.build(RobotBlueprint.starter("flipper")),
			RobotAssembly.build(RobotBlueprint.starter("wedge")))
	effects.venue = venue
	add_child(effects)
	add_child(machinery)
	add_child(stage)
	if _sound and DisplayServer.get_name() != "headless":
		if effects.sound_enabled:
			machinery.setup(effects.gain_db)
		if not trial:
			stage.setup(self, _master_db, _mix)
	Input.joy_connection_changed.connect(_pad_changed)
	controls.resume(Input.get_connected_joypads(), local_versus, previous_pads)
	if lesson:
		_hud.add_child(lesson)
		lesson.retry.connect(restart)
		lesson.leave.connect(exit_requested.emit)
	restart()


func _exit_tree() -> void:
	machinery.stop()
	effects.stop_audio()
	stage.stop()


func restart(reverse_pass := false) -> void:
	if viewer:
		_close_replay()
	tape = null
	if not trial and not lesson and _specs[0].has_layout() and _specs[1].has_layout():
		tape = ReplayTape.new()
	for body in fighters:
		body.free()
	fighters.clear()
	_skins.clear()
	effects.clear()
	machinery.stop()
	for slot in 2:
		var body := Fighter.new()
		body.assemble(_specs[slot])
		body.name = "Fighter%d" % (slot + 1)
		body.position = _spawn(slot)
		body.rotation.y = -PI * 0.5 + slot * PI
		add_child(body)
		body.remember_motion()
		var skin := FighterSkin.new()
		body.add_child(skin)
		skin.high_quality = arena.high_quality
		skin.build(body, slot)
		_skins.append(skin)
		fighters.append(body)
		immobilized[slot] = 0.0
	time_left = duration_s
	report = {}
	occupation.fill(0.0)
	fallen.fill(false)
	for gate in arena.sliders:
		gate.place(0.0)
	for device in arena.devices:
		device.reset()
	_ai = ArenaDriver.new()
	_ai.skill = difficulty
	_ai.tactic = tactic
	_ai.track = arena
	_ai.read.reply = reply
	_score = BoutScore.new()
	controls.clear_taps()
	camera.frame(fighters, 0.0, true)
	_hud.begin(_specs, local_versus, count_s)
	if trial and not reverse_pass:
		trial.reset(fighters[0])
	if lesson:
		lesson.reset(fighters[0].position)
		_hud.lesson_mode()
	_update_legend()
	_refresh()
	if not trial and stage.get_child_count(true) > 0:
		stage.begin()


func _spawn(slot: int) -> Vector3:
	var start := Vector3(-4.0 if slot == 0 else 4.0, _specs[slot].hull_size.y * 0.5 + 0.12, 0)
	return lesson.position_for(slot, start) if lesson else start


func _pad_changed(device: int, connected: bool) -> void:
	if connected:
		controls.connect_pad(device, local_versus)
	else:
		controls.disconnect_pad(device)
	_update_legend()


func _update_legend() -> void:
	_hud.legend(controls.pads, camera.reduced_motion, managed_round, tape != null)
	if trial:
		_hud.show_trial(trial)
	effects.reduced_motion = camera.reduced_motion
	for device in arena.devices:
		if device is SideDrum:
			device.reduced_motion = camera.reduced_motion
	for skin in _skins:
		skin.reduced_motion = camera.reduced_motion


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		controls.clear()
		if lesson:
			lesson.clear()


func _input(event: InputEvent) -> void:
	if not is_node_ready():
		return
	if is_queued_for_deletion():
		# Don't send a second exit to this bout or the newly revealed editor.
		get_viewport().set_input_as_handled()
		return
	if not viewer:
		controls.handle(event)
	if not event.is_pressed() or event.is_echo():
		return
	if event is InputEventJoypadButton and (event.device < 0 or event.device not in controls.pads):
		return
	var command := Bindings.action(event, Bindings.ARENA if report.is_empty() else Bindings.ARENA + Bindings.REPLAY)
	if viewer:
		if command in ["leave", "close"]:
			_close_replay()
		else:
			viewer.handle(command)
	elif tape and not report.is_empty() and command in ["replay", "highlight"]:
		_show_replay(command == "highlight")
	elif not report.is_empty() and command == "next":
		_hud.page(1)
	elif not report.is_empty() and command == "previous":
		_hud.page(-1)
	elif (lesson or not managed_round) and command == "restart":
		restart()
	elif not trial and not managed_round and command == "mode":
		local_versus = not local_versus
		controls.switch_mode(Input.get_connected_joypads(), local_versus)
		restart()
	elif command == "camera":
		camera.reduced_motion = not camera.reduced_motion
		_update_legend()
	elif command == "leave":
		get_viewport().set_input_as_handled()
		if exit_requested.get_connections().is_empty() and get_tree().current_scene == self:
			get_tree().quit()
		else:
			exit_requested.emit()
		return
	else:
		return
	get_viewport().set_input_as_handled()


func _show_replay(slow: bool) -> void:
	if not tape or not tape.size() or report.is_empty() or viewer:
		return
	controls.clear()
	_hud.hide()
	effects.clear()
	for body in fighters:
		body.hide()
		for scrap in body.debris:
			scrap.hide()
	viewer = ReplayViewer.new()
	add_child(viewer)
	viewer.open(tape, _specs, arena, camera, local_versus, _hud.markers, slow)
	replay_changed.emit(true)


func _close_replay() -> void:
	viewer.restore()
	viewer.free()
	viewer = null
	for body in fighters:
		body.show()
		for scrap in body.debris:
			scrap.show()
	_hud.show()
	replay_changed.emit(false)


func _run_trial(delta: float) -> void:
	if trial.done:
		return
	if trial.start_reverse():
		restart(true)
	var body := fighters[0]
	body.command = trial.command()
	body.advance_tool(delta)
	body.commit_tool(fighters[1], delta)
	machinery.update(0, body)
	body.remember_motion()
	trial.observe(body, delta)
	if trial.done:
		body.freeze = true
		machinery.stop()
	_hud.refresh(trial.elapsed, fighters, immobilized)
	_hud.show_trial(trial)


func _physics_process(delta: float) -> void:
	if trial:
		_run_trial(delta)
		return
	if not report.is_empty():
		return
	for slot in 2:
		var body := fighters[slot]
		fallen[slot] = arena.pit_out(body.position)
		if fallen[slot]:
			pit_fall.emit(slot, body.position)
			if tape:
				tape.note(slot, "pit fall", body.position, 4)
		elif _escaped(body.position):
			_recover(slot)
		if lesson:
			body.command = controls.command(0) if slot == 0 else CombatCommand.new()
			if slot == 0:
				lesson.apply(body.command)
		elif slot == 1 and not local_versus:
			body.command = _ai.command(body, fighters[0], delta)
		else:
			body.command = controls.command(slot)
	# Set both poses, sample both blades, then apply impulses and power drain.
	for body in fighters:
		body.advance_tool(delta)
	for slot in 2:
		fighters[slot].sample_flip(fighters[1 - slot], delta)
	for slot in 2:
		fighters[slot].commit_tool(fighters[1 - slot], delta)
		machinery.update(slot, fighters[slot])
	stage.tick(self, delta)
	# Sample both attacks before a broken module can suppress a simultaneous hit.
	var contacts := [fighters[0].impacts(fighters[1], delta), fighters[1].impacts(fighters[0], delta)]
	for slot in 2:
		var body := fighters[slot]
		for hit: CombatImpact in contacts[slot]:
			var result := fighters[1 - slot].receive(hit)
			if not hit.impulse.is_zero_approx():
				body.apply_impulse(-0.32 * hit.impulse, (hit.point - body.global_position).limit_length(1.0))
			_score.record(slot, hit, result)
			camera.impact(effects.burst(hit, not result.broken.is_empty(), 1 - slot))
			_hud.feedback(1 - slot, fighters[1 - slot], hit, result)
			if tape:
				tape.note(1 - slot, hit.kind, hit.point, 1 if result.broken.is_empty() else 2, result.damage, result.broken)
			impact.emit(slot, hit, result)
	# Neutral venue damage never awards weapon hits to either driver.
	for device in arena.devices:
		device.advance(delta)
		for slot in 2:
			var hit := device.contact(fighters[slot])
			if hit:
				var result := fighters[slot].receive(hit)
				camera.impact(effects.burst(hit, not result.broken.is_empty(), slot))
				_hud.feedback(slot, fighters[slot], hit, result)
				if tape:
					tape.note(slot, hit.kind, hit.point, 3, result.damage, result.broken)
				hazard_hit.emit(slot, hit, result)
	for slot in 2:
		var body := fighters[slot]
		body.remember_motion()
		immobilized[slot] = 0.0 if body.mobile else immobilized[slot] + delta

	if not local_versus and not lesson:
		_ai.read.observe(fighters[1], fighters[0], delta)
		_hud.rival_cue(_ai.read.cue)
	_score.track(fighters, delta)
	if objective == Objective.KING:
		_track_ring(delta)
	time_left = maxf(0.0, time_left - delta)
	if time_left < 0.00001:
		time_left = 0.0
	_refresh()
	if tape:
		tape.capture(fighters, _skins, arena, camera, duration_s - time_left, delta)
	# Both counts use the same physics sample. A KO on the horn takes priority.
	var left_out := fallen[0] or immobilized[0] + 0.00001 >= count_s
	var right_out := fallen[1] or immobilized[1] + 0.00001 >= count_s
	if left_out and right_out:
		_finish(-1, "double_ko")
	elif left_out or right_out:
		_finish(1 if left_out else 0, "pit_ko" if fallen.has(true) else "ko")
	elif objective == Objective.FIRST_DAMAGE and (_score.metrics[0].damage > 0 or _score.metrics[1].damage > 0):
		if _score.metrics[0].damage > 0 and _score.metrics[1].damage > 0:
			_finish(-1, "trade")
		else:
			_finish(0 if _score.metrics[0].damage > 0 else 1, "first_damage")
	elif objective == Objective.KING and occupation.max() + 0.00001 >= HOLD_SECONDS:
		_finish(0 if occupation[0] > occupation[1] else 1, "king")
	elif time_left <= 0.0:
		var votes := _score.decision()
		var right_votes: int = votes[0].vote + votes[1].vote + votes[2].vote
		_finish(1 if right_votes >= 2 else 0, "decision", votes)
	else:
		# AnimatableBody3D commits its requested transform on the next physics
		# step. Never leave a pending move after recording the terminal frame.
		for gate in arena.sliders:
			gate.place(duration_s - time_left)


# Only a mobile chassis centre counts. Contested time pauses both banks.
func _track_ring(delta: float) -> void:
	var owner := -1
	for slot in 2:
		var body := fighters[slot]
		if body.mobile and body.position.slide(Vector3.UP).length() <= FoundryArena.RING_RADIUS:
			if owner != -1:
				return
			owner = slot
	if owner != -1:
		occupation[owner] += delta


func _process(delta: float) -> void:
	if viewer:
		return
	camera.frame(fighters, delta)
	_hud.track(camera, fighters)
	if arena.high_quality:
		for slot in 2:
			if _skins[slot].layout:
				_skins[slot].layout.reflect_rival(fighters[1 - slot].global_position, FighterSkin.COLORS[1 - slot])


func _refresh() -> void:
	_hud.refresh(time_left, fighters, immobilized)
	if objective != Objective.STANDARD:
		_hud.objective(objective, occupation)
	if lesson:
		lesson.coach(fighters[0], fighters[1], fallen)


func _escaped(at: Vector3) -> bool:
	var bounds := FoundryArena.LIMIT
	return absf(at.x) > bounds.x + 0.2 or absf(at.z) > bounds.y + 0.2 or at.y < -1.0 or at.y > 8.0


func _recover(slot: int) -> void:
	# Numerical escape isn't a KO. Re-seat clear of the opponent without
	# recharging the weapon or rewinding the clock.
	var body := fighters[slot]
	var safe := _spawn(slot)
	var rival := fighters[1 - slot].position
	if safe.distance_to(rival) < 4.0:
		safe.z = -4.0 if rival.z > 0 else 4.0
	body.position = safe
	body.rotation = Vector3.UP * (-PI * 0.5 + slot * PI)
	body.linear_velocity = Vector3.ZERO
	body.angular_velocity = Vector3.ZERO
	body.remember_motion()
	immobilized[slot] = 0.0


func _finish(winner: int, method: String, ballots: Array[Dictionary] = []) -> void:
	if not report.is_empty():
		return
	for body in fighters:
		body.freeze = true
		for scrap in body.debris:
			scrap.freeze = true
			scrap.set_physics_process(false)
	report = {
		"winner": winner,
		"method": method,
		"elapsed": duration_s - time_left,
		"objective": objective,
		"occupation": occupation.duplicate(),
		"fallen": fallen.duplicate(),
		"ballots": ballots,
		"local_versus": local_versus,
		"damage": [fighters[0].condition.snapshot(), fighters[1].condition.snapshot()],
		"metrics": _score.metrics.duplicate(true),
	}
	machinery.stop()
	_hud.show_result(report)
	if lesson:
		_hud.lesson_result(lesson.complete)
	finished.emit(report.duplicate(true))
