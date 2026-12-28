extends "res://tests/road_test.gd"
## Legacy files, malformed settings, geometry and controls across both hosts.
const SLOT := "user://workshop_1.json"


func _run() -> void:
	for path in [SLOT, CareerSave.PATH, CareerSave.MIRROR]:
		if FileAccess.file_exists(path):
			push_error("Use a fresh XDG_DATA_HOME for customization")
			quit(1)
			return
	_legacy()
	_bad_options()
	_tradeoffs()
	await _edit()
	await _career()
	print("Customization: %d failed" % failed)
	quit(1 if failed else 0)


func _v1(draft: RobotBlueprint) -> Dictionary:
	var data := draft.to_dict()
	data.version = 1
	for field in ["outline", "tuning", "finish"]:
		data.erase(field)
	return data


func _legacy() -> void:
	for kind in ["flipper", "wedge", "saw", "hammer", "lifter"]:
		var draft := RobotBlueprint.starter(kind, "antweight")
		draft.parts.reverse()
		var raw := JSON.stringify(_v1(draft))
		_check(CareerSave._replace(SLOT, raw), "stage 1.0 slot " + kind)
		var migrated := BlueprintStore.load_slot(1)
		_check(migrated and migrated.to_dict() == draft.to_dict() and FileAccess.get_file_as_string(SLOT) == raw,
			"legacy " + kind + " keeps every ID, order, trigger and rating without rewriting")
		_check(BlueprintStore.save_slot(1, migrated) == OK and BlueprintStore.load_slot(1).to_dict() == draft.to_dict(),
			"normal save round-trips upgraded " + kind)


func _bad_options() -> void:
	var draft := RobotBlueprint.starter()
	var default := draft.to_dict()
	for corruption in [{"outline": "void"}, {"version": 1}, {"tuning": null}, {"finish": []},
			{"tuning": {"p1": {"gear": "stock", "tyre": "stock"}}},
			{"tuning": {"p888": {"gear": "short", "tyre": "slick"}}},
			{"tuning": {"p5": {"gear": "short", "tyre": "slick", "wear": 0}}},
			{"tuning": {"p5": {"gear": 3.0, "tyre": "slick"}}},
			{"tuning": {"p5": {"gear": "stock", "tyre": "magic"}}}]:
		var bad := default.duplicate(true)
		bad.merge(corruption, true)
		_check(RobotBlueprint.from_dict(bad) == null, "reject " + str(corruption))
	for field in [{"paint": "#abcff"}, {"paint": "0xff00"}, {"paint": "ff00ff00"}, {"paint": 123456},
			{"sponsor": "fake"}, {"livery": {}}, {"decal": "unknown"}, {"hp": 1}]:
		var bad := default.duplicate(true)
		bad.finish.merge(field, true)
		_check(RobotBlueprint.from_dict(bad) == null, "reject paint field " + str(field))
	var before := FileAccess.get_file_as_string(SLOT)
	draft.tuning["p5"] = {"gear": "fake", "tyre": "slick"}
	_check(RobotAssembly.build(draft, false) == null and BlueprintStore.save_slot(1, draft) != OK
		and FileAccess.get_file_as_string(SLOT) == before, "invalid gearing cannot overwrite a good slot")
	draft.tuning.p5.gear = "tall"
	var copy := draft.copy()
	copy.tuning.p5.gear = "short"
	copy.finish.decal = "bolt"
	_check(draft.tuning.p5.gear == "tall" and draft.finish.decal == "arrows", "draft copies own all configuration")
	draft.remove("p5")
	_check(draft.tuning.is_empty(), "removal erases just that instance's adjustment")


func _tradeoffs() -> void:
	var d := RobotBlueprint.starter("crusher")
	var steel := d.copy()
	steel.part_at(Vector2i(1, 2)).definition = "steel_heavy"
	var carbon := d.copy()
	carbon.part_at(Vector2i(1, 2)).definition = "carbon_light"
	var ratings := []
	for draft in [steel, d, carbon]:
		var spec := RobotAssembly.build(draft)
		var state := RobotCondition.new(spec)
		var panel := state.modules.p4
		state.strike(panel.pose.origin + Vector3.UP * panel.data.size.y * 0.5, Vector3.DOWN, 80, "hammer")
		ratings.append([spec.mass, panel.remaining, spec.turn_rate, panel.data.size.y])
	print("PANELS steel 8 / ceramic 6 / carbon 4: mass, remaining armor, yaw, height ", ratings)
	for i in 2:
		_check(ratings[i][0] > ratings[i + 1][0] and ratings[i][1] > ratings[i + 1][1]
			and ratings[i][3] > ratings[i + 1][3], "thickness trades mass and clearance for actual damage resistance")
	var tucked := RobotBlueprint.starter("grappler")
	tucked.place("rail", Vector2i(1, 0), 1)
	_check("outline" in str(BlueprintValidator.check(tucked, false).fit_errors), "mask rejects a rotated footprint across the cutout")
	var over := RobotBlueprint.starter("saw")
	over.attach("flame", over.place("port", Vector2i(2, 6), 2), "tip")
	_check(RobotAssembly.build(over, false) != null, "stock winding current fits")
	over.tuning["p5"] = {"gear": "short", "tyre": "stock"}
	_check("Power shortfall" in str(BlueprintValidator.check(over, false).errors), "regearing cannot bypass peak power in no cap")


func _edit() -> void:
	host = load("res://core/practice.tscn").instantiate()
	root.add_child(host)
	current_scene = host
	editor = host.workshop
	var ui := editor.ui
	await _wait(5)
	for kind: String in RobotBlueprint.JAW_PLANS:
		ui.preset.item_selected.emit(RobotBlueprint.PRESETS.keys().find(kind) + 1)
		ui.deck.move_cursor(Vector2i(2, 0))
		_tap(KEY_ENTER)
		await _wait(3)
		_click(ui.sockets[0])
		await _wait(3)
		_tap(KEY_X)
		await _wait(3)
		_check(ui.test.disabled, "remove " + kind + " without deleting the parent")
		_click(ui.categories[WorkshopView.GROUPS.keys().find("Jaws")])
		await _wait(3)
		var button := ui.palette[RobotBlueprint.JAW_PLANS[kind].tool]
		_click(button)
		await _wait(3)
		_check(not ui.test.disabled and editor.get_blueprint().parts.back().definition == RobotBlueprint.JAW_PLANS[kind].tool,
			"refit " + kind + " from the visible control")
		if capture:
			await _capture(kind + "-deck")
	var initial := editor.get_blueprint()
	var original := RobotAssembly.preview(initial)
	_click(ui.paint)
	await _wait(3)
	_check(ui.config.fields.paint.has_focus(), "paint receives focus")
	_button(3, JOY_BUTTON_A)
	_button(3, JOY_BUTTON_A, false)
	await _wait(3)
	_check(ui.config.fields.paint.get_popup().visible, "pad A opens paint list")
	await process_frame
	_button(3, JOY_BUTTON_DPAD_DOWN)
	await _wait(4)
	_button(3, JOY_BUTTON_DPAD_DOWN, false)
	await _wait(3)
	_button(3, JOY_BUTTON_A)
	_button(3, JOY_BUTTON_A, false)
	await _wait(3)
	_check(editor.get_blueprint().finish.paint == "9a52ec" and ui.config.fields.paint.has_focus(), "D-pad chooses a finish and preserves focus")
	_choose("livery", "racing")
	_choose("decal", "bolt")
	_choose("sponsor", "yard")
	ui.config.custom.text = "12345z"
	ui.config.custom.text_submitted.emit(ui.config.custom.text)
	_check(editor.get_blueprint().finish.paint == "9a52ec" and "hex" in ui.message.text, "malformed paint preserves the draft")
	ui.config.custom.text = "A03FDB"
	ui.config.custom.text_submitted.emit(ui.config.custom.text)
	await _wait(4)
	var painted := editor.get_blueprint()
	var edited := RobotAssembly.preview(painted)
	_check(painted.finish == {"paint": "a03fdb", "sponsor": "yard", "livery": "racing", "decal": "bolt"}, "apply hex, livery, decal and free badge")
	_check(edited.records == original.records and edited.spec.turn_rate == original.spec.turn_rate and edited.cost == original.cost
		and edited.endurance_s == original.endurance_s and edited.inertia == original.inertia,
		"paint does not change any module, power, cost, inertia or handling")
	for field in ui.config.fields.values():
		if field.is_visible_in_tree():
			_check(root.get_visible_rect().encloses(field.get_global_rect()), "paint control in viewport: " + field.tooltip_text)
	_click(ui.balance)
	_tap(KEY_V)
	await _wait(3)
	if capture:
		await _capture("paint")
	_click(ui.save)
	_tap(KEY_ESCAPE)
	await _wait(3)
	ui.preset.item_selected.emit(1)
	_click(ui.load_build)
	await _wait(3)
	_check(editor.get_blueprint().to_dict() == painted.to_dict() and FreeLibrary.new().copy("slot_1").to_dict() == painted.to_dict(),
		"custom plan round-trips in the workshop and free library")
	_click(ui.undo)
	_check(editor.get_blueprint().finish == RobotBlueprint.STANDARD, "undo restores prior scheme with the plan")
	host.free()
	bout = SCENE.instantiate()
	bout.configure(edited.spec, edited.spec, true)
	root.add_child(bout)
	await _wait(15)
	var left := bout._skins[0].layout
	var right := bout._skins[1].layout
	_check(left._paint == right._paint and left._team != right._team and left._paint != left._team
		and bout.fighters[0].inertia == bout.fighters[1].inertia, "same custom paint, distinct team bands and identical physics in local play")
	if capture:
		await _capture("teams")
	bout.free()


func _pack(state: Dictionary) -> String:
	var body := JSON.stringify(state)
	return JSON.stringify({"body": body, "checksum": body.sha256_text()})


func _career() -> void:
	var team := CareerTeam.new()
	_check(team.create("Legacy Kite") and team.sign("jack") and team.buy_missing(), "start isolated career with real owned equipment")
	var data := team.state.duplicate(true)
	var draft := team.plan()
	data.teams.antweight.plan = _v1(draft)
	data.teams.antweight.stock[0].hp = 75
	for version in [1, CareerSave.VERSION]:
		data.version = version
		var raw := _pack(data)
		_check(CareerSave._replace(CareerSave.PATH, raw) and CareerSave._replace(CareerSave.MIRROR, raw), "stage old team with nested v1 plan")
		team.resume()
		_check(team.plan().to_dict() == draft.to_dict() and team.team().stock == data.teams.antweight.stock
			and team.state.cash == data.cash and team.state.deal == data.deal and CareerSave._read(CareerSave.PATH) == raw,
			"career %d reads blueprint v1 without wiping stock, contract or money, or rewriting on load" % version)
	var career: Career = load("res://career/career.tscn").instantiate()
	root.add_child(career)
	current_scene = career
	await _wait(4)
	_click(career.view.buttons.edit)
	await _wait(4)
	host = career.practice
	editor = host.workshop
	_tap(KEY_P)
	await _wait(4)
	_check(editor.ui.config.fields.sponsor.item_count == 2 and editor.brands == ["jack"], "career offers only the signed sponsor or no mark")
	_choose("sponsor", "jack")
	_choose("paint", "1ebe87")
	_tap(KEY_T)
	_choose("gear", "tall")
	_choose("tyre", "lug")
	var saved := editor.get_blueprint().to_dict()
	_click(editor.ui.back)
	await _wait(5)
	career.free()
	team.resume()
	_check(team.plan().to_dict() == saved and team.team().stock == data.teams.antweight.stock and team.state.cash == data.cash,
		"career saves choices without buying, healing or spending")
	var official := CareerGarage.build(team.team(), team.quote().serials, team.brands())
	_check(official.finish.sponsor == "jack" and official.parts[0].armor == 22.5 and official.top_speed > 9.9,
		"owned hardware and existing wear reach the official build with custom gearing")
	_check(CareerGarage.build(team.team(), team.quote().serials).finish.sponsor == "", "no badge without an active deal")
	var forged := team.plan()
	forged.finish.sponsor = "yard"
	_check(not team.save_plan(forged), "unsigned brand cannot be installed through a career transaction")
	var bad := team.state.duplicate(true)
	bad.teams.antweight.plan.tuning.p5.tyre = "fake"
	_check(CareerSave.decode(_pack(bad)).is_empty(), "checksummed malformed mechanical choice rejected")
	bad = team.state.duplicate(true)
	bad.teams.antweight.plan.finish.paint = []
	_check(CareerSave._replace(CareerSave.PATH, _pack(bad)), "stage damaged current primary")
	team.resume()
	_check(not team.store.warning.is_empty() and team.plan().to_dict() == saved, "malformed finish recovers from original mirror")
	var next := RobotBlueprint.starter("crusher", "antweight")
	_check(team.save_plan(next) and not team.quote().missing.is_empty() and not team.register(), "new motor, material and mechanism require actual inventory")
