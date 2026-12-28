class_name MachineAudio
extends Node
## Read actual actuators, never raw inputs. One bounded set per fighter; use
## the fastest surviving rotor and the most heavily loaded drive on each body.
signal accent(weight: float)
var _voices: Array[Dictionary] = []
var _gain := 0.0


func setup(gain_db: float) -> void:
	_gain = gain_db
	for slot in 2:
		var voices := {}
		for kind in [&"drive", &"rotor", &"jet", &"piston", &"landing", &"stall"]:
			var voice := SoundBank.spatial(self)
			voice.stream = CombatFoley.clip(kind)
			voices[kind] = voice
		_voices.append(voices)


func stop() -> void:
	for voices in _voices:
		for voice: AudioStreamPlayer3D in voices.values():
			voice.stop()


func update(slot: int, body: Fighter) -> void:
	if _voices.is_empty():
		return
	var voices := _voices[slot]
	var load := 0.0
	var stalled: RobotCondition.Module
	if body.running_gear:
		for wheel in body.running_gear.wheels:
			if wheel.intact():
				load = maxf(load, wheel.load)
				if wheel.stalled:
					stalled = wheel
	else:
		load = absf(body.command.throttle) if body.mobile else 0.0
	var travel := body.linear_velocity.slide(Vector3.UP).length()
	var speed := clampf(travel / maxf(0.01, body.top_speed()), 0.0, 1.0)
	var roll := 0.32 * speed if body.mobile else 0.0
	_loop(voices.drive, body.global_position, maxf(load, roll), 0.76 + speed * 0.57 + 0.11 * load, -19.0)
	var landing := body.landing_speed()
	if landing > 1.6:
		var weight := clampf(landing / 5.0, 0.0, 1.0)
		_shot(voices.landing, body.global_position, lerpf(-14.0, -5.0, weight), lerpf(1.08, 0.85, weight))
		accent.emit(weight * 0.65)
	var spin := 0.0
	var disk := body.global_position
	var jet := false
	var nozzle := body.global_position
	var strike := body.reloading == Fighter.RELOAD and body.condition.power > 0.0 \
		and (not body.condition.ramp or body.condition.ramp.intact())
	var piston := body.global_position
	for item in body.condition.tools:
		if not item.intact():
			continue
		if item.spin > spin:
			spin = item.spin
			disk = body.to_global(item.pose.origin)
		if item.stalled and item.load > 0:
			stalled = item
		if item.data.weapon == "flame" and item.firing:
			jet = true
			nozzle = body.to_global(item.pose.origin)
		if (item.data.weapon == "hammer" and item.cooldown == RobotWeapons.HAMMER_RESET) \
				or ((item.data.weapon == "lifter" or item.data.has("link")) and item.stroke > 0 \
				and item.previous_pose.is_equal_approx(item.data.transform)):
			strike = true
			piston = body.to_global(item.pose.origin)
	_loop(voices.rotor, disk, spin, 0.47 + spin * 0.79, -18.0)
	_loop(voices.jet, nozzle, float(jet), 1.0, -16.0)
	if strike:
		_shot(voices.piston, piston, -11.0, 1.05 if body.spec.weapon == &"flipper" else 0.82)
	if stalled and body.condition.power > 0.0:
		if not voices.stall.playing:
			accent.emit(0.55)
		_loop(voices.stall, body.to_global(stalled.pose.origin), 1.0, 1.0, -12.0)
	elif voices.stall.playing:
		voices.stall.stop()


func _shot(voice: AudioStreamPlayer3D, point: Vector3, level: float, pitch: float) -> void:
	voice.global_position = point
	voice.volume_db = _gain + level
	voice.pitch_scale = pitch
	voice.play()


func _loop(voice: AudioStreamPlayer3D, point: Vector3, strength: float, pitch: float, level: float) -> void:
	if strength < 0.02:
		if voice.playing:
			voice.stop()
		return
	voice.global_position = point
	voice.pitch_scale = pitch
	voice.volume_db = level + _gain + linear_to_db(strength)
	if not voice.playing:
		voice.play()
