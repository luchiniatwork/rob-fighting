class_name ImpactEffects
extends Node3D
## Short-lived, cosmetic fragments only. Never generate physics contacts.
const CAP := 72
const VOICE_LIMIT := 8
var reduced_motion := false
var sound_enabled := true
var gain_db := 0.0
var _panels := [ArenaMetal.paint(FighterSkin.COLORS[0]), ArenaMetal.paint(FighterSkin.COLORS[1])]
var _sparks := ArenaMetal.paint(Color("ff6e11"))
var _hot := ArenaMetal.paint(Color("ffe075"))
var _scrap := ArenaMetal.paint(Color("9a704f"), 0.44)
var _sound := AudioStreamPlayer.new()
var venue := FoundryArena.Venue.FOUNDRY
var _direct: Array[AudioStreamPlayer3D] = []
var _returns: Array[int] = []
var _next := 0
var _rng := RandomNumberGenerator.new()
var _pieces: Array[Fragment] = []

class Fragment:
	var mesh: MeshInstance3D
	var velocity: Vector3
	var life: float
	var scrap: bool


func _ready() -> void:
	_sparks.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_hot.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var mix := AudioStreamPolyphonic.new()
	mix.polyphony = VOICE_LIMIT
	_sound.stream = mix
	_sound.bus = SoundBank.BUS
	if sound_enabled and DisplayServer.get_name() != "headless":
		for kind in CombatFoley.HITS:
			CombatFoley.reflection(kind, venue)
		for index in VOICE_LIMIT:
			_direct.append(SoundBank.spatial(self))
	add_child(_sound)


func clear() -> void:
	for piece in _pieces:
		piece.mesh.free()
	_pieces.clear()
	stop_audio()


func stop_audio() -> void:
	for voice in _direct:
		voice.stop()
	_sound.stop()
	_returns.clear()
	_next = 0


func burst(hit: CombatImpact, broken: bool, slot := 0) -> float:
	var force := clampf(hit.damage / 40.0 + hit.impulse.length() / 250.0, 0.06, 1.0)
	if hit.kind == "flipper":
		force = maxf(force, 0.60)
	if broken:
		force = maxf(0.72, force)
	if not _direct.is_empty() and (broken or hit.kind != "flame"):
		_play_hit(hit, broken, force)
	var count := 3 + roundi(19 * force)
	if reduced_motion:
		count = 3 if broken else 1
	for i in mini(count, CAP - _pieces.size()):
		var piece := Fragment.new()
		piece.scrap = broken and i % 4 == 0
		var direction := Vector3(_rng.randf_range(-1.2, 1.2), _rng.randf_range(0.35, 1.5),
			_rng.randf_range(-1.2, 1.2)) - hit.incoming * 0.75
		piece.velocity = direction * (2.1 + force * 2.8)
		piece.life = _rng.randf_range(0.16, 0.30) if not piece.scrap else 0.83
		if reduced_motion:
			piece.velocity *= 0.23
			piece.life = 0.14
		var size := Vector3(0.036, 0.036, 0.09 + force * 0.29)
		var paint := _scrap if piece.scrap else (_sparks if i % 2 else _hot)
		if piece.scrap:
			size = Vector3(0.26, 0.046, 0.18) * _rng.randf_range(0.52, 1.18)
			if i % 8 == 0:
				paint = _panels[slot]
			piece.velocity *= 0.63
		piece.mesh = ArenaMetal.box(self, size, to_local(hit.point) + Vector3.UP * 0.16, paint)
		piece.mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		piece.mesh.look_at(piece.mesh.global_position + direction)
		_pieces.append(piece)
	return force


func _process(delta: float) -> void:
	if _sound.playing:
		var playback := _sound.get_stream_playback() as AudioStreamPlaybackPolyphonic
		for i in range(_returns.size() - 1, -1, -1):
			if not playback.is_stream_playing(_returns[i]):
				_returns.remove_at(i)
		if _returns.is_empty():
			_sound.stop()
	for index in range(_pieces.size() - 1, -1, -1):
		var piece := _pieces[index]
		piece.life -= delta
		if piece.life <= 0.0:
			piece.mesh.queue_free()
			_pieces.remove_at(index)
			continue
		piece.velocity.y -= 15.0 * delta
		piece.mesh.position += piece.velocity * delta
		if piece.mesh.position.y < 0.035:
			piece.mesh.position.y = 0.035
			piece.velocity.y = absf(piece.velocity.y) * 0.32
		if piece.scrap and not reduced_motion:
			piece.mesh.rotate_x(delta * 12.0)
			piece.mesh.rotate_z(delta * 7.0)
		elif not reduced_motion and piece.velocity.slide(Vector3.UP).length_squared() > 0.001:
			piece.mesh.look_at(piece.mesh.global_position + piece.velocity, Vector3.UP, false)
		piece.mesh.scale = Vector3.ONE * minf(1.0, 12.0 * piece.life)


# Give every contact its own volume and pitch. A second hit must not retune
# the ringing tail of the previous hit.
func _play_hit(hit: CombatImpact, broken: bool, force: float) -> void:
	var kind := &"slam"
	if broken:
		kind = &"break"
	elif hit.glancing or hit.kind == "saw":
		kind = &"scrape"
	if not _sound.playing:
		_sound.play()
	var voices := _sound.get_stream_playback() as AudioStreamPlaybackPolyphonic
	var level := gain_db + lerpf(-17.0, -6.0, force)
	var pitch := _rng.randf_range(0.92, 1.08) * lerpf(1.10, 0.84, force)
	# Reserve one direct slot for breakage even under continuous twin saws.
	var direct := _direct.back() as AudioStreamPlayer3D if broken else _direct[_next]
	if not broken:
		_next = (_next + 1) % (VOICE_LIMIT - 1)
	direct.stream = CombatFoley.clip(kind)
	direct.global_position = hit.point
	direct.volume_db = level
	direct.pitch_scale = pitch
	direct.play()
	var id := voices.play_stream(CombatFoley.reflection(kind, venue), 0.0, level - 4.0, pitch)
	if id >= 0:
		_returns.append(id)
