class_name CareerSave
extends RefCounted
## One team, separate from the five sandbox slots. A successful rename is the
## commit point. Mirror the same revision, not the previous bout, for recovery.
const VERSION := 2
const LEGACY_CLASSES := ["antweight", "beetleweight"]
const PATH := "user://career.json"
const MIRROR := "user://career.backup.json"
const MAX_BYTES := 2000000
var snapshot := {}
var warning := ""
var blocked := false
var _source := ""
var _recovering_from := ""


func read_team() -> Dictionary:
	snapshot = {}
	warning = ""
	blocked = false
	_source = ""
	_recovering_from = ""
	for path in [PATH, MIRROR]:
		if not FileAccess.file_exists(path):
			continue
		var raw := _read(path)
		var data := _unpack(raw)
		if data.get("version") is int and data.version > VERSION:
			blocked = true
			warning = "This career uses a newer save version. Open it in a newer build. Files unchanged."
			return {}
		if valid(data):
			snapshot = data
			_source = raw
			if path == MIRROR:
				warning = "Recovered from backup. The next save will restore the primary file."
			return snapshot.duplicate(true)
		if path == PATH:
			_recovering_from = raw
	if FileAccess.file_exists(PATH) or FileAccess.file_exists(MIRROR):
		blocked = true
		warning = "Unreadable career. No files changed. Restore or move both career files before creating a team."
	return {}


func commit(data: Dictionary) -> bool:
	if blocked or not _unchanged():
		warning = "Save changed or inaccessible. Reopen Career before continuing."
		return false
	data.revision += 1
	var body := JSON.stringify(data)
	var raw := JSON.stringify({"body": body, "checksum": body.sha256_text()})
	if raw.length() > MAX_BYTES or decode(raw) != data or not _replace(PATH, raw):
		warning = "Save failed. Check free space and permissions, then retry."
		return false
	_source = raw
	_recovering_from = ""
	snapshot = data.duplicate(true)
	warning = "" if _replace(MIRROR, raw) else "Saved, but could not update the backup."
	return true


func _unchanged() -> bool:
	if _source.is_empty():
		return not FileAccess.file_exists(PATH) and not FileAccess.file_exists(MIRROR)
	var primary := _read(PATH)
	return primary == _source or (primary == _recovering_from and _read(MIRROR) == _source)


static func _replace(path: String, raw: String) -> bool:
	var temp := path + ".tmp"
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
	if json.parse(body) != OK or not json.data is Dictionary or not _integers(json.data):
		return {}
	var data: Dictionary = json.data
	# Validate the entire old ladder (including registration) before extending
	# it. Never infer legacy from missing teams in a damaged current save.
	# Keep _source byte-exact; the next normal transaction persists version 2.
	if data.get("version") == 1:
		if not _valid(data, 1, LEGACY_CLASSES):
			return {}
		if data.teams.has("beetleweight") and data.teams.beetleweight.cups > 0:
			data.teams.featherweight = CareerTour.new_season("featherweight")
		data.version = VERSION
	return data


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
	return _valid(data, VERSION, CareerTour.CLASSES.keys())


static func _valid(data: Dictionary, version: int, classes: Array) -> bool:
	if data.get("version") != version or not _number(data.get("revision"), 1) \
			or not data.get("name") is String or data.name.strip_edges().is_empty() or data.name.length() > 22 \
			or not _number(data.get("cash")) or not _number(data.get("rep")) or not _number(data.get("bouts")) \
			or not data.get("teams") is Dictionary or data.get("division") not in data.teams:
		return false
	var unlocked := true
	for division in classes:
		if unlocked != data.teams.has(division):
			return false
		if unlocked:
			if not _valid_team(division, data.teams[division]):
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
	return team.step < CareerTour.CLOSED and quote.error.is_empty() \
		and data.pending.get("id") == data.revision and data.pending.get("serials") == quote.serials \
		and data.pending.get("rival") == CareerTour.opponent(data.division, team, team.step)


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
		counts[item.part] = counts.get(item.part, 0) + 1
		if counts[item.part] > CareerGarage.MAX_PER_PART:
			return false
	return true


static func _valid_deal(data: Dictionary) -> bool:
	if not data.get("deal") is Dictionary or not data.get("cooldown") is Dictionary \
			or (data.get("renew") != "" and data.get("renew") not in CareerDeals.OFFERS):
		return false
	for id in data.cooldown:
		if id not in CareerDeals.OFFERS or not _number(data.cooldown[id], 1, CareerDeals.COOLDOWN):
			return false
	var deal: Dictionary = data.deal
	if deal.is_empty():
		return true
	if deal.get("id") not in CareerDeals.OFFERS or data.renew != "" or deal.id in data.cooldown \
			or not deal.get("performance", false) is bool:
		return false
	return _number(deal.get("played"), 0, CareerDeals.OFFERS[deal.id].term - 1) \
		and _number(deal.get("met"), 0, deal.played)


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
