class_name SoundBank
extends RefCounted
## Only immutable clips are shared. No player, listener or mix setting is global.
## Optional original takes: user://audio/<cue>.wav. Read once at first bake.
const BUS := &"Game"
const RATE := 24000
const MAX_BYTES := RATE * 2 * 8 + 44


static func gain(master_db: float, percent: int) -> float:
	return master_db + linear_to_db(percent * 0.01) if percent > 0 else -INF


static func player(parent: Node, stream: AudioStream, level: float) -> AudioStreamPlayer:
	var voice := AudioStreamPlayer.new()
	voice.bus = BUS
	voice.stream = stream
	voice.volume_db = level
	parent.add_child(voice)
	return voice


static func spatial(parent: Node) -> AudioStreamPlayer3D:
	var voice := AudioStreamPlayer3D.new()
	voice.bus = BUS
	# The ring microphone sits halfway between the camera and the deck.
	voice.unit_size = 7.0
	voice.max_db = 0.0
	voice.panning_strength = 1.8
	voice.attenuation_filter_cutoff_hz = 12000
	parent.add_child(voice, false, Node.INTERNAL_MODE_BACK)
	return voice


# Strict canonical PCM16, mono, little endian. Reject malformed/oversized
# optional files before passing data to the mixer. Never import arbitrary paths.
static func take(cue: StringName) -> AudioStreamWAV:
	if not String(cue).is_valid_identifier():
		return null
	var file := FileAccess.open("user://audio/%s.wav" % cue, FileAccess.READ)
	if not file or file.get_length() > MAX_BYTES or file.get_length() < 44 + RATE / 10:
		return null
	var size := file.get_length()
	var header := file.get_buffer(44)
	if header.size() != 44 or header.slice(0, 4).get_string_from_ascii() != "RIFF" \
			or header.decode_u32(4) != size - 8 or header.slice(8, 16).get_string_from_ascii() != "WAVEfmt " \
			or header.decode_u32(16) != 16 or header.decode_u16(20) != 1 or header.decode_u16(22) != 1 \
			or header.decode_u32(24) != RATE or header.decode_u32(28) != RATE * 2 \
			or header.decode_u16(32) != 2 or header.decode_u16(34) != 16 \
			or header.slice(36, 40).get_string_from_ascii() != "data" \
			or size % 2 != 0 or header.decode_u32(40) != size - 44:
		return null
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = RATE
	wave.data = file.get_buffer(size - 44)
	return wave if wave.data.size() == size - 44 else null


static func bake(samples: PackedFloat32Array, overlap := 0, layer := &"") -> AudioStreamWAV:
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = RATE
	var recording := take(layer) if layer != &"" else null
	if recording:
		var pcm := recording.data
		var length := mini(samples.size(), pcm.size() / 2)
		for i in length:
			var fade := minf(1.0, (length - i) / 480.0)
			samples[i] += 0.58 * fade * pcm.decode_s16(i * 2) / 32768.0
	if overlap > 0:
		for i in overlap:
			var end := samples.size() - overlap + i
			samples[end] = lerpf(samples[end], samples[i], float(i) / overlap)
	wave.loop_mode = AudioStreamWAV.LOOP_FORWARD if overlap >= 0 else AudioStreamWAV.LOOP_DISABLED
	wave.loop_begin = maxi(0, overlap)
	wave.loop_end = samples.size()
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, roundi(29000.0 * tanh(samples[i])))
	wave.data = bytes
	return wave
