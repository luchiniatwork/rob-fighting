class_name CareerOffice
extends RefCounted
## Secondary office pages. They request transactions through the scene host,
## never resume a slot or change inventory while building a preview.
const TEXT := CareerWidgets.TEXT
const AMBER := CareerWidgets.AMBER
const MINT := CareerWidgets.MINT
const MUTED := CareerWidgets.MUTED
const BAD := CareerWidgets.BAD
const PAGE := 6


static func slots(ui: CareerView, content: Control) -> void:
	var header := ui.row(content)
	ui.logo(header)
	ui.label(header, L10n.t("CAREER SLOTS"), AMBER, 22)
	ui.space(header)
	if not ui.state.is_empty():
		ui.button(header, L10n.t("‹   Back to HQ"), "page", "home")
	ui.button(header, L10n.t("‹   Main menu"), "exit")
	ui.rule(content)
	var line := ui.row(content, 16)
	line.size_flags_vertical = CareerWidgets.FILL
	for number in range(1, CareerSave.SLOTS + 1):
		var box := ui.card(line)
		var store := CareerSave.new(number)
		var data := store.read_team()
		ui.label(box, L10n.t("SLOT %d") % number, MINT, 16)
		if data.is_empty():
			ui.label(box, L10n.t("Protected") if store.blocked else L10n.t("New career"), TEXT, 25)
			if store.blocked:
				ui.label(box, store.warning, BAD, 17, true)
			else:
				ui.preview(box, CareerTour.kit("flipper", "antweight"))
				ui.label(box, L10n.t("Register a new team with $%d. Your other teams keep their own garages and records.") % CareerTeam.START, MUTED, 17, true)
			ui.space(box)
			ui.label(box, store.path + "\n" + store.mirror, MUTED, 15, true)
			ui.button(box, L10n.t("View recovery details") if store.blocked else L10n.t("Create a team   ›"), "slot", str(number))
		else:
			var team: Dictionary = data.teams[data.division]
			ui.nameplate(box, data.name, 25).size_flags_horizontal = Control.SIZE_FILL
			var draft := RobotBlueprint.from_dict(team.plan)
			if draft.finish.sponsor not in [data.deal.get("id", ""), data.partner.get("id", "")]:
				draft.finish.sponsor = ""
			ui.preview(box, draft)
			ui.stat(box, L10n.t(data.division.capitalize()), L10n.t("Season %d") % team.season)
			ui.stat(box, L10n.t("REP %d   ·   %d bouts") % [data.rep, data.bouts], "$%d" % data.cash, AMBER)
			if store.warning != "":
				ui.label(box, store.warning, AMBER, 15, true)
			var interrupted: bool = not data.pending.is_empty()
			if interrupted:
				ui.label(box, L10n.t("Interrupted entry. Resuming forfeits this bout with 10% wear and no pay."), BAD, 16, true)
			ui.button(box, L10n.t("Resume and forfeit") if interrupted else L10n.t("Resume   ›"), "slot", str(number))
	ui.label(content, L10n.t("Separate autosaves and backups   ·   Arrows / D-pad move   ·   %s select   ·   %s back") % [Bindings.hint("accept"), Bindings.hint("cancel")], MUTED, 15)
	ui.buttons["slot%d" % ui.club.store.slot].grab_focus()


static func works(ui: CareerView) -> void:
	var dev: Dictionary = ui.state.development
	var staff: String = {"": L10n.t("No staff"), "maker": L10n.t("Machinist"), "mechanic": L10n.t("Mechanic")}[dev.staff]
	ui._heading(L10n.t("Development"), L10n.t("TEAM-WIDE   /   ") + staff.to_upper())
	var tabs := ui.row(ui.body)
	ui.button(tabs, L10n.t("Research, facilities & staff"), "index", "0", true, ui.index == 0)
	ui.button(tabs, L10n.t("Manufacture & upgrade"), "index", "1", true, ui.index != 0)
	if ui.index != 0:
		_production(ui, dev)
		return
	var list := ui.card(ui.body, 1, 9)
	for id in CareerDevelopment.PROJECTS:
		var project: Dictionary = CareerDevelopment.PROJECTS[id]
		var row := ui.row(list)
		var status := CareerDevelopment.obstacle(dev, id)
		ui.label(row, L10n.t(project.name), TEXT, 16).custom_minimum_size.x = 215
		ui.label(row, L10n.t(project.effect), MUTED, 16, true).size_flags_horizontal = CareerWidgets.FILL
		var caption := status if status != "" else L10n.t("Fund   $%d") % project.cost
		var buy := ui.button(row, caption, "fund", id, status == "" and project.cost <= ui.state.cash)
		buy.custom_minimum_size.x = 185
	ui.space(list)
	ui.rule(list)
	ui.label(list, L10n.t("One staff post. Recruiting replaces your specialist. All costs are one-time. Reserve cash for parts or run a loaner event for $400."), AMBER, 16, true)


static func _production(ui: CareerView, dev: Dictionary) -> void:
	var pair := ui._two()
	var list := ui.card(pair, 1.25)
	var plan: Array = ui.team.plan.parts
	var ids := []
	for part in plan:
		if part.definition not in ids:
			ids.append(part.definition)
	var ready: bool = "patterns" in dev.projects
	var remaining := CareerDevelopment.remaining(dev) if ready else 0
	ui.label(list, L10n.t("PLAN PARTS   /   %d RUNS LEFT") % remaining, MINT)
	var start := (ui.index - 1) * PAGE
	for id in ids.slice(start, start + PAGE):
		var row := ui.row(list)
		var cost := CareerDevelopment.production_cost(dev, id)
		var count := CareerGarage.count(ui.team.stock, id)
		ui.nameplate(row, L10n.t(PartCatalog.PARTS[id].label), 16)
		ui.label(row, L10n.t("%d needed") % ui.invoice.missing.count(id), MUTED, 15)
		var ok: bool = remaining > 0 and count < CareerGarage.MAX_PER_PART and ui.state.cash >= cost
		ui.button(row, L10n.t("Make   $%d") % cost, "make", id, ok).custom_minimum_size.x = 132
	if ids.is_empty():
		ui.label(list, L10n.t("Design a plan in the workshop first."), MUTED)
	ui.space(list)
	if ids.size() > PAGE:
		var nav := ui.row(list)
		if start > 0:
			ui.button(nav, L10n.t("‹  Previous"), "index", str(ui.index - 1))
		ui.space(nav)
		if start + PAGE < ids.size():
			ui.button(nav, L10n.t("Next  ›"), "index", str(ui.index + 1))
	var right := ui.card(pair)
	ui.label(right, L10n.t("PRODUCTION"), MINT)
	var hint := L10n.t("Finish an official bout to refill runs across the team. Parts stay in this division.")
	if not ready:
		hint = L10n.t("Build a machine bay, then research tooling to make parts.")
	ui.label(right, hint, TEXT, 16, true)
	ui.rule(right)
	ui.label(right, L10n.t("SERVICE SEALS   /   $%d PER PART") % CareerDevelopment.SEAL_COST, MINT)
	ui.label(right, L10n.t("Upgrade fitted serials. Routine wear drops from 2% to 1%. Damage and forfeits still apply. Spares do not inherit seals."), MUTED, 16, true)
	var price := CareerDevelopment.upgrade_cost(ui.team, ui.invoice)
	var reason: String = ui.invoice.error
	if "seals" not in dev.projects:
		reason = L10n.t("Research seals first.")
	elif reason == "" and price == 0:
		reason = L10n.t("All fitted parts sealed.")
	elif reason == "" and price > ui.state.cash:
		reason = L10n.t("Short $%d. Try a loaner event.") % (price - ui.state.cash)
	ui.space(right)
	if reason:
		ui.label(right, reason, AMBER, 16, true)
	ui.button(right, L10n.t("Seal plan   $%d") % price, "upgrade", "", reason == "")
