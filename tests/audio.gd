extends "res://tests/free_flow.gd"
## Fresh saves only. Add -- --capture on a display for Master PCM measurements.
## Fixture: a synthetic tone, deliberately NOT an industrial field recording.
var meter := AudioEffectCapture.new()


func _run() -> void:
	if FileAccess.file_exists(FreeSettings.PATH) or FileAccess.file_exists(PROFILE) or DirAccess.dir_exists_absolute("user://audio"):
		push_error("Use fresh XDG_DATA_HOME")
		quit(1)
		return
	_preferences()
	_bank()
	await _options()
	if capture:
		meter.buffer_length = 10.0
		AudioServer.add_bus_effect(0, meter)
		await _levels()
		await _workshop()
		AudioServer.remove_bus_effect(0, AudioServer.get_bus_effect_count(0) - 1)
	menu.free()
	await _wait(10)
	print("Audio: %d failed" % failed)
	quit(1 if failed else 0)


func _preferences() -> void:
	for version in [1, 2, 3]:
		var raw := JSON.stringify({"version": version, "sound": false, "steady": true, "quiet": true,
			"markers": false, "high_quality": true, "mix": {"effects": 50, "ambience": 0, "music": 20, "speech": 80}})
		var file := FileAccess.open(FreeSettings.PATH, FileAccess.WRITE)
		file.store_string(raw)
		file.close()
		var settings := FreeSettings.new()
		_check(settings.quiet and not settings.sound and not settings.markers and settings.steady
			and settings.high_quality == (version >= 2) and settings.mix.effects == (50 if version == 3 else 100)
			and FileAccess.get_file_as_string(FreeSettings.PATH) == raw, "read v%d without writing or enabling sound" % version)
		_check(settings.save() and FreeSettings.new().mix == settings.mix, "v%d saves all levels" % version)
	var invalid := FileAccess.open(FreeSettings.PATH, FileAccess.WRITE)
	invalid.store_string('{"version":3,"sound":false,"steady":false,"mix":{"effects":101,"ambience":-10,"music":"50","speech":1.5}}')
	invalid.close()
	var fallback := FreeSettings.new()
	_check(not fallback.sound and fallback.mix.values().count(100) == 4, "bad channel data cannot defeat mute")
	DirAccess.remove_absolute(FreeSettings.PATH)


func _bank() -> void:
	var bus := AudioServer.get_bus_index(SoundBank.BUS)
	_check(bus > 0 and AudioServer.get_bus_effect(bus, 0) is AudioEffectHardLimiter, "dedicated limited mix, Master untouched")
	var known: Array[PackedByteArray] = []
	for cue in RingVoice.SCORES:
		var voice := RingVoice.clip(cue)
		_check(voice.get_length() > 0.3 and voice.loop_mode == AudioStreamWAV.LOOP_DISABLED and voice.data not in known
			and voice.data.count(0) < voice.data.size() / 2, "distinct spoken one-shot: " + cue)
		known.append(voice.data)
	for cue in [&"crowd", &"cheer", &"workshop", &"pulse", &"chase"]:
		var track := ArenaTracks.clip(cue)
		_check(track == ArenaTracks.clip(cue) and track.data not in known and track.data.count(0) < track.data.size() / 2
			and (track.loop_mode == AudioStreamWAV.LOOP_DISABLED) == (cue == &"cheer"), "cached track: " + cue)
		known.append(track.data)
	for venue in 3:
		var room := CombatFoley.reflection(&"slam", venue)
		_check(room.data not in known and room.data.slice(0, 850).count(0) == 850, "distinct delayed return %d" % venue)
		known.append(room.data)
	for cue in [&"landing", &"stall", &"break"]:
		var wave := CombatFoley.clip(cue)
		_check(wave.data not in known and wave.data.count(0) < wave.data.size() / 2, "distinct failure or landing: " + cue)
		known.append(wave.data)
	var path := "user://audio/gate.wav"
	DirAccess.make_dir_absolute("user://audio")
	var junk := FileAccess.open(path, FileAccess.WRITE)
	junk.store_string("not WAV")
	junk.close()
	_check(not SoundBank.take(&"gate") and not SoundBank.take(&"../gate"), "reject bad or out-of-bank take")
	var tone := PackedFloat32Array()
	tone.resize(SoundBank.RATE)
	for i in tone.size():
		tone[i] = 0.33 * sin(TAU * i * 880 / SoundBank.RATE)
	var fixture := SoundBank.bake(tone, -1)
	_check(fixture.save_to_wav(path) == OK and SoundBank.take(&"gate").data == fixture.data, "real PCM16 fixture import")
	var rng := RandomNumberGenerator.new()
	rng.seed = (&"gate").hash()
	var dry := SoundBank.bake(CombatFoley._machine(&"gate", rng), int(SoundBank.RATE * 0.08))
	var mixed := CombatFoley.clip(&"gate")
	_check(mixed.data != dry.data and mixed.data.slice(48000, 51000) == dry.data.slice(48000, 51000),
		"recording layered over procedural gate, unchanged outside fixture")
	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute("user://audio")


func _options() -> void:
	menu = load("res://core/main_menu.tscn").instantiate()
	root.add_child(menu)
	current_scene = menu
	await _wait(4)
	_click(_node("Settings"))
	await _wait(4)
	for i in 4:
		_tap(KEY_DOWN)
	_check(_node("Mix").has_focus(), "keyboard reaches mix after graphics")
	_joy(JOY_BUTTON_A)
	await _wait(4)
	_check(_node("Effects").has_focus(), "mix enters on effects")
	_joy(JOY_BUTTON_A)
	await _wait(4)
	var popup := (_node("Effects") as OptionButton).get_popup()
	_check(popup.visible and popup.get_focused_item() == 10, "opens on Full")
	await process_frame
	_button(3, JOY_BUTTON_DPAD_UP)
	await _wait(4)
	_button(3, JOY_BUTTON_DPAD_UP, false)
	await _wait(3)
	_check(popup.get_focused_item() == 9, "pad reaches 90%")
	_joy(JOY_BUTTON_A)
	await _wait(4)
	_select("Ambience", 5)
	_select("Speech", 0)
	_select("Music", 7)
	var levels := {"effects": 90, "ambience": 50, "speech": 0, "music": 70}
	_check(FreeSettings.new().mix == levels, "D-pad selects 90%, saved independently of other selectors")
	await _screen("mix")
	_joy(JOY_BUTTON_B)
	await _wait(4)
	_check(_node("Mix").has_focus(), "back restores mix focus")
	_select("Audio", 0)
	_check(not FreeSettings.new().sound and FreeSettings.new().mix == levels, "Off retains mix")
	_select("Audio", 1)
	_check(FreeSettings.new().quiet and FreeSettings.new().mix == levels, "Quiet retains mix")
	_tap(KEY_ESCAPE)
	await _wait(4)


func _levels() -> void:
	for channel in FreeSettings.CHANNELS:
		var reference := 0.0
		for percent in [100, 50, 0]:
			var settings := FreeSettings.new()
			settings.quiet = false
			for key in FreeSettings.CHANNELS:
				settings.mix[key] = percent if key == channel else 0
			# A freed scene can still have one queued mixer block. Drain it
			# before identifying the new channel's onset, including on fast GPUs.
			meter.clear_buffer()
			var drain := int(AudioServer.get_mix_rate() * 0.2)
			var deadline := Time.get_ticks_msec() + 6000
			while not meter.can_get_buffer(drain) and Time.get_ticks_msec() < deadline:
				await process_frame
			_check(meter.can_get_buffer(drain), "drain previous mixer output")
			meter.clear_buffer()
			bout = SCENE.instantiate()
			bout.configure(RobotAssembly.build(RobotBlueprint.starter()), RobotAssembly.build(RobotBlueprint.starter("wedge")), true)
			settings.apply(bout)
			root.add_child(bout)
			if channel == "effects":
				await _wait(5)
				meter.clear_buffer()
				_strike_at(-6)
			var power := await measure("%s-%d" % [channel, percent], 0.82, percent > 0)
			var total := power.x + power.y
			if percent == 100:
				reference = total
				_check(total > 0.01, channel + " is audible in isolation")
				if channel == "effects":
					meter.clear_buffer()
					_strike_at(6)
					var right := await measure("right", 0.82, true)
					_check(power.x > 2.0 * power.y and right.y > 2.0 * right.x, "mirrored hits favor corresponding ear by >3 dB")
			elif percent == 50:
				var ratio := sqrt(total / maxf(0.001, reference))
				print(channel, " amplitude ratio ", ratio)
				_check(ratio > 0.39 and ratio < 0.61, channel + " at half amplitude")
			else:
				_check(total == 0, channel + " at zero is silent")
			bout.free()


func _strike_at(x: float) -> void:
	bout.effects._rng.seed = 50
	bout.effects.burst(CombatImpact.new("saw", Vector3(x, 0.4, 0), Vector3.RIGHT, 40.0), true)


func _workshop() -> void:
	_click(_node("Library"))
	await _wait(4)
	var full := 0.0
	for mode in [2, 1, 0]:
		menu.settings.sound = mode > 0
		menu.settings.quiet = mode == 1
		_click(_node("Edit"))
		await _wait(6)
		var host := menu.get_node("Practice") as Practice
		meter.clear_buffer()
		var power := await measure("workshop-%d" % mode, 0.65)
		if mode == 2:
			full = power.x + power.y
			_check(full > 0.01, "workshop audible")
		elif mode == 1:
			var ratio := sqrt((power.x + power.y) / full)
			print("Quiet amplitude ratio ", ratio)
			_check(absf(ratio - db_to_linear(-12)) < 0.05, "Quiet attenuates deck by 12 dB")
		else:
			_check(power == Vector2.ZERO, "Off mutes workshop")
		_click(host.workshop.ui.test)
		await _wait(6)
		_check(not host._ambience or not host._ambience.playing, "deck stopped in practice")
		_key(KEY_W)
		meter.clear_buffer()
		power = await measure("practice-%d" % mode, 0.45)
		_key(KEY_W, false)
		_check((power == Vector2.ZERO) == (mode == 0), "master applied in practice")
		_tap(KEY_R)
		_tap(KEY_TAB)
		await _wait(5)
		_check(host.bout.local_versus and host.bout.machinery._voices.size() == (2 if mode else 0), "repeat and switch without stacking")
		_tap(KEY_ESCAPE)
		await _wait(6)
		_check(not host.bout and (not host._ambience or host._ambience.playing), "same deck resumes")
		_tap(KEY_ESCAPE)
		await _wait(6)
		meter.clear_buffer()
		_check(await measure("library-%d" % mode, 0.25) == Vector2.ZERO, "no voices left in library")


func measure(label: String, seconds: float, align_onset := false) -> Vector2:
	var frames := int(AudioServer.get_mix_rate() * seconds)
	# Mixer buffers are independent of simulation ticks. Compare equal windows
	# from the first audible sample. Never trim a silence check.
	var padding := int(AudioServer.get_mix_rate() * 0.35) if align_onset else 0
	var end := Time.get_ticks_msec() + 6000
	while not meter.can_get_buffer(frames + padding) and Time.get_ticks_msec() < end:
		await process_frame
	_check(meter.can_get_buffer(frames + padding), "received PCM for " + label)
	if not meter.can_get_buffer(frames + padding):
		return Vector2.ZERO
	var data := meter.get_buffer(frames + padding)
	var start := 0
	if align_onset:
		while start < padding and data[start] == Vector2.ZERO:
			start += 1
		_check(start < padding, "onset within capture margin for " + label)
	var power := Vector2.ZERO
	var peak := 0.0
	var pcm := PackedByteArray()
	pcm.resize(4 * frames)
	for i in frames:
		var pair := data[start + i]
		power += pair * pair
		peak = maxf(peak, maxf(absf(pair.x), absf(pair.y)))
		pcm.encode_s16(i * 4, roundi(pair.x * 32767))
		pcm.encode_s16(i * 4 + 2, roundi(pair.y * 32767))
	print(label, " frames=", frames, " peak=", peak, " energy=", power, " RMS=", sqrt((power.x + power.y) / (2.0 * frames)))
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.stereo = true
	wave.mix_rate = int(AudioServer.get_mix_rate())
	wave.data = pcm
	_check(peak < 0.9 and wave.save_to_wav("user://" + label + ".wav") == OK, "no clipping: " + label)
	return power
