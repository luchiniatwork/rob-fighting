class_name RingVoice
extends RefCounted
## Small offline ring announcer. No OS speech queue: the voice is an ordinary
## pausable, stoppable mixer source. Original formant scores, not recordings.
const RATE := SoundBank.RATE
# Duration (ms), vocal pitch (Hz), first three formants (Hz), intensity.
# Zero pitch is unvoiced air; a silent segment closes the mouth for a stop.
const F := [130, 0, 1350, 3800, 6100, 0.42]
const T := [58, 0, 3100, 4800, 6100, 0.65]
const K := [62, 0, 1500, 1970, 2850, 0.60]
const REST := [68, 0, 0, 0, 0, 0.0]
const AI := [[150, 184, 795, 1250, 2620, 1.0], [105, 150, 385, 2090, 2810, 0.86], [52, 123, 310, 2340, 2860, 0.6]]
const SCORES := {
	&"fight": [F] + AI + [REST, T],
	&"ko": [K, [105, 160, 530, 1830, 2500, 1.0], [105, 180, 355, 2150, 2720, 0.93], REST,
		[178, 198, 535, 960, 2450, 1.0], [170, 133, 340, 755, 2320, 0.9]],
	&"time": [T] + AI + [[135, 110, 240, 1040, 2100, 0.52]],
	&"draw": [[28, 0, 1050, 1750, 3950, 0.65], [72, 153, 365, 1100, 1540, 0.6],
		[145, 160, 610, 930, 2550, 1.0], [162, 112, 590, 890, 2460, 0.78]],
	&"win": [[80, 131, 310, 715, 2230, 0.5], [120, 180, 440, 1970, 2570, 1.0],
		[86, 150, 390, 2010, 2700, 0.87], [135, 110, 260, 1670, 2430, 0.5]],
}
# Spanish calls: lucha, ka-o, tiempo, empate, gana. Same mixer and envelope.
const A := [140, 176, 820, 1380, 2730, 1.0]
const E := [95, 156, 520, 1900, 2510, 0.95]
const O := [165, 126, 530, 890, 2440, 0.91]
const M := [73, 112, 245, 1040, 2070, 0.56]
const ES := {
	&"fight": [[63, 117, 370, 1310, 2540, 0.72], [166, 182, 335, 810, 2390, 1.0],
		REST, [104, 0, 2310, 3440, 5470, 0.7], A],
	&"ko": [K, A, REST, O],
	&"time": [T, [65, 153, 320, 2180, 2900, 0.79], E, M, REST, [28, 0, 960, 2100, 3130, 0.6], O],
	&"draw": [E, M, REST, [32, 0, 1020, 2230, 3300, 0.59], A, REST, T, E],
	&"win": [[36, 0, 1240, 1680, 2610, 0.48], A, [82, 131, 275, 1680, 2550, 0.52],
		[169, 116, 770, 1420, 2680, 0.91]],
}
static var _bank: Dictionary[StringName, AudioStreamWAV] = {}


static func clip(cue: StringName) -> AudioStreamWAV:
	var spanish := L10n.locale == "es" and ES.has(cue)
	var key := StringName("es_" + String(cue)) if spanish else cue
	if not _bank.has(key):
		var voice := SoundBank.take(key)
		_bank[key] = voice if voice else _speak(ES[cue] if spanish else SCORES[cue])
	return _bank[key]


static func _speak(score: Array) -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = 3201
	var previous := REST
	var pulse := 0.0
	for index in score.size():
		var phone: Array = score[index]
		var count := int(RATE * phone[0] / 1000.0)
		var voiced: bool = phone[1] > 0
		var burst := PackedFloat32Array()
		if not voiced and phone[5] > 0:
			var noise := PackedFloat32Array()
			burst.resize(count)
			noise.resize(count)
			for i in count:
				noise[i] = rng.randf_range(-1, 1)
			for band in 3:
				CombatFoley.resonate(noise, burst, phone[2 + band], 920, 0.43)
		var join: bool = previous[1] > 0 and voiced
		var release: bool = not voiced or index == score.size() - 1 or score[index + 1][1] == 0
		for i in count:
			var blend := smoothstep(0.0, count * 0.78, i) if join else 1.0
			var level := lerpf(previous[5], phone[5], blend)
			if not join:
				level *= minf(1.0, i / 145.0)
			if release:
				level *= minf(1.0, (count - i) / (510.0 if voiced else 235.0))
			var value := 0.0
			if voiced:
				# A glottal closure excites three damped resonances. Glide
				# continuously between vowel targets in a diphthong.
				var hz := lerpf(previous[1], phone[1], blend)
				pulse = fmod(pulse + hz / RATE, 1.0)
				var age := pulse / hz
				for band in 3:
					var formant := lerpf(previous[2 + band], phone[2 + band], blend)
					var envelope := exp(-age * (390 + 160 * band)) * (1.0 - pulse * pulse)
					value += sin(TAU * age * formant) * envelope / (1.0 + 0.92 * band)
			elif not burst.is_empty():
				value = burst[i]
			samples.append(value * level)
		previous = phone
	return SoundBank.bake(samples, -1)
