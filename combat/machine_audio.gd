class_name MachineAudio
extends Node
## Read the actual actuator states, never raw inputs. A fixed number of voices
## belongs to this bout. No bus or listener state survives a scene change.
var _voices: Array[Dictionary] = []
var _gain := 0.0


func setup(gain_db: float) -> void:
	_gain = gain_db
	for slot in 2:
		var voices := {}
		for kind in [&"drive", &"rotor", &"jet", &"piston", &"slam"]:
			var voice := AudioStreamPlayer.new()
			voice.stream = CombatFoley.clip(kind)
			add_child(voice)
			voices[kind] = voice
		_voices.append(voices)


func stop() -> void:
	for voices in _voices:
		for voice: AudioStreamPlayer in voices.values():
			voice.stop()


func update(slot: int, body: Fighter) -> void:
	if _voices.is_empty():
		return
	var voices := _voices[slot]
	var thrust := maxf(absf(body.command.throttle), absf(body.command.steering))
	var load := thrust * (body.condition.drive.x + body.condition.drive.y) * 0.5
	var travel := body.linear_velocity.slide(Vector3.UP).length()
	var speed := clampf(travel / maxf(0.01, body.top_speed()), 0.0, 1.0)
	# A loaded motor growls at a standstill. Rolling adds tread noise as it coasts.
	var roll := 0.32 * speed if body.mobile else 0.0
	_loop(voices.drive, maxf(load, roll), 0.76 + speed * 0.57 + 0.11 * thrust, -20.0)
	var landing := body.landing_speed()
	if landing > 1.6:
		var weight := clampf(landing / 5.0, 0.0, 1.0)
		voices.slam.volume_db = _gain + lerpf(-16.0, -8.0, weight)
		voices.slam.pitch_scale = lerpf(1.01, 0.71, weight)
		voices.slam.play()
	var spin := 0.0
	var jet := false
	var strike := body.reloading == Fighter.RELOAD and body.condition.power > 0.0 \
		and (not body.condition.ramp or body.condition.ramp.intact())
	for item in body.condition.tools:
		if not item.intact():
			continue
		spin = maxf(spin, item.spin)
		if item.data.weapon == "flame" and item.firing:
			jet = true
		if item.data.weapon == "hammer" and item.cooldown == RobotWeapons.HAMMER_RESET:
			strike = true
		if item.data.weapon == "lifter" and item.stroke > 0 and item.previous_pose == item.data.transform:
			strike = true
	_loop(voices.rotor, spin, 0.47 + spin * 0.79, -18.0)
	_loop(voices.jet, float(jet), 1.0, -15.0)
	if strike:
		voices.piston.volume_db = -11.0 + _gain
		voices.piston.pitch_scale = 1.05 if body.spec.weapon == &"flipper" else 0.82
		voices.piston.play()


func _loop(voice: AudioStreamPlayer, strength: float, pitch: float, level: float) -> void:
	if strength < 0.02:
		if voice.playing:
			voice.stop()
		return
	voice.pitch_scale = pitch
	voice.volume_db = level + _gain + linear_to_db(strength)
	if not voice.playing:
		voice.play()
