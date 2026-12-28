extends "res://tests/free_flow.gd"
## Preserve old drafts, not permission to play through a mounted tool.
const SLOT := "user://workshop_1.json"


func _run() -> void:
	for path in [SLOT, CareerSave.PATH, CareerSave.MIRROR]:
		if FileAccess.file_exists(path):
			push_error("Use a fresh XDG_DATA_HOME for stroke clearance")
			quit(1)
			return
	_geometry()
	menu = load("res://core/main_menu.tscn").instantiate()
	root.add_child(menu)
	current_scene = menu
	await _wait(6)
	await _placement()
	await _sandbox_repair()
	menu.free()
	await _career_repair()
	await create_timer(0.4).timeout
	print("Stroke clearance: %d failed" % failed)
	quit(1 if failed else 0)


func _mounted(tool: String, ramp := "flipper", x := 2, socket := "left") -> RobotBlueprint:
	var draft := RobotBlueprint.starter(ramp, "antweight")
	draft.remove(draft.part_at(Vector2i(2, 1)).id)
	var post := draft.place("duplex", Vector2i(x, 1))
	draft.attach(tool, post, socket, 2)
	return draft


func _geometry() -> void:
	for kind in ["flipper", "lifter"]:
		for tool in ["saw", "flame"]:
			for side in ["left", "right"]:
				var draft := _mounted(tool, kind, 2, side)
				if side == "right":
					draft.parts.back().group = 1
					draft.parts.reverse()
				var report := BlueprintValidator.check(draft, false)
				_check("No clearance" in str(report.fit_errors) and not RobotAssembly.build(draft, false),
					"C2 %s %s vs %s, even in no cap" % [side, tool, kind])
				var outside := _mounted(tool, kind, 0 if side == "left" else 4, side)
				_check(RobotAssembly.build(outside) != null, "outboard %s %s clears %s" % [side, tool, kind])
			_check(RobotAssembly.build(_mounted(tool, "wedge")) != null, "stationary wedge fits under " + tool)
		var blade: Dictionary = RobotAssembly.preview(RobotBlueprint.starter(kind)).records.back()
		var angle := Fighter.FLIP_ANGLE if kind == "flipper" else ToolMotion.LIFT_ANGLE
		var lip := Vector3(0, -blade.size.y, -blade.size.z) * 0.5
		var size := Vector3.ONE * 0.002
		var mid := ToolMotion.lift_pose(blade, 0.43, angle) * lip
		var high: Vector3 = blade.transform * lip
		high.y = (ToolMotion.lift_pose(blade, 1.0, angle) * lip).y
		_check(ToolMotion.blade_crosses(blade, AABB(mid - size * 0.5, size))
			and not ToolMotion.blade_crosses(blade, AABB(high - size * 0.5, size)),
			kind + " includes the intermediate lip, not the empty high corner of its sweep")


func _placement() -> void:
	_click(_node("Library"))
	await _wait(4)
	_click(_node("Edit"))
	await _wait(6)
	var editor := (menu.get_node("Practice") as Practice).workshop
	var ui := editor.ui
	_tap(KEY_UP)
	_tap(KEY_DELETE)
	_click(ui.categories[3])
	await _wait(4)
	_click(ui.palette.duplex)
	_tap(KEY_ENTER)
	await _wait(4)
	var before := editor.get_blueprint()
	_check(before.part_at(Vector2i(2, 1)).definition == "duplex", "place Twin post at C2 from the sandbox palette")
	for tool in ["saw", "flame"]:
		_click(ui.palette[tool])
		await _wait(4)
		_check("No clearance" in ui.message.text and editor.get_blueprint().to_dict() == before.to_dict(),
			"reject " + tool + " at placement and preserve the good draft")
		if capture:
			await _capture("reject-" + tool)
	_click(ui.back)
	await _wait(4)
	_click(_node("Back"))
	await _wait(4)


func _old(draft: RobotBlueprint, version: int) -> Dictionary:
	var plan := draft.to_dict()
	plan.version = version
	if version == 1:
		for key in ["outline", "finish", "tuning"]:
			plan.erase(key)
	return plan


func _remove_saw(editor: Workshop) -> void:
	editor.ui.deck.grab_focus()
	_tap(KEY_UP)
	_tap(KEY_ENTER)
	await _wait(4)
	_click(editor.ui.sockets[0])
	_tap(KEY_DELETE)
	await _wait(4)
	_check(not editor.ui.test.disabled and editor.get_blueprint().parts.size() == 8, "remove just the offending saw")


func _sandbox_repair() -> void:
	var saved := _mounted("saw")
	var raw := ""
	for version in [1, 2]:
		raw = JSON.stringify(_old(saved, version))
		_check(CareerSave._replace(SLOT, raw), "stage old sandbox slot v%d" % version)
		var copy := BlueprintStore.load_slot(1)
		_check(copy and copy.to_dict() == saved.to_dict() and not RobotAssembly.build(copy, false)
			and BlueprintStore.save_slot(1, copy, false) != OK and FileAccess.get_file_as_string(SLOT) == raw,
			"preserve all IDs, order, groups and original bytes v%d; not a playable slot" % version)
	var bad := _old(saved, 2)
	bad.parts.back().parent = "p999"
	_check(CareerSave._replace(SLOT, JSON.stringify(bad)) and not BlueprintStore.load_slot(1, false), "broken graphs are not drafts")
	_check(CareerSave._replace(SLOT, JSON.stringify(saved.to_dict())) and not BlueprintStore.load_slot(1, false),
		"invalid current sandbox file cannot claim legacy eligibility")
	_check(CareerSave._replace(SLOT, raw), "restore the v2 fixture")
	for page in ["Local", "Exhibition"]:
		_click(_node(page))
		await _wait(5)
		var index := menu.library.designs.keys().find("slot_1")
		_check(index >= 0 and (_node("Robot0") as OptionButton).is_item_disabled(index)
			and (_node("Robot1") as OptionButton).is_item_disabled(index), page + " cannot select the repair slot")
		_click(_node("Back"))
		await _wait(4)
	_click(_node("Library"))
	await _wait(4)
	_select("Design", menu.library.designs.keys().find("slot_1"))
	_select("Weight", 1)
	_click(_node("Practice"))
	await _wait(6)
	var host := menu.get_node("Practice") as Practice
	var editor := host.workshop
	_tap(KEY_D)
	_check(not host.bout and editor.get_blueprint().to_dict() == saved.to_dict() and editor.ui.save.disabled
		and editor.ui.trial.disabled and editor.ui.test.disabled and "No clearance" in editor.ui.message.text
		and FileAccess.get_file_as_string(SLOT) == raw, "Practice now and road test stay in the editor; no write")
	if capture:
		await _capture("repair-slot")
	await _remove_saw(editor)
	_click(editor.ui.save)
	await _wait(4)
	var fixed := BlueprintStore.load_slot(1)
	_check(fixed and RobotAssembly.build(fixed) and JSON.parse_string(FileAccess.get_file_as_string(SLOT)).version == RobotBlueprint.VERSION
		and FreeLibrary.new().can_enter("slot_1"), "save upgrades the repaired slot and restores eligibility")
	_click(editor.ui.test)
	await _wait(6)
	_check(host.bout != null, "the same sandbox can test after repair")
	_tap(KEY_ESCAPE)
	await _wait(5)


func _pack(state: Dictionary) -> String:
	var body := JSON.stringify(state)
	return JSON.stringify({"body": body, "checksum": body.sha256_text()})


func _career_repair() -> void:
	var club := CareerTeam.new()
	_check(club.create("Old Iron"), "seed a career")
	var draft := _mounted("saw")
	for version in [1, 2, CareerSave.VERSION]:
		var historical := club.state.duplicate(true)
		historical.version = version
		var team: Dictionary = historical.teams.antweight
		team.plan = _old(draft, mini(version, 2))
		for part in draft.parts:
			team.stock.append({"part": part.definition, "hp": 100})
		if version < 3:
			for key in ["rivals", "fixtures", "format", "invite"]:
				team.erase(key)
		var raw := _pack(historical)
		var idle := CareerSave.decode(raw)
		_check(not idle.is_empty() and idle.teams.antweight.plan == team.plan, "preserve affected idle career v%d" % version)
		historical.pending = {"id": historical.revision, "rival": "zip", "serials": CareerGarage.quote("antweight", team).serials}
		raw = _pack(historical)
		_check(CareerSave._replace(CareerSave.PATH, raw) and CareerSave._replace(CareerSave.MIRROR, raw), "stage locked v%d entry" % version)
		var inspection := CareerSave.new().read_team()
		_check(not inspection.is_empty() and inspection.pending == historical.pending and CareerSave._read(CareerSave.PATH) == raw
			and CareerSave._read(CareerSave.MIRROR) == raw, "inspect v%d registration without writes or settlement" % version)
		for mutation in ["serial", "wear", "current"]:
			var invalid := historical.duplicate(true)
			match mutation:
				"serial": invalid.pending.serials.p1 = 999
				"wear": invalid.teams.antweight.stock[0].hp = 0
				"current": invalid.teams.antweight.plan.version = RobotBlueprint.VERSION
			_check(CareerSave.decode(_pack(invalid)).is_empty(), "reject forged " + mutation + " in an interrupted entry")
		var loaded := CareerTeam.new()
		loaded.resume()
		_check(loaded.interrupted and loaded.idle() and loaded.state.bouts == 1 and loaded.state.last.prize == 0
			and loaded.state.cash == historical.cash and loaded.team().stock.all(func(item: Dictionary) -> bool: return item.hp == 90)
			and loaded.plan().to_dict() == draft.to_dict(), "one automatic forfeit; preserve plan, stock and cash v%d" % version)
		var settled := CareerSave._read(CareerSave.PATH)
		loaded.resume()
		_check(not loaded.interrupted and loaded.state.bouts == 1 and loaded.register() == 0 and not loaded.quote().error.is_empty()
			and not CareerGarage.build(loaded.team(), loaded.quote().serials) and CareerSave._read(CareerSave.PATH) == settled
			and CareerSave._read(CareerSave.MIRROR) == settled, "no repeat settlement or eligibility bypass on reload")
	var career: Career = load("res://career/career.tscn").instantiate()
	root.add_child(career)
	current_scene = career
	await _wait(5)
	_click(career.view.buttons.edit)
	await _wait(5)
	var editor := career.practice.workshop
	_check(editor.ui.test.disabled and editor.get_blueprint().to_dict() == draft.to_dict(), "repair in the original career garage")
	await _remove_saw(editor)
	_click(editor.ui.back)
	await _wait(6)
	_check(career.club.team().plan.version == RobotBlueprint.VERSION and career.club.quote().error.is_empty()
		and career.club.team().stock.size() == draft.parts.size(), "repair unlocks official entry without deleting the owned saw")
	_click(career.view.buttons.pagescout)
	await _wait(5)
	_click(career.view.buttons.fight)
	await _wait(6)
	_check(career.bout != null and career.club.state.pending.id > 0, "register the fixed machine through Scout & fight")
	career.free()
