class_name MachineAudio
extends Node
## Read the actual actuator states, never raw inputs. A fixed number of voices
## belongs to this bout. No bus or listener state survives a scene change.
const RATE := 22050
const LOOPS := [&"drive", &"rotor", &"jet"]
static var _bank: Dictionary[StringName, AudioStreamWAV] = {}
var _voices: Array[Dictionary] = []
var _gain := 0.0


func setup(gain_db: float) -> void:
	_gain = gain_db
	for slot in 2:
		var voices := {}
		for kind in [&"drive", &"rotor", &"jet", &"piston"]:
			var voice := AudioStreamPlayer.new()
			voice.stream = _clip(kind)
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
	var speed := clampf(body.linear_velocity.length() / body.spec.top_speed, 0.0, 1.0)
	_loop(voices.drive, load, 0.74 + speed * 0.72, -22.0)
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
	_loop(voices.rotor, spin, 0.50 + spin * 1.25, -18.0)
	_loop(voices.jet, float(jet), 1.0, -13.0)
	if strike:
		voices.piston.volume_db = -9.0 + _gain
		voices.piston.pitch_scale = 1.2 if body.spec.weapon == &"flipper" else 0.82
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


# Periodic harmonics for the motor and blade, filtered noise for a gas jet,
# descending knock with an exhaust tail for the pneumatic tools.
static func _clip(kind: StringName) -> AudioStreamWAV:
	if _bank.has(kind):
		return _bank[kind]
	var clip := AudioStreamWAV.new()
	clip.mix_rate = RATE
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	var pcm := PackedByteArray()
	pcm.resize(RATE) # Half a second of mono 16-bit samples.
	var rng := RandomNumberGenerator.new()
	rng.seed = 612
	var hiss := 0.0
	for i in pcm.size() / 2:
		var t := float(i) / RATE
		var phase := TAU * t
		var sample := 0.0
		hiss = lerpf(hiss, rng.randf_range(-1.0, 1.0), 0.36)
		match kind:
			&"drive": sample = 0.40 * sin(94 * phase) + 0.16 * sin(282 * phase) + 0.07 * sin(564 * phase)
			&"rotor": sample = sin(252 * phase) * (0.28 + 0.08 * sin(26 * phase)) + 0.12 * sin(758 * phase)
			&"jet": sample = hiss * (0.70 + 0.16 * sin(32 * phase)) + 0.14 * sin(68 * phase)
			&"piston": sample = 0.55 * sin(phase * (220 - 500 * t)) * exp(-23 * t) + hiss * exp(-10 * t)
		pcm.encode_s16(i * 2, roundi(32767.0 * clampf(sample, -1.0, 1.0)))
	clip.data = pcm
	if kind in LOOPS:
		clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
		clip.loop_end = pcm.size() / 2
	_bank[kind] = clip
	return clip
