class_name ModuleEffects
extends Node3D
## One bounded, world-space pool per skin. Only the static damage belongs
## to the part subtree: detached copies cannot inherit live emitters.
const LOW_CAP := 8
const HIGH_CAP := 18
static var _cloud: ImageTexture
static var _flame: ImageTexture

class Trace:
	var id: String
	var mesh: Node3D
	var anchor: Node3D
	var drift := Vector3.ZERO
	var duration: float
	var age := 0.0
	var opacity := 1.0

var high_quality := false
var traces: Array[Trace] = []
var _hot: Dictionary[String, float] = {}
var _timer := 0.0
var _step := 0


func _ready() -> void:
	top_level = true
	# Changing to top-level preserves the spawn pose. The emitter receives
	# world-space contacts, so its basis and origin must both be reset.
	global_transform = Transform3D.IDENTITY
	if not _cloud:
		_cloud = _texture(false)
		_flame = _texture(true)


# A fresh hit restarts a short vent. Garage wear alone never starts a fire.
func vent(id: String) -> void:
	_hot[id] = 2.3


func stop(id: String) -> void:
	_hot.erase(id)
	for trace in traces.duplicate():
		if trace.id == id:
			trace.mesh.free()
			traces.erase(trace)


func update(body: Fighter, tears: Dictionary[String, ModuleScars], delta: float, steady: bool) -> void:
	if steady or body.freeze:
		for trace in traces:
			trace.mesh.free()
		traces.clear()
		_hot.clear()
		return
	_advance(delta)
	_timer -= delta
	if _timer > 0:
		return
	var interval := 0.10 if high_quality else 0.18
	_timer += interval
	_step += 1
	for id in _hot.keys():
		_hot[id] -= interval
		if _hot[id] <= 0:
			_hot.erase(id)
			continue
		var item := body.condition.modules[id]
		var source := tears[id]
		var live: bool = body.condition.power > 0 and (item.data.function == "power" or item.data.power_w > 0)
		var burning: bool = item.damage_source == "flame" or (item.data.function == "power" and item.integrity() < 0.35)
		if live and source.exposed and _step % (6 if high_quality else 4) == 1:
			_arc(id, source)
		var origin := source.global_position
		if burning and _hot[id] > 0.9:
			_puff(id, origin + Vector3.UP * 0.09, "Fire", Vector3.UP * 0.83, 0.27, 0.36, Color.WHITE)
		if _step % 2 == 0 and (live or burning or source.exposed):
			var drift := Vector3(0.19 * sin(_step), 1.04, 0.11)
			_puff(id, origin + Vector3.UP * 0.16, "Smoke", drift, 0.69, 0.48, Color("333747c9"))
	if body.linear_velocity.length_squared() < 1.0:
		return
	for wheel in body.running_gear.wheels:
		if wheel.intact() and wheel.grounded and wheel.force_n.length_squared() > 6400.0:
			var drift := Vector3.UP * 0.53 - wheel.force_n.normalized() * 0.32
			_puff(wheel.data.id, wheel.contact + Vector3.UP * 0.06, "Dust", drift, 0.38, 0.45, Color("e1c3979c"))


func _advance(delta: float) -> void:
	for i in range(traces.size() - 1, -1, -1):
		var trace := traces[i]
		trace.age += delta
		var t := trace.age / trace.duration
		if t >= 1.0:
			trace.mesh.free()
			traces.remove_at(i)
		elif trace.anchor:
			trace.mesh.global_transform = trace.anchor.global_transform
			trace.mesh.scale *= 1.0 - 0.48 * t
		else:
			var puff := trace.mesh as Sprite3D
			puff.position += trace.drift * delta
			puff.scale = Vector3.ONE * (0.72 + t)
			puff.modulate.a = trace.opacity * (1.0 - t)


func _puff(id: String, at: Vector3, kind: String, drift: Vector3, life: float, width: float, tint: Color) -> void:
	if traces.size() >= (HIGH_CAP if high_quality else LOW_CAP):
		return
	var puff := Sprite3D.new()
	puff.name = kind
	puff.texture = _flame if kind == "Fire" else _cloud
	puff.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	puff.pixel_size = width / puff.texture.get_width()
	puff.modulate = tint
	puff.position = at
	add_child(puff)
	var trace := Trace.new()
	trace.id = id
	trace.mesh = puff
	trace.drift = drift
	trace.duration = life
	trace.opacity = tint.a
	traces.append(trace)


func _arc(id: String, source: Node3D) -> void:
	if traces.size() >= (HIGH_CAP if high_quality else LOW_CAP):
		return
	var arc := Node3D.new()
	arc.name = "Arc"
	add_child(arc)
	arc.global_transform = source.global_transform
	var current := ArenaMetal.paint(Color("9aeaff"), 0, 1.1)
	current.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var point := Vector3(-0.055, 0.12, -0.025)
	for end: Vector3 in [Vector3(-0.11, 0.24, 0), Vector3(0.024, 0.19, 0.03),
			Vector3(0.14, 0.27, 0.07), Vector3(0.04, 0.1, 0.13)]:
		var link := ArenaMetal.box(arc, Vector3(0.026, 0.026, point.distance_to(end) + 0.012),
			(point + end) * 0.5, current)
		link.quaternion = Quaternion(Vector3.BACK, point.direction_to(end))
		link.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		point = end
	var trace := Trace.new()
	trace.id = id
	trace.mesh = arc
	trace.duration = 0.13
	trace.anchor = source
	traces.append(trace)


static func _texture(fire: bool) -> ImageTexture:
	var image := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var uv := Vector2(x - 32, y - 32) / 32.0
			var noise := 0.054 * sin(uv.x * 14 + uv.y * 11) + 0.043 * sin(uv.y * 18)
			var color := Color.WHITE
			if fire:
				uv.x = (uv.x + 0.13 * sin(uv.y * 6)) * (2.7 - uv.y * 1.7)
				color = Color("ff4912").lerp(Color("fff8a4"), smoothstep(0.95, 0.10, uv.length()))
			color.a = smoothstep(0.98, 0.35 if fire else 0.0, uv.length() + noise)
			image.set_pixel(x, y, color)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)
