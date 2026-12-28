class_name ArenaAudio
extends Node
## One sound stage per live round. No scoring, input, save or replay callbacks
## originate here. Track the shared camera, not either player's robot.
var _listener: AudioListener3D
var _crowd: AudioStreamPlayer
var _cheer: AudioStreamPlayer
var _base: AudioStreamPlayer
var _chase: AudioStreamPlayer
var _speech: AudioStreamPlayer
var _gates: Array[AudioStreamPlayer3D] = []
var _falls: Array[AudioStreamPlayer3D] = []
var _ambience_db := 0.0
var _music_db := 0.0
var _effects_db := 0.0
var _energy := 0.0
var _duck := 0.0
var _intensity := 0.0
var _live := false


func setup(bout: CombatMatch, master_db: float, mix: Dictionary) -> void:
	_ambience_db = SoundBank.gain(master_db, mix.get("ambience", 100))
	_music_db = SoundBank.gain(master_db, mix.get("music", 100))
	_effects_db = SoundBank.gain(master_db, mix.get("effects", 100))
	var speech_db := SoundBank.gain(master_db, mix.get("speech", 100))
	if is_finite(_effects_db):
		_listener = AudioListener3D.new()
		add_child(_listener)
		_listener.make_current()
		for gate in bout.arena.sliders:
			var voice := SoundBank.spatial(self)
			voice.stream = CombatFoley.clip(&"gate")
			_gates.append(voice)
		if bout.pits:
			for slot in 2:
				var fall := SoundBank.spatial(self)
				fall.stream = CombatFoley.clip(&"slam")
				fall.volume_db = _effects_db - 6.0
				fall.pitch_scale = 0.53
				_falls.append(fall)
	if is_finite(_ambience_db):
		_crowd = SoundBank.player(self, ArenaTracks.clip(&"crowd"), _ambience_db - 31.0)
		_crowd.pitch_scale = [1.0, 0.89, 1.12][bout.venue]
		_cheer = SoundBank.player(self, ArenaTracks.clip(&"cheer"), _ambience_db - 21.0)
	if is_finite(_music_db):
		_base = SoundBank.player(self, ArenaTracks.clip(&"pulse"), _music_db - 24.0)
		_chase = SoundBank.player(self, ArenaTracks.clip(&"chase"), _music_db - 48.0)
	if is_finite(speech_db):
		for cue in RingVoice.SCORES:
			RingVoice.clip(cue)
		_speech = SoundBank.player(self, null, speech_db - 10.0)
	bout.impact.connect(_contact)
	bout.hazard_hit.connect(_contact)
	bout.pit_fall.connect(_fall)
	bout.machinery.accent.connect(_accent)
	bout.finished.connect(_result)
	bout.replay_changed.connect(_replay)


func begin() -> void:
	stop()
	_live = true
	_energy = 0.0
	_duck = 0.0
	_intensity = 0.0
	_announce(&"fight")
	if _crowd:
		_crowd.volume_db = _ambience_db - 31.0
		_crowd.play()
	if _base:
		_base.volume_db = _music_db - 24.0
		_chase.volume_db = _music_db - 48.0
		_base.play()
		_chase.play()


func stop() -> void:
	_live = false
	for player in get_children(true):
		if player is AudioStreamPlayer or player is AudioStreamPlayer3D:
			player.stop()


func tick(bout: CombatMatch, delta: float) -> void:
	if not _live:
		return
	if _listener:
		var camera := bout.camera.global_transform
		var height := camera.origin.y - 0.2
		camera.origin -= camera.basis.z * (height * 0.5 / camera.basis.z.y)
		_listener.global_transform = camera
	_energy = move_toward(_energy, 0.0, delta * 0.45)
	_duck = move_toward(_duck, 0.0, delta * 1.65)
	var duck_db := maxf(_duck * 11.0, 6.0 if _speech and _speech.playing else 0.0)
	if _crowd:
		_crowd.volume_db = _ambience_db - 31.0 + _energy * 9.0 - duck_db
	if _base:
		var gap := bout.fighters[0].position.distance_to(bout.fighters[1].position)
		var near := 1.0 - smoothstep(2.0, 6.0, gap)
		var closing := 1.0 - smoothstep(5.0, 20.0, bout.time_left)
		var pressure := clampf(near * 0.62 + _energy + closing, 0.0, 1.0)
		_intensity = move_toward(_intensity, pressure, delta * 1.6)
		_base.volume_db = _music_db - 24.0 + _intensity * 4.0 - duck_db
		_chase.volume_db = _music_db - 48.0 + _intensity * 28.0 - duck_db
	for index in _gates.size():
		var gate := bout.arena.sliders[index]
		var voice := _gates[index]
		var speed := absf(voice.global_position.z - gate.global_position.z) / delta if voice.playing else 0.0
		voice.global_position = gate.global_position
		voice.pitch_scale = 0.63 + minf(speed, 2.0) * 0.22
		voice.volume_db = _effects_db - 36.0 + minf(speed, 2.0) * 5.0
		if not voice.playing:
			voice.play()


func _announce(cue: StringName) -> void:
	if _speech:
		_speech.stream = RingVoice.clip(cue)
		_speech.play()


func _accent(weight: float) -> void:
	_energy = maxf(_energy, weight)
	_duck = maxf(_duck, weight)


func _contact(_slot: int, hit: CombatImpact, result: Dictionary) -> void:
	if not _live:
		return
	var weight := clampf(result.damage / 36.0 + hit.impulse.length() / 220.0, 0.12, 1.0)
	if not result.broken.is_empty():
		weight = 1.0
	_accent(weight)
	if weight > 0.55 and _cheer and not _cheer.playing:
		_cheer.volume_db = _ambience_db - 22.0
		_cheer.play()


func _fall(slot: int, point: Vector3) -> void:
	if _live and not _falls.is_empty():
		_falls[slot].global_position = point
		_falls[slot].play()


func _result(report: Dictionary) -> void:
	if not _live:
		return
	_live = false
	for voice in _gates:
		voice.stop()
	if _base:
		_base.stop()
		_chase.stop()
	if _crowd:
		_crowd.stop()
		_cheer.volume_db = _ambience_db - 17.0
		_cheer.play()
	var cue := &"win"
	if report.winner == -1:
		cue = &"draw"
	elif report.method in ["ko", "pit_ko"]:
		cue = &"ko"
	elif report.method == "decision":
		cue = &"time"
	_announce(cue)


func _replay(active: bool) -> void:
	if active:
		stop()
