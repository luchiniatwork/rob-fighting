class_name RobotBlueprint
extends RefCounted
## A mutable draft, independent of inventory and match state. Roots use the
## top-left of their rotated footprint. Payloads inherit the parent orientation.

const VERSION := 1
const ID_LIMIT := 100000000
const PRESETS := {"flipper": "Kickstand", "wedge": "Slipstream", "saw": "Split Shift",
	"hammer": "Deadfall", "lifter": "Freight Jack"}
var display_name := "New build"
var division := "lightweight"
var parts: Array[Dictionary] = []
var _next_id := 1


static func starter(kind: String = "flipper", division_id: String = "lightweight") -> RobotBlueprint:
	if not PRESETS.has(kind) or not PartCatalog.CAPS_KG.has(division_id):
		return null
	var draft := RobotBlueprint.new()
	draft.display_name = PRESETS[kind]
	draft.division = division_id
	draft.place("core", Vector2i(2, 2))
	draft.place("pack", Vector2i(2, 5 if kind == "wedge" else 4))
	draft.place("rail", Vector2i(2, 1))
	if kind == "wedge":
		draft.place("rail", Vector2i(2, 4))
	for side in [0, 1]:
		draft.place("plate" if kind == "flipper" else "composite", Vector2i(1 + 3 * side, 2))
		draft.place("sprint" if kind == "wedge" else "drive", Vector2i(5 * side, 2))
	if kind == "hammer":
		draft.attach("hammer", draft.place("mount", Vector2i(2, 0)), "pivot")
	elif kind == "saw":
		var base := draft.place("mount", Vector2i(2, 0))
		var arm := draft.attach("fork", base, "pivot")
		draft.attach("saw", arm, "left")
		draft.attach("saw", arm, "right")
		draft.place("brace", Vector2i(1, 0))
		var post := draft.place("port", Vector2i(0, 0))
		draft.attach("flame", post, "tip", 2)
	else:
		draft.place(kind, Vector2i(1, 0))
	return draft


func place(definition: String, cell: Vector2i, turns: int = 0, group: int = 1) -> String:
	var number := _next_id
	if _next_id < ID_LIMIT:
		_next_id += 1
	else:
		# At the serialization limit, reuse a vacant number without
		# renumbering existing parts or invalidating socket references.
		number = 1
		while not part("p%d" % number).is_empty():
			number += 1
	var id := "p%d" % number
	parts.append({"id": id, "definition": definition, "x": cell.x, "y": cell.y,
		"turns": turns, "parent": "", "socket": "", "group": group})
	return id


func attach(definition: String, parent: String, socket: String, group: int = 1) -> String:
	var id := place(definition, Vector2i.ZERO, 0, group)
	parts.back().parent = parent
	parts.back().socket = socket
	return id


func part(id: String) -> Dictionary:
	for entry in parts:
		if entry.id == id:
			return entry
	return {}


func part_at(cell: Vector2i) -> Dictionary:
	for entry in parts:
		if entry.parent == "":
			var size := PartCatalog.footprint(entry.definition, entry.turns)
			if Rect2i(Vector2i(entry.x, entry.y), size).has_point(cell):
				return entry
	return {}


func occupant(parent: String, socket: String) -> Dictionary:
	for entry in parts:
		if entry.parent == parent and entry.socket == socket:
			return entry
	return {}


func remove(id: String) -> void:
	if id.is_empty():
		return
	var removed := [id]
	while not removed.is_empty():
		var target: String = removed.pop_back()
		for i in range(parts.size() - 1, -1, -1):
			if parts[i].id == target or parts[i].parent == target:
				if parts[i].id != target:
					removed.append(parts[i].id)
				parts.remove_at(i)


func copy() -> RobotBlueprint:
	var result := RobotBlueprint.new()
	result.display_name = display_name
	result.division = division
	result.parts = parts.duplicate(true)
	result._next_id = _next_id
	return result


func to_dict() -> Dictionary:
	return {"version": VERSION, "display_name": display_name, "division": division,
		"next_id": _next_id, "parts": parts.duplicate(true)}


# JSON numbers arrive as floats. Reject fractions, missing fields, unknown
# definitions, and runtime data instead of converting them into valid defaults.
static func from_dict(data: Variant) -> RobotBlueprint:
	if not data is Dictionary or not _integer(data.get("version"), VERSION, VERSION):
		return null
	if not data.get("display_name") is String or data.display_name.strip_edges().is_empty() \
			or data.display_name.length() > 28 or not data.get("division") is String \
			or not PartCatalog.CAPS_KG.has(data.division) or not data.get("parts") is Array \
			or data.parts.size() > 128 or not _integer(data.get("next_id"), 1, ID_LIMIT):
		return null
	var draft := RobotBlueprint.new()
	draft.display_name = data.display_name
	draft.division = data.division
	draft._next_id = int(data.next_id)
	for entry in data.parts:
		if not entry is Dictionary or entry.size() != 8:
			return null
		for field in ["id", "definition", "parent", "socket"]:
			if not entry.get(field) is String:
				return null
		var number: int = entry.id.trim_prefix("p").to_int()
		if number < 1 or number >= draft._next_id or entry.id != "p%d" % number \
				or not PartCatalog.PARTS.has(entry.definition) or not draft.part(entry.id).is_empty() \
				or not _integer(entry.get("x"), 0, PartCatalog.GRID.x - 1) \
				or not _integer(entry.get("y"), 0, PartCatalog.GRID.y - 1) \
				or not _integer(entry.get("turns"), 0, 3) or not _integer(entry.get("group"), 1, 2):
			return null
		var record: Dictionary = entry.duplicate()
		for field in ["x", "y", "turns", "group"]:
			record[field] = int(record[field])
		draft.parts.append(record)
	return draft


static func _integer(value: Variant, low: int, high: int) -> bool:
	return (value is int or value is float) and value >= low and value <= high and value == floor(value)
