class_name CareerView
extends CareerWidgets

const NAV := {"home": "Team HQ", "sponsors": "Sponsors", "market": "Supply", "service": "Service",
	"calendar": "Calendar", "scout": "Scout & fight", "hangar": "Hangar", "debrief": "Debrief", "loan": "Loaner event",
	"events": "Invitation", "works": "Development", "slots": "Career slots"}
const ROWS := 8
var club: CareerTeam
var state: Dictionary
var team: Dictionary
var rules: Dictionary
var invoice: Dictionary
var body: VBoxContainer
var title: LineEdit
var index := 0
var page := "home"


func render(model: CareerTeam, screen: String, tab: int, notice: String, focus: String) -> void:
	club = model
	state = model.state
	page = screen
	index = tab
	var content := column(self, 12)
	content.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	content.offset_left = 22
	content.offset_right = -22
	content.offset_top = 16
	content.offset_bottom = -16
	if page == "slots":
		CareerOffice.slots(self, content)
		return
	if state.is_empty():
		_start(content, notice)
		return
	team = club.team()
	rules = CareerTour.CLASSES[state.division]
	invoice = club.quote()
	_header(content)
	var main := row(content, 18)
	main.size_flags_vertical = FILL
	var nav := column(main, 3)
	nav.custom_minimum_size.x = 202
	for key in NAV:
		var active: bool = key == page
		var caption: String = ("›   " if active else "    ") + NAV[key]
		var tab_button := button(nav, caption, "page", key)
		tab_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if active:
			tab_button.add_theme_stylebox_override("normal", box(Color("15423f"), MINT, 9))
			tab_button.add_theme_color_override("font_color", MINT)
	space(nav)
	button(nav, "‹   Main menu", "exit")
	body = column(main, 12)
	body.size_flags_horizontal = FILL
	match page:
		"home": _home()
		"sponsors": _sponsors()
		"market": _market()
		"service": _service()
		"calendar": _calendar()
		"scout": _scout()
		"hangar": _hangar()
		"debrief": _debrief()
		"loan": _loan()
		"events": _events()
		"works": CareerOffice.works(self)
	var foot := row(content, 16)
	if not club.store.warning.is_empty():
		label(foot, club.store.warning, BAD, 15, true).size_flags_horizontal = FILL
	else:
		label(foot, "AUTOSAVED" if notice == "" else notice, MINT, 15, true).size_flags_horizontal = FILL
	label(foot, "Arrows / D-pad   Move     ·     Enter / A   Select     ·     Esc / B   Back", MUTED, 15)
	var target: Button = buttons.get(focus, primary)
	if not target or target.disabled:
		target = buttons["page" + page]
	target.grab_focus()


func _start(content: VBoxContainer, notice: String) -> void:
	var header := row(content)
	logo(header)
	label(header, "SLOT %d   /   TEAM REGISTRATION" % club.store.slot, AMBER, 20)
	space(header)
	button(header, "Career slots", "page", "slots")
	button(header, "‹   Main menu", "exit")
	rule(content)
	var main := row(content, 18)
	main.size_flags_vertical = FILL
	var left := card(main, 1.25, 14)
	label(left, "01    /    ANTWEIGHT    ·    150 g", MINT)
	preview(left, RobotBlueprint.starter("flipper", "antweight"))
	label(left, "Kickstand    /    Jack flipper", TEXT, 23)
	label(left, "Your first plan. Buy the hardware in Supply or design a different robot.", MUTED, 16, true)
	var right := card(main, 1, 16)
	space(right)
	label(right, "Run your own team", TEXT, 32)
	if club.store.blocked:
		label(right, club.store.warning, BAD, 18, true)
		label(right, ProjectSettings.globalize_path(club.store.path) + "\n" + club.store.mirror, MUTED, 15, true)
		buttons.pageslots.grab_focus()
	else:
		label(right, "Start with $%d. Pick a sponsor, build a machine and drive it to the Wireworks Cup. Win six titles, from Antweight to the Heavyweight world crown." % CareerTeam.START, MUTED, 18, true)
		rule(right)
		label(right, "TEAM NAME", MINT, 15)
		title = LineEdit.new()
		title.placeholder_text = "Your team name"
		title.max_length = 22
		title.text = "Iron Union"
		title.custom_minimum_size.y = 50
		title.add_theme_font_size_override("font_size", 20)
		right.add_child(title)
		var create := button(right, "Register team   ›", "create", "", true, true)
		title.text_changed.connect(func(value: String): create.disabled = value.strip_edges().is_empty())
		title.text_submitted.connect(func(value: String):
			if not value.strip_edges().is_empty():
				action.emit("create", ""))
		label(right, "Autosave and backup   ·   Slot %d of %d" % [club.store.slot, CareerSave.SLOTS], MUTED)
		if notice != "" or club.store.warning != "":
			label(right, club.store.warning if club.store.warning else notice, BAD, 16, true)
		create.grab_focus()
	space(right)
	label(content, "Click the name to edit   ·   Arrows / D-pad to move   ·   Enter / A to select   ·   Esc / B to leave", MUTED, 15)


func _header(content: VBoxContainer) -> void:
	var header := row(content, 18)
	logo(header)
	label(header, "SLOT %d" % club.store.slot, AMBER, 22)
	nameplate(header, state.name, 25)
	label(header, "%s   /   S%02d" % [state.division.to_upper(), team.season], MUTED, 17)
	label(header, "REP   %d" % state.rep, TEXT, 18)
	label(header, "$%d" % state.cash, MINT, 26)
	rule(content)


func _heading(text: String, tag: String) -> void:
	var line := row(body)
	label(line, text, TEXT, 26)
	space(line)
	label(line, tag, MINT, 15)


func _two() -> HBoxContainer:
	var pair := row(body, 14)
	pair.size_flags_vertical = FILL
	return pair


func _record(id: String) -> String:
	return "%d W   %d L   %d D" % team.records[id]


func _route(root: Control, text: String, screen: String, highlight := false) -> void:
	button(root, text, "go", screen, true, highlight)


func _home() -> void:
	_heading(rules.circuit, _record(CareerTour.PLAYER))
	var pair := _two()
	var left := card(pair, 1.22)
	var draft := club.plan()
	var spec := BlueprintValidator.check(draft)
	label(left, "01    /    ACTIVE PLAN", MINT, 15)
	nameplate(left, draft.display_name)
	preview(left, draft)
	stat(left, "%d parts   ·   %s" % [draft.parts.size(), PartCatalog.weight_text(spec.mass_kg)], "$%d design" % spec.cost)
	label(left, "%s cap   /   %s" % [PartCatalog.weight_text(spec.cap_kg), rules.rules], MUTED, 15, true)
	button(left, "Workshop   /   Edit & test", "edit")
	var right := card(pair)
	label(right, "02    /    NEXT EVENT", MINT, 15)
	label(right, CareerTour.STAGES[team.step], TEXT, 27)
	if team.step != CareerTour.CLOSED:
		label(right, "vs   " + CareerTour.RIVALS[club.rival_id()].name, AMBER, 20)
		_readiness(right)
	else:
		_closed(right)
	space(right)
	rule(right)
	label(right, "03    /    SPONSORS", MINT, 15)
	for deal in CareerDeals.active(state):
		label(right, CareerDeals.progress(deal), TEXT, 16, true)
	if club.brands().is_empty():
		_route(right, "Review offers   ›", "sponsors")
	rule(right)
	label(right, "PIT NEWS", AMBER, 15)
	var news: String = state.last.get("news", "Sign for cash, then buy your plan. A loaner drive pays $400 even if you lose.")
	label(right, news, TEXT, 16, true)


func _closed(root: Control) -> void:
	label(root, "Titles: %d   ·   Keep your record and hardware." % team.cups, MUTED, 16, true)
	var next := CareerTour.next_class(state.division)
	if next in state.teams:
		button(root, "Enter " + next.capitalize(), "switch", next, true, true)
	button(root, "Start season %d" % (team.season + 1), "season", "", true, not next in state.teams)


func _readiness(root: Control, fight := false) -> void:
	if invoice.error != "":
		label(root, invoice.error, AMBER, 16, true)
		if CareerTour.entry_error(club.plan(), state.division) != "":
			button(root, "Fix plan   ›", "edit", "", true, true)
		elif invoice.parts_cost > 0:
			_route(root, "Open Supply   ›", "market", true)
		else:
			_route(root, "Open Service   ›", "service", true)
	else:
		var status := "Ready   /   All parts at 100%" if invoice.worn.is_empty() else "Ready   /   %d worn parts. Less armor." % invoice.worn.size()
		label(root, status, MINT, 16, true)
		if fight:
			button(root, "Register & fight   ›", "fight", "", true, true)
		else:
			_route(root, "Scout & fight   ›", "scout", true)


func _sponsors() -> void:
	_heading("Sponsors", "EXCLUSIVE   /   ONE TECHNICAL + ONE PUBLICITY DEAL")
	var summary := PackedStringArray()
	for deal in CareerDeals.active(state):
		var offer: Dictionary = CareerDeals.OFFERS[deal.id]
		summary.append("%s   ·   %d/%d targets   ·   %d/%d dates   ·   $%d per target" % [
			offer.name, deal.met, offer.target, deal.played, offer.term, CareerDeals.fee(deal.id, deal.get("performance", false))])
	if summary.is_empty():
		summary.append("Negotiate: take the advance or trade $60 now for $45 more each time you meet the target.")
	label(body, "       /       ".join(summary), AMBER, 16, true)
	var offers := CareerDeals.available(state)
	var line := _two()
	for id in offers.slice(index * 3, (index + 1) * 3):
		_offer(card(line, 1, 8), id)
	pager(body, index, offers.size(), 3)
	var marks := PackedStringArray()
	for id in state.badges:
		marks.append(SponsorBook.STAMPS[id])
	var honours := "   ·   Badges earned: " + " ".join(marks) if not marks.is_empty() else ""
	label(body, "Official dates only. Forfeits miss the target. Fail renewal: out for 2 dates." + honours, MUTED, 15, true)


func _offer(panel: Control, id: String) -> void:
	var offer: Dictionary = CareerDeals.OFFERS[id]
	var renewal := id in CareerDeals.renewals(state)
	var block := CareerDeals.obstacle(state, id)
	label(panel, CareerDeals.sector(id).to_upper() + "   /   " + offer.type, MINT, 15)
	label(panel, offer.name, TEXT, 23)
	rule(panel)
	label(panel, offer.goal, TEXT, 17, true)
	if offer.has("attacks"):
		label(panel, "Leave %.1f s between hits. Continuous contact counts once." % BoutScore.ATTACK_GAP, MUTED, 15, true)
	label(panel, "%d dates   ·   Hit %d targets to renew." % [offer.term, offer.target], MUTED, 16, true)
	space(panel)
	if block != "":
		label(panel, block, AMBER, 16, true)
		var fee: int = offer.fee
		for deal in CareerDeals.active(state):
			if deal.id == id:
				fee = CareerDeals.fee(id, deal.get("performance", false))
		button(panel, "$%d per target" % fee, "sign", id, false)
		return
	var replaced := CareerDeals.renewal_for(state, id)
	if not renewal and replaced != "":
		label(panel, "Replaces %s renewal." % CareerDeals.OFFERS[replaced].name, AMBER, 15, true)
	label(panel, "RENEW   /   Choose terms" if renewal else "SIGN   /   Choose terms", MINT, 15)
	button(panel, "$%d now   +   $%d / target" % [CareerDeals.signing(state, id), offer.fee], "sign", id)
	button(panel, "$%d now   +   $%d / target" % [CareerDeals.signing(state, id, true), CareerDeals.fee(id, true)],
		"performance" if renewal else "counter", id)


func _market() -> void:
	_heading("Supply", "%d OWNED   /   %d MISSING FROM PLAN" % [team.stock.size(), invoice.missing.size()])
	var top := row(body)
	for i in WorkshopView.GROUPS.size():
		var caption: String = WorkshopView.GROUPS.keys()[i]
		button(top, ("›   " if index == i else "") + caption, "index", str(i)).size_flags_horizontal = FILL
	var pair := _two()
	var rack := card(pair, 1.75, 6)
	var group: Array = WorkshopView.GROUPS.values()[index]
	for id in group:
		var part: Dictionary = PartCatalog.PARTS[id]
		var line := row(rack)
		var owned := CareerGarage.count(team.stock, id)
		var need: int = invoice.missing.count(id)
		nameplate(line, part.label, 16)
		label(line, "%d owned" % owned, MUTED, 15)
		label(line, "%d needed" % need, AMBER if need else MUTED, 15)
		var buy := button(line, "Buy   $%d" % part.cost, "buy", id, state.cash >= part.cost and owned < CareerGarage.MAX_PER_PART)
		buy.custom_minimum_size.x = 118
		buy.tooltip_text = "%d armor   /   %s" % [part.armor, part.function.capitalize()]
	var cart := card(pair)
	label(cart, "ACTIVE PLAN", MINT, 15)
	nameplate(cart, team.plan.display_name, 21)
	stat(cart, "Missing parts", "$%d" % invoice.parts_cost, AMBER)
	stat(cart, "Service quote", "$%d" % invoice.service)
	rule(cart)
	var error := CareerTour.entry_error(club.plan(), state.division)
	var affordable: bool = invoice.parts_cost <= state.cash
	if error != "":
		label(cart, error, BAD, 16, true)
		button(cart, "Edit plan   ›", "edit", "", true, true)
	elif invoice.parts_cost > 0:
		button(cart, "Buy missing   $%d" % invoice.parts_cost, "kit", "", affordable, true)
		if not affordable:
			label(cart, "Short $%d. Sign a sponsor or take a loaner drive." % (invoice.parts_cost - state.cash), AMBER, 16, true)
			_route(cart, "Loaner event   ›", "loan")
	else:
		_route(cart, "Scout & fight   ›" if invoice.error == "" else "Service   ›", "scout" if invoice.error == "" else "service", true)
	space(cart)
	label(cart, "Stock stays in this class. The best copy of each part fits automatically. Spares replace worn parts.", MUTED, 15, true)


func _service() -> void:
	_heading("Service", "%d ITEMS   /   BEST CONDITION AUTO-FITTED" % team.stock.size())
	var info := row(body)
	var tip := "Repair individual parts or restore the active plan."
	if state.development.staff == "mechanic":
		tip = "Mechanic active. Prices include 30% off."
	if state.cash < invoice.service:
		tip = "Short on cash? Finish a loaner event for $%d." % CareerTeam.LOAN_FEE
	label(info, "Wear reduces armor. Below 50% blocks entry.\n" + tip, MUTED, 16)
	space(info)
	button(info, "Service plan   $%d" % invoice.service, "repair_all", "", invoice.service > 0 and state.cash >= invoice.service, true)
	var rack := card(body, 1, 6)
	if team.stock.is_empty():
		label(rack, "No parts in this division. Buy hardware before entering a fight.", MUTED)
		_route(rack, "Open Supply   ›", "market", true)
		return
	var order := range(team.stock.size())
	order.sort_custom(func(a: int, b: int) -> bool:
		var diff: int = team.stock[a].hp - team.stock[b].hp
		return diff < 0 if diff else a < b)
	for serial in order.slice(index * ROWS, (index + 1) * ROWS):
		var item: Dictionary = team.stock[serial]
		var cost := CareerGarage.repair_cost(item, state.development.staff)
		var line := row(rack, 18)
		label(line, "#%03d" % (serial + 1), MUTED, 15)
		nameplate(line, PartCatalog.PARTS[item.part].label + ("   /   Sealed" if item.get("sealed", false) else ""), 16)
		var part: Variant = invoice.serials.find_key(serial)
		label(line, "Plan   /   " + part if part else "Spare", MUTED, 15).custom_minimum_size.x = 148
		label(line, "%d%%" % item.hp, BAD if item.hp < 50 else MINT).custom_minimum_size.x = 82
		button(line, "Repair   $%d" % cost if cost else "Full", "repair", str(serial), cost > 0 and cost <= state.cash).custom_minimum_size.x = 138
	space(rack)
	pager(rack, index, team.stock.size(), ROWS)


func _calendar() -> void:
	var ladder: bool = team.format == "ladder"
	_heading("Calendar   /   " + ("Ladder" if ladder else "League"), rules.circuit.to_upper())
	var pair := _two()
	var schedule := card(pair, 1, 15)
	label(schedule, "SEASON %02d    /    %s" % [team.season, FoundryArena.NAMES[rules.venue].to_upper()], MINT)
	for step in CareerTour.CLOSED:
		var id := CareerTour.opponent(state.division, team, step)
		var matchup: String = CareerTour.RIVALS[id].name if id else ("Second rival" if step == 4 else "Top rival")
		if ladder and step > 3 and id == "":
			matchup = "Top rival" if step == 4 else "Gatekeeper"
		var active: bool = team.step == step
		var line := row(schedule)
		label(line, ("›   " if active else "    ") + CareerTour.STAGES[step], AMBER if active else TEXT)
		space(line)
		if step > 0 and step <= team.league.size():
			label(line, ["W", "L", "D"][team.league[step - 1]], MINT)
		label(line, matchup, AMBER if active else MUTED)
	space(schedule)
	if team.step == CareerTour.CLOSED:
		_closed(schedule)
	else:
		label(schedule, "Win the qualifier to enter the league. Win both knockout rounds to take the title.", MUTED, 16, true)
		_route(schedule, "Scout & fight   ›", "scout", true)
	var board := card(pair, 1.15, 9)
	label(board, "STANDINGS    /    CAREER RECORD    /    PTS", MINT)
	for entry in CareerTour.table(state.division, team):
		var line := row(board)
		var player: bool = entry.id == CareerTour.PLAYER
		nameplate(line, state.name if player else CareerTour.RIVALS[entry.id].name, 17)
		label(line, _record(entry.id), AMBER if player else MUTED, 15)
		label(line, "%02d" % entry.points, AMBER if player else TEXT, 19)
	var gate: String = rules.roster.front()
	rule(board)
	stat(board, "Qualifier  /  " + CareerTour.RIVALS[gate].name, _record(gate))
	label(board, "OTHER RESULTS   /   Winner first", MINT, 15)
	for result in team.fixtures:
		var first := maxi(result.winner, 0)
		var vs := " drew with " if result.winner == -1 else " beat "
		label(board, CareerTour.RIVALS[result.pair[first]].name + vs + CareerTour.RIVALS[result.pair[1 - first]].name)
	if team.fixtures.is_empty():
		label(board, "After each league fixture, losing rivals refit.", MUTED, 16, true)
	space(board)
	label(board, "Win 3 pts   ·   Draw 1   ·   Loss 0", AMBER, 17)
	var cut := "Top three with a win advance. Beat the second rival, then the best rival."
	if ladder:
		cut = "Win two of three heats. Beat the top rival, then rematch the gatekeeper."
	label(board, cut + " Ties: entry order, your team first.", MUTED, 16, true)


func _scout() -> void:
	var venue: String = FoundryArena.NAMES[rules.venue]
	var hazards := PackedStringArray()
	if rules.get("rams", false):
		hazards.append("Gold rams launch")
	if rules.get("drums", false):
		hazards.append("Red drums slash sideways")
	_heading(CareerTour.STAGES[team.step], "OFFICIAL   /   3:00   /   " + venue.to_upper())
	if team.step == CareerTour.CLOSED:
		_closed(card(body))
		return
	var pair := _two()
	var left := card(pair)
	var rival: Dictionary = CareerTour.RIVALS[club.rival_id()]
	var rival_draft := club.rival_plan()
	var spec := RobotAssembly.build(rival_draft)
	var head := row(left)
	label(head, rival.name, TEXT, 26)
	space(head)
	var overall := club.rival_record()
	label(head, "All classes   /   %d W   %d L   %d D" % overall, MINT, 15)
	preview(left, rival_draft)
	stat(left, PartCatalog.weight_text(BlueprintValidator.check(rival_draft).mass_kg), "%.1f m/s" % spec.top_speed)
	var build: Dictionary = team.rivals[club.rival_id()]
	var style: String = ArenaDriver.Tactic.keys()[build.tactic]
	var loadout := PackedStringArray()
	for part in spec.parts:
		if part.weapon != "":
			var tool: String = PartCatalog.PARTS[part.definition].label
			if tool not in loadout:
				loadout.append(tool)
	label(left, style + "   /   " + " + ".join(loadout), AMBER, 16, true)
	_setup(left, build)
	if build.mark == 1:
		label(left, rival.scout, TEXT, 17, true)
	if not hazards.is_empty():
		label(left, "   ·   ".join(hazards), MINT, 15, true)
	var right := card(pair, 1, 12)
	label(right, "OFFICIAL ENTRY", MINT, 15)
	nameplate(right, team.plan.display_name, 23)
	label(right, "%s cap   /   %s" % [PartCatalog.weight_text(PartCatalog.CAPS_KG[state.division]), rules.rules], MUTED, 16, true)
	stat(right, "Win   /   Other finish", "$%d   /   $65" % (rules.purse + (350 if team.step == 5 else 0)))
	for deal in CareerDeals.active(state):
		var offer: Dictionary = CareerDeals.OFFERS[deal.id]
		if CareerDeals.equipped(offer, club.plan()):
			stat(right, offer.goal, "+$%d" % CareerDeals.fee(deal.id, deal.get("performance", false)), MINT)
		else:
			stat(right, offer.goal, "Not fitted   /   $0", AMBER)
	rule(right)
	label(right, "WASD  Drive   ·   Space / E  Tools   ·   F  Brake\nPad: stick to drive, A / X tools, B brakes.", MUTED, 15, true)
	space(right)
	label(right, "Esc / Y asks to forfeit. Closing the game forfeits too. No payout. Damage plus 10% wear, even if sealed.", AMBER, 16, true)
	_readiness(right, true)


func _setup(panel: Control, build: Dictionary) -> void:
	var setting := "Stock drives"
	if not build.plan.tuning.is_empty():
		var drive: Dictionary = build.plan.tuning.values().front()
		setting = "%d:1   ·   %s tyres" % [PartCatalog.GEARS[drive.gear].ratio, drive.tyre]
	var hardware := PackedStringArray()
	for part in build.plan.parts:
		var item: Dictionary = PartCatalog.PARTS[part.definition]
		if item.function == "drive" and item.label not in hardware:
			hardware.append(item.label)
	label(panel, "Mk %d   /   %s   ·   %s" % [build.mark, " + ".join(hardware), setting], MINT, 16, true)
	label(panel, "On repeats: " + RivalRead.TELLS[build.reply], MUTED, 16, true)


func _events() -> void:
	var event: Dictionary = TourBook.EVENTS[CareerTour.event_id(state.division, team)]
	_heading(event.name, "SEASON INVITATION   /   REP %d" % event.rep)
	var pair := _two()
	var id := CareerTour.guest(state.division, team)
	var build: Dictionary = team.rivals[id]
	var left := card(pair)
	label(left, "GUEST   /   " + CareerTour.RIVALS[id].name, MINT, 21)
	preview(left, RobotBlueprint.from_dict(build.plan))
	label(left, ArenaDriver.Tactic.keys()[build.tactic], AMBER)
	_setup(left, build)
	var right := card(pair)
	label(right, FoundryArena.NAMES[event.venue].to_upper() + "   /   OFFICIAL   ·   3:00", MINT, 16)
	label(right, event.rule + " Knockouts take priority. Judges decide at time.", TEXT, 18, true)
	stat(right, "Win   /   Other finish", "$%d   /   $65" % event.purse)
	rule(right)
	label(right, "One entry per division season. Uses your plan, wear, reputation and sponsor dates. No cup points. The guest will refit and change tactics.", MUTED, 16, true)
	space(right)
	if not team.invite.is_empty():
		label(right, "Complete   /   " + ["Victory", "Defeat", "Draw"][team.invite.winner], AMBER, 21)
		_route(right, "Back to calendar   ›", "calendar", true)
	elif not CareerTour.invited(state):
		label(right, "Earn %d more reputation in cup fights." % (event.rep - state.rep), AMBER, 17, true)
		_route(right, "Scout cup opponent   ›", "scout", true)
	elif invoice.error != "":
		_readiness(right)
	else:
		label(right, "Esc / Y asks to forfeit. Closing also forfeits: no pay, damage + 10% wear.", AMBER, 16, true)
		button(right, "Enter with " + team.plan.display_name, "invite", "", true, true).clip_text = true


func _hangar() -> void:
	var champion: bool = state.teams.has(CareerTour.WORLD) and state.teams[CareerTour.WORLD].cups > 0
	_heading("Hangar", "WORLD CHAMPION   /   HEAVYWEIGHT" if champion else "DIVISION MACHINES   /   TROPHIES")
	var rack := row(body, 5)
	var ids := CareerTour.CLASSES.keys()
	for id in ids:
		var cups: int = state.teams.get(id, {}).get("cups", 0)
		var stand := row(rack, 5)
		stand.size_flags_horizontal = FILL
		trophy(stand, cups > 0)
		var count := "1 title" if cups == 1 else "%d titles" % cups
		label(stand, "%s\n%s" % [id.capitalize(), count], AMBER if cups else MUTED, 14)
	var pair := _two()
	for id in ids.slice(index * 2, (index + 1) * 2):
		var panel := card(pair)
		var unlocked: bool = id in state.teams
		var draft := RobotBlueprint.from_dict(state.teams[id].plan) if unlocked else CareerTour.kit(CareerTour.CLASSES[id].kit, id)
		var head := row(panel)
		label(head, id.capitalize(), TEXT, 23)
		space(head)
		label(head, PartCatalog.weight_text(PartCatalog.CAPS_KG[id]), MINT)
		preview(panel, draft)
		nameplate(panel, draft.display_name, 20)
		label(panel, CareerTour.CLASSES[id].rules, MUTED, 16, true)
		if unlocked:
			var garage: Dictionary = state.teams[id]
			stat(panel, "Season %d   ·   %d parts" % [garage.season, garage.stock.size()], "Cups   /   %d" % garage.cups, AMBER)
			if id == state.division:
				button(panel, "Active   /   Workshop", "edit")
			else:
				button(panel, "Switch division   ›", "switch", id, true, true)
		else:
			label(panel, "Win the %s to unlock." % CareerTour.CLASSES[ids[ids.find(id) - 1]].circuit, AMBER, 16, true)
	label(body, "Plans and stock stay in their division. Cash, reputation and contracts travel with the team.", MUTED, 16, true)
	pager(body, index, ids.size(), 2)


func _debrief() -> void:
	var last: Dictionary = state.last
	if last.is_empty():
		_heading("Debrief", "NO RESULTS YET")
		var empty := card(body)
		label(empty, "After a bout, review prize money, targets and repair estimates here.", MUTED, 17, true)
		_route(empty, "Scout your first opponent   ›", "scout", true)
		return
	_heading(last.headline, last.fixture)
	var pair := _two()
	var left := card(pair)
	if last.get("world", false):
		var banner := row(left, 16)
		trophy(banner, true, 1.6)
		label(banner, "HEAVYWEIGHT\nSix divisions conquered", AMBER, 22, true).size_flags_horizontal = FILL
	label(left, "SETTLEMENT    /    ATTACKS   %d" % last.attacks, MINT, 15)
	stat(left, "Purse", "+$%d" % last.prize)
	stat(left, "Sponsor", "+$%d" % last.fee)
	if last.bonus:
		stat(left, "Promotion grant", "+$%d" % last.bonus)
	stat(left, "Total income", "+$%d" % (last.prize + last.fee + last.bonus), AMBER)
	stat(left, "Reputation", "%+d" % last.rep)
	rule(left)
	label(left, last.contract, MUTED, 16, true)
	space(left)
	label(left, last.news, TEXT, 18, true)
	if team.step == CareerTour.CLOSED:
		_route(left, "Choose division   ›", "hangar", true)
	else:
		_route(left, "Back to HQ   ›", "home", true)
	var right := card(pair, 1.18, 11)
	label(right, "POST-FIGHT CONDITION    /    ESTIMATE", MINT, 15)
	if last.wear.is_empty():
		label(right, "Loaner returned. Nothing to repair.", MUTED)
		return
	var total := 0
	for item in last.wear:
		total += item.cost
	for item in last.wear.slice(index * ROWS, (index + 1) * ROWS):
		var line := row(right)
		label(line, "#%03d" % (item.serial + 1), MUTED, 15)
		nameplate(line, PartCatalog.PARTS[item.part].label, 16)
		label(line, "%d → %d%%" % [item.before, item.hp], BAD if item.hp < 50 else TEXT).custom_minimum_size.x = 105
		label(line, "$%d" % item.cost, AMBER).custom_minimum_size.x = 54
	space(right)
	pager(right, index, last.wear.size(), ROWS)
	stat(right, "At the bell   /   Not charged", "$%d" % total)
	_route(right, "Service   /   " + state.division.capitalize() + "   ›", "service")


func _loan() -> void:
	_heading("Loaner event", "OPEN ENTRY   /   NO FEE")
	var pair := _two()
	var left := card(pair)
	label(left, "Guest drive   /   Kickstand", TEXT, 23)
	preview(left, RobotBlueprint.starter("flipper", "antweight"))
	var right := card(pair, 1, 16)
	label(right, "FOUNDRY   /   EXHIBITION", MINT)
	label(right, "+$%d on finish" % CareerTeam.LOAN_FEE, AMBER, 29)
	label(right, "Drive the house flipper against Zipline. Win, lose or draw, the promoter pays for a complete bout. Leave early and there’s no fee.", TEXT, 18, true)
	rule(right)
	label(right, "No entry cost, repairs or contract dates. Your official record stays intact. Repeat as needed.", MUTED, 17, true)
	space(right)
	label(right, "Drive forward and fire the flipper just as the wedge reaches your nose. Space / A to lift.", MUTED, 16, true)
	button(right, "Drive the loaner   ›", "exhibit", "", true, true)
