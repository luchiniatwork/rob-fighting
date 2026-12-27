extends "res://tests/combat.gd"
## Godot --fixed-fps 60. Start each drill in a real match with fixed spacing,
## then use the production input router, weapon sweeps and rigid bodies.

var capture := "--capture" in OS.get_cmdline_user_args()
var events: Array[Dictionary] = []


func _run() -> void:
	_waveforms()
	await _split_shift()
	await _burn()
	await _spinner("horizontal")
	await _spinner("vertical")
	await _verdicts()
	await _simultaneous()
	if not capture:
		await _fast_crossing()
		await _assignments()
		await _failures()
		await _corner()
		await _debrief()
		await _righting()
		await _live_ai()
	bout.free()
	if capture:
		await create_timer(0.4).timeout
	print("Damage: %d failed" % failed)
	quit(1 if failed else 0)


func _waveforms() -> void:
	var samples: Array[PackedByteArray] = []
	for kind in CombatFoley.LOOPS + CombatFoley.HITS + [&"piston"]:
		var wave := CombatFoley.clip(kind)
		var data := wave.data
		_check(wave.get_length() > 0.2 and wave == CombatFoley.clip(kind)
			and data.count(0) < data.size() and data not in samples, "distinct cached waveform for %s" % kind)
		samples.append(data)
		if kind in CombatFoley.LOOPS:
			_check(wave.loop_mode == AudioStreamWAV.LOOP_FORWARD and wave.loop_begin > 0
				and wave.loop_begin < wave.loop_end and wave.loop_end * 2 == data.size(),
				"%s loops after its lead-in" % kind)
		else:
			_check(wave.loop_mode == AudioStreamWAV.LOOP_DISABLED, "%s is a one-shot" % kind)


func _arena(left: RobotSpec, right: RobotSpec, gap: float, tail := true) -> void:
	if bout:
		bout.free()
	events.clear()
	bout = SCENE.instantiate()
	bout.configure(left, right, true)
	bout.impact.connect(_record)
	bout.finished.connect(func(value: Dictionary) -> void: reports.append(value))
	root.add_child(bout)
	bout.fighters[0].position.x = -gap * 0.5
	bout.fighters[1].position.x = gap * 0.5
	if tail:
		bout.fighters[1].rotation.y = -PI * 0.5
	await _wait(12)


func _record(slot: int, hit: CombatImpact, result: Dictionary) -> void:
	events.append({"slot": slot, "kind": hit.kind, "tick": Engine.get_physics_frames(),
		"id": hit.tool_id, "result": result, "glancing": hit.glancing})


func _build(kind: String) -> RobotSpec:
	if kind in ["vertical", "horizontal"]:
		var draft := RobotBlueprint.starter("flipper")
		for y in [0, 1]:
			draft.remove(draft.part_at(Vector2i(2, y)).id)
		draft.place(kind, Vector2i(1 if kind == "horizontal" else 2, 0))
		return RobotAssembly.build(draft)
	return RobotAssembly.build(RobotBlueprint.starter(kind))


func _part(body: Fighter, definition: String, index := 0) -> RobotCondition.Module:
	for item in body.condition.modules.values():
		if item.data.definition == definition:
			if index == 0:
				return item
			index -= 1
	return null


func _model(body: Fighter) -> RobotVisuals:
	return body.find_child("Build", true, false) as RobotVisuals


func _split_shift() -> void:
	var draft := RobotBlueprint.starter("saw")
	var before := draft.to_dict()
	var spec := RobotAssembly.build(draft)
	var target := _build("wedge")
	var source := spec.parts.duplicate(true)
	var opponent := target.parts.duplicate(true)
	await _arena(spec, target, 2.29)
	var actor := bout.fighters[0]
	var victim := bout.fighters[1]
	var left := _part(actor, "saw")
	var right := _part(actor, "saw", 1)
	var jet := _part(actor, "flame")
	var pack := _part(victim, "pack")
	var pack_id: String = pack.data.id
	_key(KEY_SPACE)
	await _wait(4)
	_check(left.spin > 0 and left.spin < 0.32 and events.is_empty(), "cold blades wind up before biting")
	await _wait(23)
	_check(left.hits >= 2 and right.hits >= 2 and jet.fuel == 6.0, "Space drives both saw instances without burning fuel")
	var node := _model(actor).by_id[left.data.id]
	_check(left.pose.origin.y < left.data.transform.origin.y - 0.19 and node.global_position.distance_to(actor.to_global(left.pose.origin)) < 0.01,
		"fork lowers the visible blade to its simulated cutting pose")
	_check(bout.effects.get_child_count() > 3 and pack.remaining < pack.data.armor, "live cutting creates sparks and component wear")
	var sound := bout.effects.get_child(0) as AudioStreamPlayer
	_check(sound.stream is AudioStreamPolyphonic and sound.stream.polyphony == ImpactEffects.VOICE_LIMIT,
		"overlapping hits have independent, bounded voices")
	if capture:
		_check(sound.playing and sound.get_stream_playback() is AudioStreamPlaybackPolyphonic,
			"real saw contact starts the impact mixer")
		_check(bout.machinery._voices[0].rotor.playing and not bout.machinery._voices[0].jet.playing,
			"saws drive the rotor loop, not the burner")
		await _capture("cutting")
	await _wait(12)
	_key(KEY_SPACE, false)
	_check(not pack.intact() and not victim.mobile and victim.condition.power == 0.0, "sustained twin cuts disable an exposed power pack")
	_check("LOST" in bout._hud._alert[1].text and "No power" in bout._hud._alert[1].text, "loss and consequence stay visible together")
	_check(not _model(victim).by_id[pack_id].visible and bout.effects.get_child_count() > 4, "lost pack disappears amid fragments")
	if capture:
		await _capture("break")
		bout.immobilized[1] = 9.95
		await _wait(6)
		_check(not bout.machinery._voices[0].rotor.playing, "verdict stops moving weapon audio")
		await _capture("break-ko")
	else:
		await _wait(602)
	_check(bout.report.get("method") == "ko" and bout.report.winner == 0 and bout.report.ballots.is_empty(), "power KO after mobility count without judging")
	var report: Dictionary = JSON.parse_string(JSON.stringify(reports.back()))
	_check(report.damage[1][pack_id].lost and report.damage[1][pack_id].damage == pack.data.armor
		and report.damage[1][pack_id].cost == pack.data.cost and report.metrics[0].failures > 0,
		"report survives JSON with ID, damage, replacement value and fight facts")
	_tap(KEY_R)
	await _wait(8)
	_check(_part(bout.fighters[1], "pack").integrity() == 1.0 and bout.fighters[1].mobile
		and reports.back().damage[1][pack_id].lost and bout.effects.get_child_count() == 1 and not sound.playing,
		"rematch restores parts and clears FX without rewriting the prior result")
	_check(draft.to_dict() == before and spec.parts == source and target.parts == opponent,
		"combat leaves both specs and the workshop draft unchanged")


func _burn() -> void:
	await _arena(_build("saw"), _build("wedge"), 2.8)
	var actor := bout.fighters[0]
	var jet := _part(actor, "flame")
	var cone := _model(actor).by_id[jet.data.id].get_node("Jet") as Node3D
	_key(KEY_E)
	await _wait(9)
	_check(jet.firing and cone.visible and jet.exposure > 0.0 and events.is_empty(), "visible heat cone builds exposure before damage")
	await _wait(28)
	_check(events.size() >= 2 and events[0].kind == "flame" and events[0].result.damage > 0.0
		and _part(actor, "saw").spin == 0 and _part(actor, "saw", 1).spin == 0, "E burns without powering either blade")
	if capture:
		_check(bout.machinery._voices[0].jet.playing and not bout.machinery._voices[0].rotor.playing,
			"flame uses an independent loop")
		await _capture("flame")
	await _wait(70)
	_check(not jet.firing and not cone.visible and jet.cooldown > 2.0 and jet.fuel < 4.5, "overheated jet locks out and consumes fuel")
	_key(KEY_E, false)
	if capture:
		_check(not bout.machinery._voices[0].jet.playing, "overheat shuts down the jet loop")
		return
	await _arena(_build("saw"), _build("wedge"), 7.0)
	jet = _part(bout.fighters[0], "flame")
	_key(KEY_E)
	await _wait(270)
	_check(jet.firing and events.is_empty(), "cooled nozzle resumes but cannot damage at range")
	await _wait(605)
	_key(KEY_E, false)
	_check(jet.fuel == 0.0 and not jet.firing and events.is_empty(), "no infinite fuel or long-range burn")


func _spinner(kind: String) -> void:
	await _arena(_build(kind), _build("wedge"), 4.8)
	var tool := _part(bout.fighters[0], kind)
	_key(KEY_SPACE)
	await _wait(75)
	_check(tool.spin == 1.0 and events.is_empty(), kind + " stores energy without phantom hits")
	_key(KEY_W)
	# The drum throttles back under pitch; sample its first launch two ticks later.
	await _wait(42 if kind == "vertical" else 40)
	_key(KEY_SPACE, false)
	_key(KEY_W, false)
	var velocity := bout.fighters[1].linear_velocity
	_check(tool.hits == 1 and tool.spin < 0.6 and events[0].kind == kind and events[0].result.damage > 30.0,
		kind + " sweep spends stored energy on a real moving strike")
	_check(velocity.y > 4.0 if kind == "vertical" else absf(velocity.z) > 2.0, kind + " imparts the expected launch or lateral kick")
	if capture:
		await _capture(kind)


func _verdicts() -> void:
	await _arena(_build("saw"), _build("wedge"), 2.8)
	_key(KEY_E)
	await _wait(48)
	_key(KEY_E, false)
	bout.time_left = 0.03
	await _wait(4)
	var votes: Array = bout.report.ballots
	_check(bout.report.method == "decision" and votes.size() == 3 and votes.all(func(v: Dictionary) -> bool: return v.vote == 0),
		"live heat wins unanimous decision with secondary preferences")
	if capture:
		await _capture("unanimous")
	await _arena(_build("saw"), _build("wedge"), 12.4, false)
	_key(KEY_UP)
	await _wait(65)
	_key(KEY_UP, false)
	_key(KEY_M)
	await _wait(42)
	_key(KEY_M, false)
	_key(KEY_E)
	await _wait(42)
	_key(KEY_E, false)
	bout.time_left = 0.03
	await _wait(4)
	votes = bout.report.ballots
	_check(votes.size() == 3 and votes[0].vote == 0 and votes[1].vote == 1 and votes[2].vote == 0
		and bout.report.winner == 0 and "damage" in votes[0].reason and "advancing" in votes[1].reason,
		"damage beats a longer advance 2–1, control breaks its tie on damage")
	if capture:
		await _capture("split")
	var tied := BoutScore.new()
	var neutral := tied.decision()
	_check(neutral == tied.decision() and neutral[0].vote == neutral[1].vote and neutral[2].vote == neutral[0].vote
		and "neutral" in neutral[0].reason, "exact ties use one disclosed pre-bout draw, never a fixed slot")


func _simultaneous() -> void:
	var spec := _build("horizontal")
	# Start outside both solid hubs, inside the crossing teeth.
	await _arena(spec, spec, 2.40, false)
	_tap(KEY_V)
	bout.controls.assign([3, 7], true)
	bout.get_node("HUD").legend(bout.controls.pads, true)
	_button(3, JOY_BUTTON_A)
	_button(7, JOY_BUTTON_A)
	await _wait(30)
	_button(3, JOY_BUTTON_A, false)
	_button(7, JOY_BUTTON_A, false)
	_check(events.size() == 2 and events[0].slot != events[1].slot and events[0].tick == events[1].tick
		and events[0].result.damage > 0 and events[1].result.damage > 0, "opposing weapons land on the same physics tick")
	_check(bout.effects.reduced_motion and bout.effects.get_child_count() <= 3, "steady camera limits both spark showers")
	if capture:
		await _capture("steady-pad")


func _fast_crossing() -> void:
	# Cross the tooth path outside the solid saw cores; CCD must not stop the pass.
	await _arena(_build("saw"), _build("wedge"), 2.45)
	var target := bout.fighters[1]
	target.position.z = -1.65
	_key(KEY_SPACE)
	await _wait(40)
	_check(events.is_empty(), "spinning saw misses outside its arc")
	target.linear_velocity = Vector3.BACK * 205.0
	await _wait(3)
	_key(KEY_SPACE, false)
	_check(target.position.z > 1.3 and not events.is_empty() and events[0].kind == "saw" and events[0].result.damage > 0,
		"relative sweep catches a target crossing the whole arm between physics ticks")


func _assignments() -> void:
	var draft := RobotBlueprint.starter("saw")
	for part in draft.parts:
		if part.socket == "right":
			part.group = 2
	var spec := RobotAssembly.build(draft)
	await _arena(spec, spec, 8.0, false)
	var left := bout.fighters[0]
	var right := bout.fighters[1]
	_key(KEY_SPACE)
	_key(KEY_K)
	await _wait(30)
	_key(KEY_SPACE, false)
	_key(KEY_K, false)
	_check(_part(left, "saw").spin > 0.9 and _part(left, "saw", 1).spin == 0.0 and not _part(left, "flame").firing,
		"rewired left saw runs on its own")
	_check(_part(right, "saw").spin == 0.0 and _part(right, "saw", 1).spin > 0.9 and _part(right, "flame").firing,
		"P2 K powers only the second saw and jet on group 2")
	bout.controls.assign([3, 7], true)
	_button(3, JOY_BUTTON_X)
	_button(7, JOY_BUTTON_A)
	await _wait(4)
	_check(not left.command.primary and left.command.secondary and right.command.primary and not right.command.secondary,
		"pad A/X are independent across devices")
	_button(3, JOY_BUTTON_X, false)
	_button(7, JOY_BUTTON_A, false)
	_tap(KEY_E)
	bout.controls.disconnect_pad(3)
	await _wait(1)
	_check(left.command.secondary and not right.command.secondary, "queued keyboard secondary survives pad disconnect")
	await _wait(4)
	_check(not left.command.secondary, "one-shot tap is not latched")


func _local_hit(target: Fighter, point: Vector3, direction: Vector3, amount: float) -> Dictionary:
	return target.receive(CombatImpact.new("saw", target.to_global(point), target.global_basis * direction, amount))


func _failures() -> void:
	var draft := RobotBlueprint.starter("flipper")
	var guard := draft.place("skin", Vector2i(2, 6))
	await _arena(RobotAssembly.build(draft), _build("saw"), 8.0, false)
	var actor := bout.fighters[0]
	var saw := bout.fighters[1]
	var pack := _part(actor, "pack")
	var point := Vector3(-0.13, 0, 0.95)
	var first := _local_hit(actor, point, Vector3.FORWARD, 50.0)
	_check(first.parts == [guard] and pack.integrity() == 1.0, "cover absorbs the incoming ray before internals")
	var through := _local_hit(actor, point, Vector3.FORWARD, 30.0)
	_check(through.breaches == 1 and pack.remaining == 14.0 and actor.condition.power < 1.0, "only overflow reaches the pack and reduces supply")
	_local_hit(actor, Vector3(-0.82, 0, 0), Vector3.RIGHT, 46.0)
	_key(KEY_W)
	await _wait(30)
	_key(KEY_W, false)
	_check(actor.mobile and actor.condition.drive.x == 0.0 and actor.condition.drive.y > 0.0 and absf(actor.angular_velocity.y) > 0.3,
		"one missing wheel produces asymmetric drive, not instant KO")
	_check("L OUT" in bout._hud._alert[0].text and "Power limited" in bout._hud._alert[0].text,
		"persistent HUD names the missing side and power constraint")
	var arm := _part(saw, "fork")
	_local_hit(saw, arm.pose.origin + Vector3.UP * 0.09, Vector3.DOWN, 44.0)
	_key(KEY_ENTER)
	_key(KEY_K)
	await _wait(26)
	_key(KEY_ENTER, false)
	_key(KEY_K, false)
	for index in 2:
		var blade := _part(saw, "saw", index)
		_check(blade.disabled_by == arm.data.id and blade.spin == 0 and not _model(saw).by_id[blade.data.id].is_visible_in_tree(),
			"fork loss disables and removes child %d" % index)
	_check(_part(saw, "flame").firing, "independent nozzle still works after arm loss")
	_local_hit(actor, Vector3(0.82, 0, 0), Vector3.LEFT, 46.0)
	var core := _part(saw, "core")
	_local_hit(saw, core.pose.origin + Vector3.UP * 0.17, Vector3.DOWN, 30.0)
	_key(KEY_UP)
	_key(KEY_K)
	await _wait(12)
	_key(KEY_UP, false)
	_key(KEY_K, false)
	_check(not actor.mobile and not saw.mobile and not saw.condition.control and not _part(saw, "flame").firing,
		"both drives gone or control core lost: no mobility; control loss stops tools")
	await _wait(592)
	_check(bout.report.get("method") == "double_ko" and bout.report.winner == -1 and bout.report.ballots.is_empty(),
		"simultaneous functional count-outs draw without a ballot")


func _corner() -> void:
	var spec := _build("wedge")
	await _arena(spec, spec, 8.0, false)
	var angles: Array[float] = []
	for slot in 2:
		var target := bout.fighters[slot]
		var point := Vector3(0.75 * slot, 0.0, -0.95)
		var hit := CombatImpact.new("vertical", target.to_global(point), target.global_basis.z,
			10.0, target.global_basis.z * 64.0)
		target.receive(hit)
		_check(hit.glancing == (slot == 1) and (hit.damage < 6 if slot else hit.damage == 10), "impact location changes the energy transferred")
	await _wait(3)
	for target in bout.fighters:
		angles.append(absf(target.angular_velocity.y))
	_check(angles[1] > angles[0] + 0.8, "same impulse at a corner produces greater yaw than center")


func _debrief() -> void:
	await _arena(_build("saw"), _build("wedge"), 8.0, false)
	var actor := bout.fighters[0]
	var blade := _part(actor, "saw")
	_local_hit(actor, blade.pose.origin + Vector3.UP * 0.10, Vector3.DOWN, 16.0)
	_key(KEY_SPACE)
	await _wait(12)
	_key(KEY_SPACE, false)
	_check(blade.spin > 0.0 and blade.spin < _part(actor, "saw", 1).spin * 0.65,
		"a damaged saw spins up slower than its healthy twin")
	for item in actor.condition.modules.values():
		if item.data.parent == "":
			_local_hit(actor, item.pose.origin + Vector3.UP * 0.29, Vector3.DOWN, 1.0)
	bout.time_left = 0.03
	await _wait(4)
	var hud := bout.get_node("HUD") as FightHud
	var first_page := hud._columns[0].text
	_tap(KEY_RIGHT)
	_check(hud._page == 1 and not hud._columns[0].text.is_empty() and hud._columns[0].text != first_page,
		"post-fight report pages through every damaged part")
	_tap(KEY_LEFT)
	_check(hud._columns[0].text == first_page, "return to damage page one")


func _righting() -> void:
	await _arena(_build("flipper"), _build("wedge"), 8.0, false)
	var actor := bout.fighters[0]
	_invert(actor)
	await _wait(75)
	_tap(KEY_SPACE)
	await _wait(135)
	_check(actor.mobile, "assembled flipper self-rights")
	_local_hit(actor, actor.condition.ramp.pose.origin, Vector3.BACK, 80.0)
	_invert(actor)
	await _wait(75)
	_key(KEY_SPACE)
	await _wait(125)
	_key(KEY_SPACE, false)
	_check(not actor.mobile and not actor.condition.ramp.intact(), "destroyed flipper cannot self-right")


func _live_ai() -> void:
	await _arena(_build("wedge"), _build("saw"), 8.0, false)
	_tap(KEY_TAB)
	var cpu := bout.fighters[1]
	await _wait(120)
	_check(_part(cpu, "flame").fuel < 6 and _part(cpu, "saw").hits + _part(cpu, "saw", 1).hits > 0,
		"live AI drives into range and uses both attack groups")
	_check(events.any(func(e: Dictionary) -> bool: return e.kind == "ram" and e.result.damage > 0),
		"physical chassis collision produces directional ram damage")
