class_name FightCamera
extends Camera3D
## Fixed orientation keeps steering predictable. Fit a padded sphere around
## each fighter inside the HUD safe region, including during launches.

var _distance := 0.0
var _center := Vector3.ZERO
var reduced_motion := false
var _recoil := 0.0
var _lockout := 0.0


func impact(strength: float) -> void:
	# One shallow pull-back, never a shake or a zoom into the HUD margin.
	if not reduced_motion and _lockout <= 0.0 and strength >= 0.55:
		_recoil = strength * 0.32
		_lockout = 0.65


func _ready() -> void:
	fov = 49
	rotation_degrees.x = -53.0
	current = true


func frame(fighters: Array[Fighter], delta: float, snap := false) -> void:
	var midpoint := (fighters[0].global_position + fighters[1].global_position) * 0.5
	# Follow the deck, not brief airborne motion.
	midpoint.y = 0.2
	if reduced_motion:
		midpoint = Vector3.ZERO
	var follow := 1.0 if snap else 1.0 - exp(-delta * 6.0)
	_center = _center.lerp(midpoint, follow)
	var viewport := get_viewport().get_visible_rect().size
	var vertical := tan(deg_to_rad(fov) * 0.5)
	var safe := Vector2(vertical * viewport.aspect() * 0.93, vertical * 0.68)
	var separation := fighters[0].global_position.distance_to(fighters[1].global_position)
	var fit := 9.0 + minf(separation * 0.52, 5.0)
	if reduced_motion:
		fit = 21.5
	for body in fighters:
		var pos := global_basis.inverse() * (body.global_position - _center)
		var radius := maxf(body.nose_length, body.spec.hull_size.x * 0.5) + 0.3
		var depth := maxf((absf(pos.x) + radius) / safe.x, (absf(pos.y) + radius) / safe.y)
		fit = maxf(fit, pos.z + depth + 0.65)
	# Zoom out immediately for safety, ease back in after separation.
	_distance = fit if snap else maxf(fit, lerpf(_distance, fit, follow * 0.55))
	if snap or reduced_motion:
		_recoil = 0.0
		_lockout = 0.0
	global_position = _center + global_basis.z * (_distance + _recoil)
	_recoil *= exp(-delta * 12.0)
	_lockout -= delta
