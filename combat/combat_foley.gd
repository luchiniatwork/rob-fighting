class_name CombatFoley
extends RefCounted
## Original mono samples. Excite damped mechanical resonances with friction,
## teeth and short contacts. Bake once, never synthesize in a physics tick.
const RATE := SoundBank.RATE
const LOOPS := [&"drive", &"rotor", &"jet", &"stall", &"gate"]
const HITS := [&"slam", &"scrape", &"break"]
static var _rooms: Dictionary[String, AudioStreamWAV] = {}
static var _bank: Dictionary[StringName, AudioStreamWAV] = {}


static func clip(kind: StringName) -> AudioStreamWAV:
	if _bank.has(kind):
		return _bank[kind]
	var rng := RandomNumberGenerator.new()
	rng.seed = kind.hash()
	var loop := kind in LOOPS
	var samples := _machine(kind, rng) if loop else _contact(kind, rng)
	var wave := SoundBank.bake(samples, int(0.08 * RATE) if loop else -1, kind)
	_bank[kind] = wave
	return wave


# A separate diffuse return, mixed under the directional strike. Concrete
# Foundry, open piers and parallel steel walls have different tap spacings.
# Baking the response lets the scene pause/clear the tail with the dry voice.
static func reflection(kind: StringName, venue: int) -> AudioStreamWAV:
	var key := "%d:%s" % [venue, kind]
	if _rooms.has(key):
		return _rooms[key]
	var delay := 719
	var strength := 0.30
	match venue:
		FoundryArena.Venue.BREAKWATER:
			delay = 1589
			strength = 0.11
		FoundryArena.Venue.SWITCHYARD:
			delay = 443
			strength = 0.41
	var data := clip(kind).data
	var mix := PackedFloat32Array()
	mix.resize(data.size() / 2 + delay * 5)
	for i in (data.size() / 2):
		var value := strength * data.decode_s16(i * 2) / 32768.0
		mix[i + delay] += value
		mix[i + delay * 2 + 109] -= value * 0.65
		mix[i + delay * 4 + 173] += value * 0.39
	_rooms[key] = SoundBank.bake(mix, -1)
	return _rooms[key]


# A two-pole resonator. Narrow bands ring after a strike; broad ones carry
# friction and the low, short-lived flex of the chassis.
static func resonate(source: PackedFloat32Array, mix: PackedFloat32Array,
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
			resonate(source, mix, 106, 55, 0.95)
			resonate(source, mix, 385, 39, 0.54)
			resonate(source, mix, 1650, 990, 0.29)
		&"stall":
			# Three pulses per second with a descending electrical whine.
			for i in mix.size():
				var t := fmod(float(i) / RATE, 0.33)
				var buzz := sin(TAU * t * (530.0 - 680.0 * t)) + 0.42 * sin(TAU * t * 117.0)
				mix[i] = (buzz + source[i] * 0.3) * 0.65 * sin(PI * minf(t / 0.22, 1.0))
		&"gate":
			resonate(source, mix, 151, 21, 0.76)
			resonate(source, mix, 961, 40, 0.31)
		&"rotor":
			resonate(source, mix, 194, 48, 0.46)
			resonate(source, mix, 742, 37, 0.50)
			resonate(source, mix, 2080, 1320, 0.52)
		&"jet":
			resonate(source, mix, 94, 95, 0.98)
			resonate(source, mix, 460, 420, 0.66)
			resonate(source, mix, 3300, 2500, 0.45)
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
		&"landing":
			_burst(source, rng, 0.055, 0.035, 1.2)
		&"slam":
			_burst(source, rng, 0.043, 0.024, 0.34)
	var mix := PackedFloat32Array()
	mix.resize(source.size())
	if kind == &"landing":
		resonate(source, mix, 64, 21, 2.1)
		resonate(source, mix, 148, 36, 1.1)
		return mix
	resonate(source, mix, 82, 24, 0.21 if scrape else 1.52)
	resonate(source, mix, 231, 47, 0.84)
	resonate(source, mix, 1174 if scrape else 653, 9, 0.34 if kind == &"piston" else 0.65)
	resonate(source, mix, 2713, 72, 0.62 if scrape else 0.31)
	for i in source.size():
		mix[i] += source[i] * 0.44
	return mix


static func _burst(source: PackedFloat32Array, rng: RandomNumberGenerator,
		start_s: float, decay_s: float, level: float) -> void:
	var decay := exp(-1.0 / (decay_s * RATE))
	for i in range(int(start_s * RATE), source.size()):
		source[i] += level * rng.randf_range(-1.0, 1.0)
		level *= decay
		if level < 0.001:
			break
