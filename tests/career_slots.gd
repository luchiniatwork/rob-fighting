extends "res://tests/combat.gd"
## Run only in an empty XDG_DATA_HOME. Exercise real file failures and v1/v2 containers.


func _run() -> void:
	for number in range(1, CareerSave.SLOTS + 1):
		var store := CareerSave.new(number)
		for path in [store.path, store.mirror, store.path + ".tmp", store.mirror + ".tmp"]:
			if FileAccess.file_exists(path) or DirAccess.dir_exists_absolute(path):
				push_error("Use a fresh XDG_DATA_HOME for career slots")
				quit(1)
				return
	_check(not CareerTeam.new(0).create("Zero") and not CareerTeam.new(4).create("Four"), "fixed slot bounds")
	_legacy()
	var first := CareerTeam.new()
	first.resume()
	var other := CareerTeam.new(2)
	_check(other.create("Cinder") and other.buy_missing(), "create second career independently")
	var guard := _files(first.store)
	_restore_slot(other)
	_check(guard == _files(first.store), "slot two recovery leaves legacy files byte-identical")
	_tickets()
	_protection()
	print("Career slots: %d failed" % failed)
	quit(1 if failed else 0)


func _files(store: CareerSave) -> Array:
	return [FileAccess.get_file_as_bytes(store.path), FileAccess.get_file_as_bytes(store.mirror)]


func _pack(state: Dictionary) -> String:
	var body := JSON.stringify(state)
	return JSON.stringify({"body": body, "checksum": body.sha256_text()})


func _legacy() -> void:
	var team := CareerTour.new_season("antweight")
	for key in ["invite", "format", "rivals", "fixtures"]:
		team.erase(key)
	for part in team.plan.parts:
		team.stock.append({"part": part.definition, "hp": 98})
	var legacy := {"version": 1, "revision": 3, "name": "Ember", "cash": 40, "rep": 0,
		"bouts": 0, "division": "antweight", "teams": {"antweight": team}, "cooldown": {}, "renew": "",
		"deal": {}, "pending": {}, "last": {}}
	var current: Dictionary = team.plan.duplicate(true)
	for version in [1, 2]:
		for blueprint in [1, 2]:
			legacy.version = version
			team.plan = current.duplicate(true)
			if blueprint == 1:
				team.plan.version = 1
				for key in ["finish", "outline", "tuning"]:
					team.plan.erase(key)
			var raw := _pack(legacy)
			_check(CareerSave._replace(CareerSave.PATH, raw) and CareerSave._replace(CareerSave.MIRROR, raw), "stage old data")
			var club := CareerTeam.new()
			club.resume()
			_check(club.state.version == CareerSave.VERSION and club.state.slot == 1 and club.team().plan == team.plan
				and club.team().stock == team.stock and CareerSave._read(CareerSave.PATH) == raw
				and CareerSave._read(CareerSave.MIRROR) == raw, "read-only v%d / blueprint v%d" % [version, blueprint])
			_check(club.service_plan() and club.state.revision == 4 and club.quote().service == 0
				and CareerSave.decode(CareerSave._read(CareerSave.MIRROR)) == club.state, "upgrade at commit, mirrored")
	team.season = 2
	team.step = 5
	team.league = [0, 0, 1]
	legacy.pending = {"id": 3, "serials": CareerGarage.quote("antweight", team).serials, "rival": "etch"}
	# S2 used reverse / forward / reverse. Etch earned three + three from P1.
	var playoff := CareerSave.decode(_pack(legacy))
	_check(not playoff.is_empty() and playoff.pending == legacy.pending and playoff.teams.antweight.format == "league"
		and CareerTour.table("antweight", playoff.teams.antweight)[1] == {"id": "etch", "points": 6, "seed": 3},
		"legacy locked title keeps old table and opponent")


func _restore_slot(club: CareerTeam) -> void:
	var store := club.store
	var good := _files(store)
	var tmp := ProjectSettings.globalize_path(store.path + ".tmp")
	_check(CareerSave._replace(store.path, "{bad"), "tear second primary")
	club.resume()
	_check(not store.warning.is_empty() and _files(store)[1] == good[1], "retain backup")
	var before := club.state.duplicate(true)
	_check(DirAccess.make_dir_absolute(tmp) == OK and not club.buy("skin") and club.state == before
		and _files(store)[1] == good[1], "failed restore rolls back without replacing mirror")
	DirAccess.remove_absolute(tmp)
	_check(club.buy("skin") and _files(store)[0] == _files(store)[1], "retry restores both copies")
	var id := club.register()
	_check(id > 0 and DirAccess.make_dir_absolute(tmp) == OK, "enter and block settlement")
	var resumed := CareerTeam.new(2)
	resumed.resume()
	_check(resumed.interrupted and resumed.state.pending.id == id and not resumed.idle()
		and not resumed.sign("jack") and resumed.state.bouts == 0, "blocked interrupted entry stays locked")
	DirAccess.remove_absolute(tmp)
	_check(resumed.forfeit(id) and not club.forfeit(id) and not resumed.forfeit(id), "only the fresh writer settles")
	club.resume()
	_check(not club.interrupted and club.state.bouts == 1 and club.state.last.prize == 0, "one forfeit on reload")


func _tickets() -> void:
	var a := CareerTeam.new()
	var b := CareerTeam.new(2)
	a.resume()
	b.resume()
	while a.state.revision < b.state.revision:
		if not a.save_plan(a.plan()):
			_check(false, "align revisions")
			return
	var id_a := a.register()
	var id_b := b.register()
	_check(id_a > 0 and id_b > 0 and id_a != id_b and a.state.revision == b.state.revision, "simultaneous registrations at same revision")
	var damage := RobotCondition.new(RobotAssembly.build(a.plan())).snapshot()
	var report := {"winner": 0, "method": "ko", "local_versus": false, "metrics": [{"attacks": 1}, {}], "damage": [damage, {}]}
	var guard := _files(b.store)
	_check(not b.settle(id_a, report) and not a.forfeit(id_b) and a.settle(id_a, report)
		and guard == _files(b.store), "same robot, foreign ticket blocked")
	_check(b.forfeit(id_b) and not b.exhibition(a.receipt_id(), report), "guest receipt scoped to slot")
	var old := _files(a.store)
	_check(not a.settle(id_a, report) and b.exhibition(b.receipt_id(), report) and old == _files(a.store), "duplicate ignored")
	a.resume()
	b.resume()
	_check(a.team().step == 1 and b.team().step == 0 and b.team().stock.size() == a.team().stock.size() + 1, "different records and stock")


func _protection() -> void:
	var club := CareerTeam.new(3)
	_check(club.create("Brass"), "create third slot")
	var newer := club.state.duplicate(true)
	newer.version += 1
	_check(CareerSave._replace(club.store.mirror, _pack(newer)), "stage newer backup")
	var guard := _files(club.store)
	_check(not club.buy("skin"), "external mirror update blocks stale write")
	club.resume()
	_check(club.store.blocked and not club.create("No") and _files(club.store) == guard, "protect future backup behind valid primary")
	var saved := CareerSave.decode(CareerSave._read(club.store.path))
	saved.teams.antweight.plan.version += 1
	_check(CareerSave._replace(club.store.mirror, _pack(saved)), "stage future plan")
	club.resume()
	_check(club.store.blocked, "protect future blueprint")
	_check(CareerSave._replace(club.store.mirror, CareerSave._read(CareerSave.PATH)), "stage wrong-slot copy")
	club.resume()
	_check(club.store.blocked, "wrong slot cannot be loaded or overwritten")
