class_name ArenaTracks
extends RefCounted
## Original procedural beds. Pulse and chase share a four-bar grid at 120 BPM.
const RATE := SoundBank.RATE
static var _bank: Dictionary[StringName, AudioStreamWAV] = {}


static func clip(cue: StringName) -> AudioStreamWAV:
	if not _bank.has(cue):
		var rng := RandomNumberGenerator.new()
		rng.seed = cue.hash()
		match cue:
			&"pulse", &"chase":
				_bank[cue] = SoundBank.bake(_music(cue == &"chase", rng), 0)
			&"workshop":
				_bank[cue] = SoundBank.bake(_workshop(rng), RATE / 4, cue)
			&"crowd", &"cheer":
				var cheer := cue == &"cheer"
				_bank[cue] = SoundBank.bake(_stands(cheer, rng), -1 if cheer else RATE / 4, cue)
	return _bank[cue]


static func _workshop(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var mix := PackedFloat32Array()
	mix.resize(RATE * 6)
	var fan := 0.0
	for i in mix.size():
		var t := float(i) / RATE
		fan = lerpf(fan, rng.randf_range(-1, 1), 0.07)
		mix[i] = (0.16 * sin(TAU * 99 * t) + fan) * (1.0 + 0.35 * sin(TAU * 0.4 * t))
		mix[i] += 0.05 * sin(TAU * 302 * t)
	# A distant wrench strikes, then an air hose vents.
	for start: float in [1.31, 1.61, 2.20, 4.49]:
		var vent := start > 4.0
		var index := int(RATE * start)
		for j in RATE:
			var t := float(j) / RATE
			var note := rng.randf_range(-1.0, 1.0) if vent else sin(TAU * t * 1211) + sin(TAU * t * 728)
			mix[index + j] += note * 0.17 * exp(-t * (4.0 if vent else 16.0))
	return mix


static func _stands(cheer: bool, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var mix := PackedFloat32Array()
	mix.resize(RATE * (2 if cheer else 4))
	var breath := 0.0
	for i in mix.size():
		breath = lerpf(breath, rng.randf_range(-1.0, 1.0), 0.18)
		mix[i] = breath
	# Staggered voices with a rising vowel and independent pitch drift.
	for i in (48 if cheer else 64):
		var index := rng.randi_range(0, RATE / 2 if cheer else RATE * 3)
		var period := rng.randf_range(0.4, 1.0)
		var hz := rng.randf_range(180, 362) if cheer else rng.randf_range(102, 235)
		var phase := 0.0
		for j in int(RATE * period):
			var shape := sin(PI * j / (RATE * period))
			phase += TAU * hz / RATE * (1.0 + 0.17 * shape)
			mix[index + j] += (sin(phase * 2.0) + 0.6 * sin(phase * 3.0)) * shape * 0.065
	if cheer:
		for i in mix.size():
			mix[i] *= minf(1.0, float(i) / 1900) * (1.0 - float(i) / mix.size())
	return mix


static func _music(chase: bool, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var mix := PackedFloat32Array()
	mix.resize(RATE * 8)
	var roots := [55.0, 55.0, 43.654, 48.999]
	var riff := [1.0, 1.5, 2.0, 2.378, 2.0, 1.5, 1.0, 0.75]
	var step := RATE / 4
	for beat in 32:
		var hz: float = roots[beat / 8]
		if chase:
			hz *= 4.0 * riff[beat % 8]
		elif beat % 8 in [1, 4, 7]:
			continue
		for j in step:
			var t := float(j) / RATE
			var phase := TAU * hz * t
			var note := 0.52 * sin(phase) + 0.23 * sin(phase * 2.0)
			var decay := exp(-t * (18.0 if chase else 11.0))
			var hit := 0.0
			if chase:
				hit = rng.randf_range(-1.0, 1.0) * exp(-t * (29 if beat % 4 == 2 else 128))
			elif beat % 8 in [0, 3, 6]:
				hit = sin(TAU * t * (46 + 111 * exp(-24 * t))) * exp(-17 * t)
			mix[beat * step + j] = (note * decay + 0.65 * hit) * minf(1.0, t * 400.0) * minf(1.0, (0.25 - t) * 80)
	return mix
