class_name BlueprintValidator
extends RefCounted
## One inspection pass serves editor previews, the library and match assembly.
## fit_errors block placements; an incomplete deck can still be edited.

var _outline := "open"
var _motors := {}
var _entries := {}
var _cells := {}
var _sockets := {}
var _resolved := {}
var _fit_errors := PackedStringArray()
var _stroke_errors := PackedStringArray()
var _required := PackedStringArray()
var _weight := 0
var _draw := 0
var _supply := 0
var _wh := 0
var _cost := 0
var _cap := 0.0
var _arena_kg := 25.0


static func check(draft: RobotBlueprint, enforce_cap: bool = true) -> Dictionary:
	return BlueprintValidator.new()._inspect(draft, enforce_cap)


func _inspect(draft: RobotBlueprint, enforce_cap: bool) -> Dictionary:
	_cap = PartCatalog.CAPS_KG.get(draft.division, 0.0)
	_arena_kg = PartCatalog.ARENA_KG.get(draft.division, 25.0)
	if _cap == 0:
		_fit_errors.append(L10n.t("Choose a recognized division."))
	var configured := draft.valid_options()
	if configured:
		_outline = draft.outline
	else:
		_fit_errors.append(L10n.t("Check chassis, gearing, tyres and paint."))
	for entry in draft.parts:
		if entry.id == "" or _entries.has(entry.id):
			_fit_errors.append(L10n.t("Duplicate or empty part ID: %s.") % entry.id)
			continue
		if not PartCatalog.PARTS.has(entry.definition):
			_fit_errors.append(L10n.t("Unknown part: %s.") % entry.definition)
			continue
		_entries[entry.id] = entry
		var def: Dictionary = PartCatalog.PARTS[entry.definition]
		_weight += def.weight
		if def.function == "drive":
			var motor := PartCatalog.motor(def, draft.tuning.get(entry.id, {}) if configured else {})
			_motors[entry.id] = motor
			_draw += motor.watts
		else:
			_draw += def.get("watts", 0)
		_supply += def.get("supply", 0)
		_wh += def.get("wh", 0)
		_cost += def.cost
		if entry.group not in [1, 2] or entry.turns not in [0, 1, 2, 3]:
			_fit_errors.append(L10n.t("%s: invalid trigger or rotation.") % L10n.t(def.label))
	for entry in _entries.values():
		var def: Dictionary = PartCatalog.PARTS[entry.definition]
		if entry.parent == "":
			_check_root(entry, def)
		else:
			_check_socket(entry, def)
	for id in _entries:
		_resolve(id, [])
	if _fit_errors.is_empty():
		_check_clearance()
	var graph_ok := _fit_errors.is_empty()
	_check_connected()
	_check_systems()
	if enforce_cap and _weight > 1000:
		_fit_errors.append(L10n.t("Overweight by %s. Remove mass or use lighter parts.") % PartCatalog.weight_text((_weight - 1000) * _cap / 1000.0))
	if _supply == 0:
		_required.append(L10n.t("Fit a power pack."))
	elif _draw > _supply:
		_fit_errors.append(L10n.t("Power shortfall: %d W. Fit another pack.") % (_draw - _supply))
	# A v1/v2 layout can have a safe attachment graph yet fail the newer
	# relative travel test. Only that specific difference permits recovery.
	var repairable := not _stroke_errors.is_empty() and _fit_errors.is_empty() and _required.is_empty()
	_fit_errors.append_array(_stroke_errors)
	var errors := _fit_errors.duplicate()
	errors.append_array(_required)
	return {"graph_ok": graph_ok, "repairable": repairable, "errors": errors,
		"fit_errors": _fit_errors, "records": _resolved.values(),
		"cap_kg": _cap, "mass_kg": _cap * _weight / 1000.0, "cost": _cost,
		"draw_w": _draw, "supply_w": _supply, "capacity_wh": _wh,
		"endurance_s": 3600.0 * _wh / _draw if _draw > 0 else 0.0}


func _check_root(entry: Dictionary, def: Dictionary) -> void:
	if def.has("plug") or entry.socket != "":
		_fit_errors.append(L10n.t("%s needs a compatible socket, not a grid cell.") % L10n.t(def.label))
		return
	var size := PartCatalog.footprint(entry.definition, entry.turns)
	var end := Vector2i(entry.x, entry.y) + size
	if entry.x < 0 or entry.y < 0 or end.x > PartCatalog.GRID.x or end.y > PartCatalog.GRID.y:
		_fit_errors.append(L10n.t("%s extends beyond the deck.") % L10n.t(def.label))
		return
	for x in range(entry.x, end.x):
		for y in range(entry.y, end.y):
			var cell := Vector2i(x, y)
			if not PartCatalog.allowed(_outline, cell):
				_fit_errors.append(L10n.t("%s extends outside the %s outline.") % [L10n.t(def.label), L10n.t(_outline)])
				return
			if _cells.has(cell):
				var address := "%s%d" % [String.chr(65 + x), y + 1]
				_fit_errors.append(L10n.t("%s overlaps %s at %s.") % [L10n.t(def.label), _label(_cells[cell]), address])
				return
			_cells[cell] = entry.id
	if def.get("front", false) and (entry.turns != 0 or entry.y != 0):
		_fit_errors.append(L10n.t("%s needs front clearance. Face forward on row 1.") % L10n.t(def.label))
	if def.function == "drive" and (entry.turns % 2 != 0 or (entry.x != 0 and end.x != PartCatalog.GRID.x)):
		_fit_errors.append(L10n.t("%s must run along the left or right edge.") % L10n.t(def.label))


func _check_socket(entry: Dictionary, def: Dictionary) -> void:
	if not _entries.has(entry.parent):
		_fit_errors.append(L10n.t("%s is disconnected: missing parent.") % L10n.t(def.label))
		return
	if entry.turns != 0 or entry.x != 0 or entry.y != 0:
		_fit_errors.append(L10n.t("%s must follow its socket. Rotate the base instead.") % L10n.t(def.label))
	var socket := _socket(entry)
	if socket.is_empty() or def.get("plug", "") not in socket.accepts:
		_fit_errors.append(L10n.t("%s is incompatible with %s / %s.") % [L10n.t(def.label), _label(entry.parent), L10n.t(entry.socket)])
	var key := [entry.parent, entry.socket]
	if _sockets.has(key):
		_fit_errors.append(L10n.t("%s / %s is occupied.") % [_label(entry.parent), L10n.t(entry.socket)])
	_sockets[key] = entry.id


func _socket(entry: Dictionary) -> Dictionary:
	var parent: Dictionary = PartCatalog.PARTS[_entries[entry.parent].definition]
	return parent.get("sockets", {}).get(entry.socket, {})


func _label(id: String) -> String:
	return L10n.t(PartCatalog.PARTS[_entries[id].definition].label)


# Resolve parents first, irrespective of file order. Every result is hull-local.
func _resolve(id: String, path: Array) -> Dictionary:
	if _resolved.has(id):
		return _resolved[id]
	if id in path:
		_fit_errors.append(L10n.t("Attachment cycle at %s.") % _label(id))
		return {}
	var entry: Dictionary = _entries[id]
	var def: Dictionary = PartCatalog.PARTS[entry.definition]
	var pose := Transform3D.IDENTITY
	var size := Vector3.ZERO
	if entry.parent == "":
		if not def.has("cells"):
			return {}
		pose.basis = Basis(Vector3.UP, -entry.turns * PI / 2.0)
		pose.origin = PartCatalog.center(Vector2i(entry.x, entry.y), PartCatalog.footprint(entry.definition, entry.turns))
		size = Vector3(def.cells.x * PartCatalog.CELL, def.height, def.cells.y * PartCatalog.CELL)
		pose.origin.y = 0.0 if def.function == "drive" else PartCatalog.DECK_Y + size.y / 2.0
		if entry.definition in ["flipper", "wedge", "lifter"]:
			# Leave a low lip beyond the deck to get underneath the opponent.
			var lip := 0.90 if entry.definition == "lifter" else 0.50
			size.z += lip
			pose.origin += pose.basis * Vector3(0.0, -0.105, -lip * 0.5)
	else:
		if not _entries.has(entry.parent):
			return {}
		path.append(id)
		var parent := _resolve(entry.parent, path)
		var socket := _socket(entry)
		if parent.is_empty() or socket.is_empty() or not def.has("size"):
			return {}
		pose = parent.transform.translated_local(socket.offset)
		size = def.size
	var record := {"id": id, "definition": entry.definition, "transform": pose, "size": size,
		"function": def.function, "armor": float(def.armor), "weapon": def.get("weapon", ""),
		"parent": entry.parent, "socket": entry.socket, "group": entry.group,
		"mass": def.weight * (_arena_kg / 1000.0), "mass_kg": def.weight * _cap / 1000.0,
		"power_w": def.get("watts", 0), "cost": def.cost}
	if _motors.has(id):
		record.motor = _motors[id]
		record.power_w = record.motor.watts
	if def.has("link"):
		record.link = def.link.duplicate()
		record.pivot = pose
		record.transform = JawMotion.center(record, JawMotion.poses(record, 0.0))
	elif record.weapon == "hammer":
		record.pivot = pose
		record.transform = ToolMotion.hammer_pose(pose, 0.0)
	_resolved[id] = record
	return record


func _check_connected() -> void:
	if _cells.is_empty():
		return
	var pending := [_cells.keys().front()]
	var reached := {}
	while not pending.is_empty():
		var cell: Vector2i = pending.pop_back()
		if reached.has(cell):
			continue
		reached[cell] = true
		for step in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			if _cells.has(cell + step):
				pending.append(cell + step)
	for cell in _cells:
		if not reached.has(cell):
			_fit_errors.append(L10n.t("%s is disconnected. Join parts edge to edge.") % _label(_cells[cell]))
			return


func _check_systems() -> void:
	var cores := 0
	var left := false
	var right := false
	var armed := false
	for record in _resolved.values():
		match record.function:
			"control": cores += 1
			"drive":
				if record.transform.origin.x < 0:
					left = true
				else:
					right = true
			"weapon": armed = true
	if cores == 0:
		_required.append(L10n.t("Fit a control core."))
	elif cores > 1:
		_fit_errors.append(L10n.t("Only one control core is allowed."))
	if not left or not right:
		_required.append(L10n.t("Fit drive on both outer edges."))
	if not armed:
		_required.append(L10n.t("Fit a weapon or wedge."))


func _bounds(record: Dictionary) -> AABB:
	return record.transform * AABB(-record.size / 2.0, record.size)


func _check_clearance() -> void:
	var travel := {}
	for record in _resolved.values():
		if record.has("link"):
			var axis: Vector3 = -record.pivot.basis.z
			if axis.dot(record.pivot.origin) < absf(axis.dot(PartCatalog.HULL)) * 0.5:
				_fit_errors.append(L10n.t("%s needs an outward-facing arm base on an edge.") % _label(record.id))
			travel[record.id] = JawMotion.sweep(record)
			continue
		if record.parent == "":
			continue
		var sweep := _bounds(record)
		if record.weapon == "hammer":
			# The entire shaft swings outside the deck. The pivot has to be on
			# the outer row, including for side and rear-facing installations.
			var axis: Vector3 = -record.pivot.basis.z
			if axis.dot(record.pivot.origin) < absf(axis.dot(PartCatalog.HULL)) * 0.5:
				_fit_errors.append(L10n.t("Hammer needs an outward-facing arm base on an edge."))
			var head := AABB(-record.size * 0.5, record.size)
			sweep = sweep.expand(record.pivot.origin)
			for step in range(1, 9):
				sweep = sweep.merge(ToolMotion.hammer_pose(record.pivot, step / 8.0) * head)
		elif record.function == "weapon":
			var direction: Vector3 = -record.transform.basis.z
			var edge := absf(direction.dot(PartCatalog.HULL)) / 2.0
			if direction.dot(record.transform.origin) + record.size.z / 2.0 < edge - 0.001:
				_fit_errors.append(L10n.t("%s cannot reach past the deck. Move the base toward an edge.") % _label(record.id))
		# A fork moves every payload, including a nozzle. Check each payload
		# in the arm's frame, not against a fixed vertical allowance.
		var parent: Dictionary = _resolved[record.parent]
		var arm: Dictionary = record if record.function == "arm" else parent
		if arm.function == "arm":
			var relative: Transform3D = arm.transform.affine_inverse() * record.transform
			var bounds := AABB(-record.size * 0.5, record.size)
			for stroke in [0.25, 0.5, 0.75, 1.0]:
				sweep = sweep.merge(ToolMotion.arm_pose(arm, stroke) * relative * bounds)
		elif record.weapon == "saw":
			sweep.position.y -= ToolMotion.SAW_DROP
			sweep.size.y += ToolMotion.SAW_DROP
		# The link check needs the moving obstacle's full extent, including
		# the hammer shaft at its pivot and curvature between samples.
		var obstacle := sweep
		if record.weapon == "hammer":
			obstacle = sweep.merge(AABB(record.pivot.origin - Vector3.ONE * 0.05, Vector3.ONE * 0.10)).grow(0.005)
		elif arm.function == "arm":
			obstacle = sweep.grow(0.002)
		travel[record.id] = [obstacle]
		sweep = sweep.grow(-0.001)
		for other in _resolved.values():
			if other.has("link") or other.id in [record.id, record.parent] or other.parent == record.id:
				continue
			var occupied := _bounds(other)
			if other.weapon == "lifter":
				for stroke in [0.25, 0.5, 0.75, 1.0]:
					occupied = occupied.merge(ToolMotion.lift_pose(other, stroke) * AABB(-other.size * 0.5, other.size))
			if other.weapon in ["flipper", "lifter"] and (record.weapon in ["saw", "flame"] or record.function == "arm"):
				if not _crosses_blade(other, record, arm, sweep):
					continue
				# The old test used the parked flipper and a coarse lift box.
				# Preserve its rejection of malformed files when loading drafts.
				if not sweep.intersects(occupied):
					_stroke_errors.append(L10n.t("No clearance: %s would strike %s.") % [_label(record.id), _label(other.id)])
					continue
			if sweep.intersects(occupied):
				_fit_errors.append(L10n.t("No clearance: %s would strike %s.") % [_label(record.id), _label(other.id)])
				break

	# Compare arbitrary simultaneous phases, including the beams between
	# a tip and its pivot. No empty space between clamp jaws is material.
	for record in _resolved.values():
		if not record.has("link"):
			continue
		for other in _resolved.values():
			if other.id in [record.id, record.parent]:
				continue
			var occupied: Array = travel.get(other.id, [_root_travel(other)])
			if _intersects(travel[record.id], occupied):
				_fit_errors.append(L10n.t("No clearance: %s would strike %s.") % [_label(record.id), _label(other.id)])
				break


# Travel is independent of trigger grouping. A post saw moves straight
# down, so its vertical extrusion covers every relative phase. On a fork
# keep short sections of the arc separate, just as for the jaw links.
func _crosses_blade(blade: Dictionary, tool: Dictionary, arm: Dictionary, sweep: AABB) -> bool:
	if not ToolMotion.blade_crosses(blade, sweep):
		return false
	if arm.function != "arm":
		if tool.weapon != "saw":
			return true
		# Clip a round disc to the width of the blade before testing its
		# depth. The corners of the disc's enclosing square are empty.
		var center := sweep.get_center()
		var dx := maxf(0, absf(center.x - blade.transform.origin.x) - blade.size.x * 0.5)
		var radius := sweep.size.x * 0.5
		var depth := sqrt(maxf(0.0, radius * radius - dx * dx))
		sweep.position.z = center.z - depth
		sweep.size.z = depth * 2.0
		return ToolMotion.blade_crosses(blade, sweep)
	var relative: Transform3D = arm.transform.affine_inverse() * tool.transform
	var box := AABB(-tool.size * 0.5, tool.size)
	var previous: AABB = tool.transform * box
	for step in range(1, 25):
		var current := ToolMotion.arm_pose(arm, step / 24.0) * relative * box
		if ToolMotion.blade_crosses(blade, previous.merge(current).grow(0.0001)):
			return true
		previous = current
	return false


func _intersects(a: Array, b: Array) -> bool:
	for first: AABB in a:
		for second: AABB in b:
			if first.intersects(second):
				return true
	return false


func _root_travel(part: Dictionary) -> AABB:
	var bounds := _bounds(part)
	if part.weapon in ["flipper", "lifter"]:
		var angle := Fighter.FLIP_ANGLE if part.weapon == "flipper" else ToolMotion.LIFT_ANGLE
		for step in range(1, 25):
			var pose := ToolMotion.lift_pose(part, step / 24.0, angle)
			bounds = bounds.merge(pose * AABB(-part.size * 0.5, part.size))
		return bounds.grow(0.001)
	if part.weapon in ["horizontal", "vertical"]:
		var hub: Vector3 = part.transform * (Vector3.BACK * float(PartCatalog.PARTS[part.definition].rotor_z))
		var radius: float = 0.5 * (part.size.x if part.weapon == "horizontal" else part.size.y)
		var half := Vector3(radius, 0.06, radius) if part.weapon == "horizontal" else Vector3(part.size.x * 0.5, radius, radius)
		bounds = bounds.merge(AABB(hub - half, 2.0 * half))
	return bounds
