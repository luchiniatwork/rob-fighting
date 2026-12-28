class_name CareerSave
extends RefCounted
## A successful primary rename commits one team. Mirror the same revision.
## Previewing a slot never consumes an interrupted entry or writes a file.
const VERSION := 3
const SLOTS := 3
const REVISION_LIMIT := 1000000000
const LEGACY_CLASSES := ["antweight", "beetleweight"]
const PATH := "user://career.json"
const MIRROR := "user://career.backup.json"
const MAX_BYTES := 2000000
var snapshot := {}
var warning := ""
var blocked := false
var slot: int
var path: String
var mirror: String
var _copies := {}


func _init(number := 1) -> void:
	slot = number
	if number < 1 or number > SLOTS:
		blocked = true
		return
	path = PATH if number == 1 else "user://career_%d.json" % number
	mirror = MIRROR if number == 1 else "user://career_%d.backup.json" % number
	_copies = {path: null, mirror: null}


static func ticket(number: int, revision: int) -> int:
	# Preserve existing slot one's pending IDs, including v1 registrations.
	return (number - 1) * REVISION_LIMIT + revision


func read_team() -> Dictionary:
	snapshot = {}
	warning = ""
	blocked = path.is_empty()
	if blocked:
		return {}
	var source := ""
	for file in [path, mirror]:
		_copies[file] = null
		if DirAccess.dir_exists_absolute(file):
			return _block(L10n.t("Save path is a folder. Check permissions."))
		if not FileAccess.file_exists(file):
			continue
		var raw := _read(file)
		if raw.is_empty() and FileAccess.get_size(file) != 0:
			return _block(L10n.t("File inaccessible or too large. Check both copies."))
		_copies[file] = raw
		if file == mirror and source == path and raw == _copies[path]:
			continue
		var data := _unpack(raw)
		if _newer(data):
			return _block(L10n.t("Newer save. Open this slot in a newer build."))
		if not valid(data):
			continue
		if data.slot != slot:
			return _block(L10n.t("Wrong slot. Return these files to their original slot."))
		if not snapshot.is_empty() and (snapshot.name != data.name or (data.revision == snapshot.revision and data != snapshot)):
			return _block(L10n.t("Copies disagree. Restore the intended save."))
		if snapshot.is_empty() or data.revision > snapshot.revision:
			snapshot = data
			source = file
	if source == mirror:
		warning = L10n.t("Recovered from backup. The next save will restore the primary file.")
	elif source == path and _copies[path] != _copies[mirror]:
		warning = L10n.t("Backup missing or stale. The next save will restore it.")
	elif source.is_empty() and (_copies[path] != null or _copies[mirror] != null):
		return _block(L10n.t("Unreadable career. Restore or move both files."))
	return snapshot.duplicate(true)


func _block(message: String) -> Dictionary:
	blocked = true
	snapshot = {}
	warning = message + L10n.t(" Files unchanged.")
	return {}


func commit(data: Dictionary) -> bool:
	if blocked or data.get("slot") != slot or data.get("revision") != snapshot.get("revision", 0) or not _unchanged():
		warning = L10n.t("Save changed or inaccessible. Reopen Career before continuing.")
		return false
	var next := data.duplicate(true)
	next.revision += 1
	var body := JSON.stringify(next)
	var raw := JSON.stringify({"body": body, "checksum": body.sha256_text()})
	if raw.to_utf8_buffer().size() > MAX_BYTES or decode(raw) != next or not _replace(path, raw):
		warning = L10n.t("Save failed. Check free space and permissions, then retry.")
		return false
	_copies[path] = raw
	data.revision = next.revision
	snapshot = next
	warning = ""
	if _replace(mirror, raw):
		_copies[mirror] = raw
	else:
		warning = L10n.t("Saved, but could not update the backup.")
	return true


func _unchanged() -> bool:
	for file in _copies:
		if DirAccess.dir_exists_absolute(file) or FileAccess.file_exists(file) != (_copies[file] != null):
			return false
		if _copies[file] != null and _read(file) != _copies[file]:
			return false
	return true


static func _replace(path: String, raw: String) -> bool:
	var temp := path + ".tmp"
	var folder := DirAccess.open(temp.get_base_dir())
	if not folder or folder.is_link(temp.get_file()):
		return false
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return false
	var ok := file.store_string(raw)
	file.flush()
	var error := file.get_error()
	file.close()
	if not ok or error != OK or _read(temp) != raw:
		return false
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(temp), ProjectSettings.globalize_path(path)) == OK


static func _read(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > MAX_BYTES:
		return ""
	return file.get_as_text()


static func decode(raw: String) -> Dictionary:
	var data := _unpack(raw)
	return data if valid(data) else {}


static func _unpack(raw: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(raw) != OK or not json.data is Dictionary:
		return {}
	var body: Variant = json.data.get("body")
	if not body is String or body.sha256_text() != json.data.get("checksum"):
		return {}
	if json.parse(body) != OK or not json.data is Dictionary:
		return {}
	var data: Dictionary = json.data
	if _newer(data):
		return {"version": VERSION + 1}
	if not _integers(data):
		return {}
	# Validate the entire old ladder (including registration) before extending
	# it. Never infer legacy from missing teams in a damaged current save.
	if data.get("version") in [1, 2]:
		if data.get("slot", 1) != 1:
			return {}
		data.partner = {}
		data.extension = ""
		data.development = CareerDevelopment.initial()
		data.badges = [] if data.get("renew", "") == "" else [data.renew]
		var classes: Array = LEGACY_CLASSES if data.version == 1 else CareerTour.CLASSES.keys()
		if not _valid(data, data.version, classes):
			return {}
		if data.version == 1 and data.teams.has("beetleweight") and data.teams.beetleweight.cups > 0:
			data.teams.featherweight = CareerTour.new_season("featherweight")
		data.slot = 1
		data.version = VERSION
	return data


static func _future(value: Variant, supported: int) -> bool:
	return (value is int or value is float) and value > supported


static func _newer(data: Dictionary) -> bool:
	if _future(data.get("version"), VERSION):
		return true
	if data.get("teams") is Dictionary:
		for team in data.teams.values():
			if not team is Dictionary:
				continue
			if team.get("plan") is Dictionary and _future(team.plan.get("version"), RobotBlueprint.VERSION):
				return true
			if team.get("rivals") is Dictionary:
				for rival in team.rivals.values():
					if rival is Dictionary and rival.get("plan") is Dictionary and _future(rival.plan.get("version"), RobotBlueprint.VERSION):
						return true
	return false


# JSON parses numbers as floats. Career data uses whole percentages and
# whole dollars. Never round fractions or let a nested field change type.
static func _integers(data: Variant, depth := 0) -> bool:
	if depth > 12:
		return false
	for key in (data.keys() if data is Dictionary else range(data.size())):
		var value: Variant = data[key]
		if value is Dictionary or value is Array:
			if not _integers(value, depth + 1):
				return false
		elif value is float:
			if not is_finite(value) or value != floor(value) or absf(value) > 1e12:
				return false
			data[key] = int(value)
	return true


static func _number(value: Variant, low := 0, high := 1000000000) -> bool:
	return value is int and value >= low and value <= high


static func valid(data: Dictionary) -> bool:
	return _number(data.get("slot"), 1, SLOTS) and _valid(data, VERSION, CareerTour.CLASSES.keys())


static func _valid(data: Dictionary, version: int, classes: Array) -> bool:
	if data.get("version") != version or not _number(data.get("revision"), 1) \
			or not data.get("name") is String or data.name.strip_edges().is_empty() or data.name.length() > 22 \
			or not _number(data.get("cash")) or not _number(data.get("rep")) or not _number(data.get("bouts")) \
			or not data.get("teams") is Dictionary or data.get("division") not in data.teams:
		return false
	if not CareerDevelopment.valid(data.get("development")):
		return false
	var unlocked := true
	for division in classes:
		if unlocked != data.teams.has(division):
			return false
		if unlocked:
			if not _valid_team(division, data.teams[division]):
				return false
			if "seals" not in data.development.projects:
				for item in data.teams[division].stock:
					if item.get("sealed", false):
						return false
			if version < VERSION:
				CareerTour.migrate(division, data.teams[division])
			elif not CareerTour.valid_season(division, data.teams[division]):
				return false
			unlocked = data.teams[division].cups > 0
	for division in data.teams:
		if division not in classes:
			return false
	if not _valid_deal(data) or not _valid_debrief(data.get("last")) or not data.get("pending") is Dictionary:
		return false
	if data.last.has("world") and (data.last.world != true or not data.teams.has(CareerTour.WORLD)
			or data.teams[CareerTour.WORLD].cups < 1):
		return false
	if data.pending.is_empty():
		return true
	var team: Dictionary = data.teams[data.division]
	var quote := CareerGarage.quote(data.division, team)
	# Historical registrations must still forfeit on resume. Accept only
	# the newly detected stroke conflict, with all old entry checks intact.
	if not quote.error.is_empty():
		if team.plan.version >= RobotBlueprint.VERSION or not quote.hardware_ready:
			return false
		var inspection := BlueprintValidator.check(RobotBlueprint.from_dict(team.plan))
		if not inspection.repairable or not CareerTour.equipment_error(inspection.records, data.division).is_empty():
			return false
	if data.pending.get("serials") != quote.serials \
			or data.pending.get("id") != ticket(data.get("slot", 1), data.revision):
		return false
	if data.pending.has("event"):
		return version == VERSION and CareerTour.invited(data) \
			and data.pending.event == CareerTour.event_id(data.division, team) \
			and data.pending.get("rival") == CareerTour.guest(data.division, team)
	return team.step < CareerTour.CLOSED and data.pending.get("rival") == CareerTour.opponent(data.division, team, team.step)


static func _valid_team(division: String, team: Variant) -> bool:
	if not team is Dictionary or not _number(team.get("season"), 1) or not _number(team.get("cups"), 0, team.season) \
			or not _number(team.get("step"), 0, CareerTour.CLOSED) or not team.get("league") is Array \
			or team.league.size() != clampi(team.step - 1, 0, 3) or not team.get("records") is Dictionary \
			or not team.get("stock") is Array:
		return false
	var draft := RobotBlueprint.from_dict(team.get("plan"))
	if not draft or draft.division != division:
		return false
	for score in team.league:
		if not _number(score, -1, 1):
			return false
	for id in CareerTour.CLASSES[division].roster + [CareerTour.PLAYER]:
		var record: Variant = team.records.get(id)
		if not record is Array or record.size() != 3:
			return false
		for score in record:
			if not _number(score):
				return false
	var counts := {}
	for item in team.stock:
		if not item is Dictionary or item.get("part") not in PartCatalog.PARTS or not _number(item.get("hp"), 0, 100):
			return false
		if not item.get("sealed", false) is bool:
			return false
		counts[item.part] = counts.get(item.part, 0) + 1
		if counts[item.part] > CareerGarage.MAX_PER_PART:
			return false
	return true


static func _valid_deal(data: Dictionary) -> bool:
	if not data.get("cooldown") is Dictionary or not data.get("badges") is Array:
		return false
	for badge in data.badges:
		if badge not in CareerDeals.OFFERS or data.badges.count(badge) > 1:
			return false
	for id in data.cooldown:
		if id not in CareerDeals.OFFERS or not _number(data.cooldown[id], 1, CareerDeals.COOLDOWN):
			return false
	var seen := []
	var occupied := []
	for seat in CareerDeals.SEATS:
		var deal: Variant = data.get(seat)
		var renew: Variant = data.get(CareerDeals.SEATS[seat])
		if not deal is Dictionary or (renew != "" and renew not in CareerDeals.OFFERS):
			return false
		if deal.is_empty() and renew == "":
			continue
		var id: Variant = deal.get("id", renew)
		if id not in CareerDeals.OFFERS or id in seen or id in data.cooldown:
			return false
		seen.append(id)
		var sector := CareerDeals.sector(id)
		if sector in occupied:
			return false
		occupied.append(sector)
		if deal.is_empty():
			if renew not in data.badges:
				return false
			continue
		if renew != "" or not deal.get("performance", false) is bool \
				or not _number(deal.get("played"), 0, CareerDeals.OFFERS[id].term - 1) \
				or not _number(deal.get("met"), 0, deal.played):
			return false
	return true


static func _valid_debrief(last: Variant) -> bool:
	if not last is Dictionary:
		return false
	if last.is_empty():
		return true
	for field in ["headline", "news", "contract", "fixture"]:
		if not last.get(field) is String or last[field].length() > 280:
			return false
	for field in ["prize", "fee", "bonus", "attacks"]:
		if not _number(last.get(field)):
			return false
	if not _number(last.get("rep"), -10, 100) or not last.get("wear") is Array or last.wear.size() > 128:
		return false
	for row in last.wear:
		if not row is Dictionary or row.get("part") not in PartCatalog.PARTS or not _number(row.get("serial")) \
				or not _number(row.get("before"), 0, 100) or not _number(row.get("hp"), 0, 100) or not _number(row.get("cost")):
			return false
	return true
