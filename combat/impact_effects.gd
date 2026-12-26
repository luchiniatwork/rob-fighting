class_name ImpactEffects
extends Node3D
## Short-lived, cosmetic fragments only. Never generate physics contacts.
const CAP := 72
const RATE := 22050
var reduced_motion := false
var sound_enabled := true
var gain_db := 0.0
var _panels := [ArenaMetal.paint(FighterSkin.COLORS[0]), ArenaMetal.paint(FighterSkin.COLORS[1])]
var _sparks := ArenaMetal.paint(Color("ff6e11"))
var _hot := ArenaMetal.paint(Color("ffe075"))
var _scrap := ArenaMetal.paint(Color("9a704f"), 0.44)
var _sound := AudioStreamPlayer.new()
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
	_sound.stream = _clang()
	_sound.max_polyphony = 6
	add_child(_sound)


func clear() -> void:
	for piece in _pieces:
		piece.mesh.free()
	_pieces.clear()
	_sound.stop()


func burst(hit: CombatImpact, broken: bool, slot := 0) -> float:
	var force := clampf(hit.damage / 40.0 + hit.impulse.length() / 250.0, 0.06, 1.0)
	if hit.kind == "flipper":
		force = maxf(force, 0.60)
	if broken:
		force = maxf(0.72, force)
	_sound.volume_db = gain_db + lerpf(-24.0, -6.0, force)
	_sound.pitch_scale = _rng.randf_range(0.9, 1.12) * (1.55 - force * 0.72)
	# The headless display can run hundreds of rounds without pumping the
	# audio driver. Don't queue inaudible playbacks there.
	if (broken or hit.kind != "flame") and sound_enabled and DisplayServer.get_name() != "headless":
		_sound.play()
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


# A noisy transient, a low thud and two inharmonic ringing steel modes.
func _clang() -> AudioStreamWAV:
	var clip := AudioStreamWAV.new()
	clip.mix_rate = RATE
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	var pcm := PackedByteArray()
	pcm.resize(int(RATE * 0.29) * 2)
	for i in pcm.size() / 2:
		var t := float(i) / RATE
		var attack := _rng.randf_range(-0.50, 0.50) * exp(-t * 57.0)
		var body := 0.29 * sin(TAU * 119.0 * t) * exp(-t * 23.0)
		var ring := (sin(TAU * 978.0 * t) + sin(TAU * 2317.0 * t)) * 0.1 * exp(-t * 19.0)
		pcm.encode_s16(i * 2, roundi(32767.0 * (attack + body + ring)))
	clip.data = pcm
	return clip
