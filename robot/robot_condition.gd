class_name RobotCondition
extends RefCounted
## One disposable set per fighter. Module.data is read-only assembly data;
## the pose, wear and actuator state here never go into the draft or spec.

signal geometry_changed
signal power_lost

class Module:
	var dented := false
	var bent := false
	var data: Dictionary
	var pose: Transform3D
	var previous_pose: Transform3D
	var volumes: Array[RobotVolume] = []
	var frames: Array[Transform3D] = []
	var gripping := false
	var rotation_step := 0.0
	var remaining: float
	var disabled_by := ""
	var damage_source := ""
	var struck_shape := 0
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
	var grounded := false
	var contact := Vector3.ZERO
	var compression_m := 0.0
	var force_n := Vector3.ZERO
	var load := 0.0
	var blocked := false
	var load_s := 0.0
	var stalled := false
	var resistance := 0.0
	var charge_wh := 0.0
	var capacity_wh := 0.0

	func _init(record: Dictionary) -> void:
		data = record
		pose = record.transform
		previous_pose = pose
		remaining = record.armor
		if record.has("link"):
			frames = JawMotion.poses(record, 0.0)
		if record.function == "power":
			capacity_wh = PartCatalog.PARTS[record.definition].wh
			charge_wh = capacity_wh

	func pack_health() -> float:
		# Career wear can reduce the starting armor of an installed pack.
		return clampf(remaining / PartCatalog.PARTS[data.definition].armor, 0.0, 1.0) if intact() else 0.0

	func intact() -> bool:
		return remaining > 0.0 and disabled_by.is_empty()

	func integrity() -> float:
		return remaining / data.armor if intact() else 0.0

	# Crushed armor hangs lower. A bent panel can foul the track;
	# impacts above its new top edge no longer see the old armor.
	func deform() -> bool:
		if data.function not in ["armor", "structure"] or not intact():
			return false
		var was_dented := dented
		var was_bent := bent
		dented = integrity() <= 0.75
		bent = integrity() <= 0.4
		if dented == was_dented and bent == was_bent:
			return false
		pose = data.transform
		pose.origin.y -= 0.095 if bent else 0.035
		if bent:
			pose = pose.rotated_local(Vector3.RIGHT, -0.18)
		return true

	func bounds() -> AABB:
		return pose * AABB(-data.size * 0.5, data.size)


var modules: Dictionary[String, Module] = {}
var tools: Array[Module] = []
var ramp: Module
var control := true
var power := 1.0
var drive := Vector2.ONE
var energy_wh := 0.0
var capacity_wh := 0.0
var draw_w := 0.0
var _supply_w := 0.0
var _packs: Array[Module] = []
var _rated := Vector2.ZERO


func _init(spec: RobotSpec) -> void:
	if not spec.has_layout():
		return
	for part in spec.parts:
		var item := Module.new(part)
		modules[part.id] = item
		if part.function == "power":
			_packs.append(item)
		if part.function == "drive":
			_rated[_side(part)] += part.motor.thrust
		if part.function in ["weapon", "arm"]:
			tools.append(item)
		if part.weapon in ["wedge", "flipper", "lifter"]:
			ramp = item
	_refresh()


func _side(part: Dictionary) -> int:
	return 0 if part.transform.origin.x < 0 else 1


func _refresh() -> void:
	var rated := 0.0
	_supply_w = 0.0
	capacity_wh = 0.0
	energy_wh = 0.0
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
			item.stalled = false
			item.grounded = false
			item.gripping = false
			item.force_n = Vector3.ZERO
			item.load = 0.0
		else:
			rated += part.power_w
		match part.function:
			"control": control = item.intact()
			"power":
				# A damaged cell loses a share of its *remaining* energy. Repeated
				# refreshes (other parts breaking) cannot drain it a second time.
				var pack: Dictionary = PartCatalog.PARTS[part.definition]
				var usable: float = pack.wh * item.pack_health()
				if usable < item.capacity_wh:
					item.charge_wh *= usable / item.capacity_wh
					item.capacity_wh = usable
				energy_wh += item.charge_wh
				capacity_wh += item.capacity_wh
				if item.charge_wh > 0.0:
					_supply_w += pack.supply * item.pack_health()
			"drive": thrust[_side(part)] += part.motor.thrust * item.integrity()
	# Keep enough current in reserve for all connected actuators. This
	# limits peak output, not the energy billed to an idle motor.
	var was_powered := power > 0.0
	power = minf(1.0, _supply_w / maxf(rated, 1.0)) if control else 0.0
	drive = thrust / _rated.max(Vector2.ONE) * power
	if power <= 0.0:
		for item in tools:
			item.stalled = false
			item.load = 0.0
			item.spin = 0.0
			item.rotation_step = 0.0
			item.firing = false
			# The load-bearing lifter bleeds down in advance(). Other
			# actuators spring home; never move already detached hardware.
			if item.intact() and item.data.weapon != "lifter":
				item.stroke = 0.0
				if item.data.has("link"):
					item.gripping = false
					item.frames = JawMotion.poses(item.data, 0.0)
				item.pose = item.data.transform
				item.previous_pose = item.pose
		if was_powered:
			power_lost.emit()


# Called once per live physics tick, not from the skin or HUD. Pack
# current is shared in proportion to each pack's surviving output rating.
func consume(delta: float) -> void:
	draw_w = 0.0
	if power <= 0.0 or delta <= 0.0 or _packs.is_empty():
		return
	var watts := 0.0
	for item: Module in modules.values():
		if item.intact():
			watts += item.data.power_w * (1.0 if item.data.function == "control" else item.load)
	var demand := minf(_supply_w, watts)
	var exhausted := false
	for item in _packs:
		if item.charge_wh <= 0.0:
			continue
		var share: float = PartCatalog.PARTS[item.data.definition].supply * item.pack_health() / _supply_w
		var used := minf(item.charge_wh, demand * share * delta / 3600.0)
		item.charge_wh -= used
		energy_wh -= used
		draw_w += used * 3600.0 / delta
		if item.charge_wh <= 0.0:
			exhausted = true
	if exhausted:
		_refresh()


func can_drive() -> bool:
	return drive.x + drive.y > 0.0


# Contact and incoming travel are hull-local. Clip the ray against placed
# volumes, not a nearest-centre sphere. Only residual energy can continue
# through a broken layer. Uncovered gaps really do expose internal modules.
func strike(point: Vector3, incoming: Vector3, amount: float, source: String) -> Dictionary:
	var result := {"damage": 0.0, "breaches": 0, "failures": 0, "broken": [], "parts": []}
	var changed := false
	var direction := incoming.normalized()
	var start := point - direction * (0.9 if source == "ram" else 0.12)
	var layers: Array[Dictionary] = []
	for item: Module in modules.values():
		if not item.intact():
			continue
		var depth := INF
		# Standalone condition benches have no chassis proxies.
		var volumes := item.volumes
		if volumes.is_empty() and item.data.has("link"):
			var sizes := JawMotion.sizes(item.data)
			volumes = []
			for i in sizes.size():
				var link := RobotVolume.new(sizes[i])
				link.place(item.frames[i])
				volumes.append(link)
		if volumes.is_empty():
			var volume := RobotVolume.new(item.data.size, item == ramp)
			volume.place(item.pose)
			volumes = [volume]
		var nearest := 0
		for i in volumes.size():
			var entry: Variant = volumes[i].cast(start, point + direction * 1.7)
			if entry != null and start.distance_squared_to(entry) < depth:
				depth = start.distance_squared_to(entry)
				nearest = i
		if depth < INF:
			layers.append({"item": item, "depth": depth, "shape": nearest})
	layers.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.depth < b.depth)
	for layer in layers:
		var item: Module = layer.item
		if not item.intact() or amount <= 0.0:
			continue
		var spent := minf(amount, item.remaining)
		item.remaining -= spent
		item.damage_source = source
		item.struck_shape = layer.shape
		if item.deform():
			changed = true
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
	if changed or not result.broken.is_empty():
		geometry_changed.emit()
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
			"hits": item.hits, "dented": item.dented, "bent": item.bent,
			"charge_wh": item.charge_wh, "stalled": item.stalled,
		}
	return parts
