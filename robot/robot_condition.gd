class_name RobotCondition
extends RefCounted
## One disposable set per fighter. Module.data is read-only assembly data;
## the pose, wear and actuator state here never go into the draft or spec.

class Module:
	var data: Dictionary
	var pose: Transform3D
	var previous_pose: Transform3D
	var rotation_step := 0.0
	var remaining: float
	var disabled_by := ""
	var damage_source := ""
	var spin := 0.0
	var angle := 0.0
	var stroke := 0.0
	var cooldown := 0.0
	var fuel := 6.0
	var burst := 0.0
	var firing := false
	var exposure := 0.0
	var tick := 0.0
	var hits := 0

	func _init(record: Dictionary) -> void:
		data = record
		pose = record.transform
		previous_pose = pose
		remaining = record.armor

	func intact() -> bool:
		return remaining > 0.0 and disabled_by.is_empty()

	func integrity() -> float:
		return remaining / data.armor if intact() else 0.0

	func bounds() -> AABB:
		return pose * AABB(-data.size * 0.5, data.size)


var modules: Dictionary[String, Module] = {}
var tools: Array[Module] = []
var ramp: Module
var control := true
var power := 1.0
var drive := Vector2.ONE
var _draw := 0.0
var _rated := Vector2.ZERO


func _init(spec: RobotSpec) -> void:
	if not spec.has_layout():
		return
	for part in spec.parts:
		var item := Module.new(part)
		modules[part.id] = item
		_draw += part.power_w
		if part.function == "drive":
			_rated[_side(part)] += PartCatalog.PARTS[part.definition].thrust
		if part.function in ["weapon", "arm"]:
			tools.append(item)
		if part.weapon in ["wedge", "flipper", "lifter"]:
			ramp = item
	_refresh()


func _side(part: Dictionary) -> int:
	return 0 if part.transform.origin.x < 0 else 1


func _refresh() -> void:
	var supply := 0.0
	var thrust := Vector2.ZERO
	# Assembly records are topologically ordered. A detached subtree counts
	# as lost, but its unstruck children aren't scored as additional breaks.
	for item in modules.values():
		var part: Dictionary = item.data
		if part.parent != "" and not modules[part.parent].intact():
			item.disabled_by = part.parent
		if not item.intact():
			item.spin = 0.0
			item.firing = false
		match part.function:
			"control": control = item.intact()
			"power": supply += PartCatalog.PARTS[part.definition].supply * item.integrity()
			"drive": thrust[_side(part)] += PartCatalog.PARTS[part.definition].thrust * item.integrity()
	power = minf(1.0, supply / maxf(_draw, 1.0)) if control else 0.0
	drive = thrust / _rated.max(Vector2.ONE) * power
	if power <= 0.0:
		for item in tools:
			item.spin = 0.0
			item.firing = false


func can_drive() -> bool:
	return drive.x + drive.y > 0.0


# Contact and incoming travel are hull-local. Clip the ray against placed
# volumes, not a nearest-centre sphere. Only residual energy can continue
# through a broken layer. Uncovered gaps really do expose internal modules.
func strike(point: Vector3, incoming: Vector3, amount: float, source: String) -> Dictionary:
	var result := {"damage": 0.0, "breaches": 0, "failures": 0, "broken": [], "parts": []}
	var direction := incoming.normalized()
	var start := point - direction * (0.9 if source == "ram" else 0.12)
	var layers: Array[Dictionary] = []
	for item in modules.values():
		if not item.intact():
			continue
		var box: AABB = item.bounds().grow(0.045)
		var entry: Variant = box.intersects_segment(start, point + direction * 1.7)
		if entry != null:
			layers.append({"item": item, "depth": start.distance_squared_to(entry)})
	layers.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.depth < b.depth)
	for layer in layers:
		var item: Module = layer.item
		if not item.intact() or amount <= 0.0:
			continue
		var spent := minf(amount, item.remaining)
		item.remaining -= spent
		item.damage_source = source
		amount -= spent
		result.damage += spent
		result.parts.append(item.data.id)
		if item.remaining <= 0.0:
			result.broken.append(item.data.id)
			if item.data.function == "armor":
				result.breaches += 1
			elif item.data.function not in ["trim", "structure"]:
				result.failures += 1
			_refresh()
	if result.damage > 0.0:
		_refresh()
	return result


func snapshot() -> Dictionary:
	var parts := {}
	for item in modules.values():
		var part: Dictionary = item.data
		parts[part.id] = {
			"definition": part.definition, "function": part.function, "cost": part.cost,
			"armor": part.armor, "damage": part.armor - item.remaining,
			"failed": item.remaining <= 0.0, "lost": not item.intact(),
			"disabled_by": item.disabled_by, "last_hit": item.damage_source,
			"hits": item.hits,
		}
	return parts
