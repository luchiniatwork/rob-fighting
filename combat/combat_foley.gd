class_name CombatFoley
extends RefCounted
## Original mono samples. Excite damped mechanical resonances with friction,
## teeth and short contacts. Bake once, never synthesize in a physics tick.
const RATE := 24000
const LOOPS := [&"drive", &"rotor", &"jet"]
const HITS := [&"slam", &"scrape", &"break"]
static var _bank: Dictionary[StringName, AudioStreamWAV] = {}


static func clip(kind: StringName) -> AudioStreamWAV:
	if _bank.has(kind):
		return _bank[kind]
	var rng := RandomNumberGenerator.new()
	rng.seed = kind.hash()
	var loop := kind in LOOPS
	var samples := _machine(kind, rng) if loop else _contact(kind, rng)
	var wave := AudioStreamWAV.new()
	wave.mix_rate = RATE
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	if loop:
		# Blend through the loop point into the already running filter state.
		var overlap := int(0.08 * RATE)
		for i in overlap:
			var end := samples.size() - overlap + i
			samples[end] = lerpf(samples[end], samples[i], float(i) / overlap)
		wave.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wave.loop_begin = overlap
		wave.loop_end = samples.size()
	var pcm := PackedByteArray()
	pcm.resize(samples.size() * 2)
	for i in samples.size():
		# Soft saturation keeps isolated metal clicks from clipping the sample.
		pcm.encode_s16(i * 2, roundi(29000.0 * tanh(samples[i])))
	wave.data = pcm
	_bank[kind] = wave
	return wave


# A two-pole resonator. Narrow bands ring after a strike; broad ones carry
# friction and the low, short-lived flex of the chassis.
static func _band(source: PackedFloat32Array, mix: PackedFloat32Array,
		hz: float, width_hz: float, gain: float) -> void:
	var radius := exp(-PI * width_hz / RATE)
	var angle := TAU * hz / RATE
	var pole := 2.0 * radius * cos(angle)
	var loss := radius * radius
	var feed := gain * sin(angle) * sqrt(2.0 * (1.0 - loss))
	var previous := 0.0
	var older := 0.0
	for i in source.size():
		var value := feed * source[i] + pole * previous - loss * older
		mix[i] += value
		older = previous
		previous = value


static func _machine(kind: StringName, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var source := PackedFloat32Array()
	source.resize(int(RATE * 1.4))
	var pulse := 0.0
	var next := 0
	var flutter := 0.0
	for i in source.size():
		# Uneven tread or tooth spacing; the jet has turbulence, not a pulse train.
		if i == next and kind != &"jet":
			pulse = rng.randf_range(0.4, 1.0)
			next += rng.randi_range(380, 460) if kind == &"drive" else rng.randi_range(100, 113)
		flutter = lerpf(flutter, rng.randf_range(-1.0, 1.0), 0.004)
		source[i] = rng.randf_range(-1.0, 1.0) * (0.45 + 2.7 * flutter + pulse)
		pulse *= 0.958
	var mix := PackedFloat32Array()
	mix.resize(source.size())
	match kind:
		&"drive":
			_band(source, mix, 106, 55, 0.95)
			_band(source, mix, 385, 39, 0.54)
			_band(source, mix, 1650, 990, 0.29)
		&"rotor":
			_band(source, mix, 194, 48, 0.46)
			_band(source, mix, 742, 37, 0.50)
			_band(source, mix, 2080, 1320, 0.52)
		&"jet":
			_band(source, mix, 94, 95, 0.98)
			_band(source, mix, 460, 420, 0.66)
			_band(source, mix, 3300, 2500, 0.45)
	return mix


static func _contact(kind: StringName, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var source := PackedFloat32Array()
	var scrape := kind == &"scrape"
	# Release short scrapes quickly so sustained twin-saw hits don't starve a break.
	source.resize(int(RATE * (0.32 if scrape else 0.62)))
	_burst(source, rng, 0.0, 0.009, 1.65)
	_burst(source, rng, 0.014, 0.018, 0.73)
	match kind:
		&"piston":
			_burst(source, rng, 0.021, 0.081, 0.65) # valve exhaust
			_burst(source, rng, 0.109, 0.008, 1.14) # end stop
		&"scrape", &"break":
			# A saw catches repeatedly; torn fasteners scatter and settle.
			var gap := 0.012 if scrape else 0.064
			for i in 7:
				_burst(source, rng, (i + rng.randf_range(0.4, 1.0)) * gap, 0.007, 1.2 - 0.14 * i)
		&"slam":
			_burst(source, rng, 0.043, 0.024, 0.34)
	var mix := PackedFloat32Array()
	mix.resize(source.size())
	_band(source, mix, 82, 24, 0.21 if scrape else 1.52)
	_band(source, mix, 231, 47, 0.84)
	_band(source, mix, 1174 if scrape else 653, 9, 0.34 if kind == &"piston" else 0.65)
	_band(source, mix, 2713, 72, 0.62 if scrape else 0.31)
	for i in source.size():
		mix[i] += source[i] * 0.44
		# Short, diffuse returns off the arena walls.
		if i >= 719:
			mix[i] -= 0.13 * mix[i - 719]
		if i >= 1063:
			mix[i] += 0.19 * mix[i - 1063]
	return mix


static func _burst(source: PackedFloat32Array, rng: RandomNumberGenerator,
		start_s: float, decay_s: float, level: float) -> void:
	var decay := exp(-1.0 / (decay_s * RATE))
	for i in range(int(start_s * RATE), source.size()):
		source[i] += level * rng.randf_range(-1.0, 1.0)
		level *= decay
		if level < 0.001:
			break
