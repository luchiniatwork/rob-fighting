class_name SetupPanel
extends VBoxContainer
## The workshop owns edits and undo. This panel only selects values.
signal changed(field: String, value: String, source: Control)
signal closed

const COATS := {"team": "Team colour", "9a52ec": "Iris", "f4c239": "Sunburst",
	"d63456": "Cherry", "1ebe87": "Jade", "e6edf2": "Pearl", "26354a": "Midnight"}
var fields: Dictionary[String, OptionButton] = {}
var custom := LineEdit.new()
var swatch := ColorRect.new()
var _engineering := VBoxContainer.new()
var _paint := VBoxContainer.new()
var _focus: Label
var _note: Label
var _title: Label
var drive_id := ""


func build(ui: WorkshopView) -> void:
	add_theme_constant_override("separation", 8)
	_title = ui._label(self, "", WorkshopView.MINT, 16)
	add_child(_engineering)
	_field(ui, _engineering, "outline", "Chassis outline")
	_field(ui, _engineering, "scope", "Apply to")
	_field(ui, _engineering, "gear", "Gear ratio")
	_field(ui, _engineering, "tyre", "Tyre")
	_focus = ui._label(_engineering, "", WorkshopView.TEXT, 14)
	_focus.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_paint)
	_field(ui, _paint, "paint", "Body paint")
	var row := ui._row(_paint)
	ui._label(row, "#", WorkshopView.MUTED)
	row.add_child(custom)
	custom.max_length = 6
	custom.placeholder_text = "RGB hex"
	custom.tooltip_text = "Six hex digits, e.g. 36a284"
	custom.size_flags_horizontal = SIZE_EXPAND_FILL
	custom.text_submitted.connect(func(value: String) -> void: changed.emit("paint", value.to_lower(), custom))
	var set_paint := ui._button(row, "Set")
	set_paint.pressed.connect(func() -> void: changed.emit("paint", custom.text.to_lower(), set_paint))
	row.add_child(swatch)
	swatch.custom_minimum_size.x = 30
	_field(ui, _paint, "livery", "Livery")
	_field(ui, _paint, "decal", "Core decal")
	_field(ui, _paint, "sponsor", "Sponsor badge")
	ui._space(self)
	_note = ui._label(self, "", WorkshopView.MUTED, 14)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ui._button(self, "‹  Parts   [Esc]").pressed.connect(closed.emit)
	hide()


func _field(ui: WorkshopView, box: VBoxContainer, field: String, label: String) -> void:
	ui._label(box, label, WorkshopView.MUTED, 14)
	var option := ui._option(box)
	option.tooltip_text = label
	option.item_selected.connect(func(index: int) -> void:
		changed.emit(field, option.get_item_metadata(index), option))
	fields[field] = option


func open(paint: bool, selected: String, draft: RobotBlueprint, brands: Array) -> void:
	var part := draft.part(selected)
	drive_id = selected if not part.is_empty() and PartCatalog.PARTS[part.definition].function == "drive" else ""
	_engineering.visible = not paint
	_paint.visible = paint
	_title.text = "01    /    FINISH" if paint else "01    /    SETUP"
	refresh(draft, brands)
	show()
	fields["paint" if paint else "outline"].grab_focus()


func _populate(field: String, choices: Dictionary, chosen: String) -> void:
	var option := fields[field]
	option.clear()
	for key in choices:
		option.add_item(choices[key])
		option.set_item_metadata(option.item_count - 1, key)
	option.select(choices.keys().find(chosen))


func refresh(draft: RobotBlueprint, brands: Array) -> void:
	if _paint.visible:
		var coats := COATS.duplicate()
		var finish := draft.finish
		if not coats.has(finish.paint):
			coats[finish.paint] = "Custom"
		_populate("paint", coats, finish.paint)
		custom.text = "" if finish.paint == "team" else finish.paint
		swatch.color = Color.from_string(custom.text, RobotVisuals.DEFAULT_PAINT) if custom.text else RobotVisuals.DEFAULT_PAINT
		var badges := {"": "None"}
		for id in brands:
			badges[id] = "%s   /   %s" % [SponsorBook.STAMPS[id], SponsorBook.OFFERS[id].name]
		_populate("sponsor", badges, finish.sponsor)
		_populate("livery", _labels(RobotBlueprint.LIVERIES), finish.livery)
		_populate("decal", _labels(RobotBlueprint.DECALS), finish.decal)
		_note.text = "Visual only. Team bands stay visible.\n" + ("Sign a deal to add a badge." if brands.is_empty() else "Badges do not grant contracts.")
		return
	_populate("outline", _labels(PartCatalog.OUTLINES.keys()), draft.outline)
	# A preset or slot load can reuse an instance ID for a non-drive part.
	var selected := draft.part(drive_id)
	if selected.is_empty() or PartCatalog.PARTS[selected.definition].function != "drive":
		drive_id = ""
	var drives := {"": "All drives"}
	var ratios := {}
	for gear in PartCatalog.GEARS:
		ratios[gear] = "%d : 1   /   %s" % [PartCatalog.GEARS[gear].ratio, gear.capitalize()]
	var tyres := {"stock": "Stock", "slick": "Slick · fast", "lug": "Lug · grip"}
	var gears := {}
	var treads := {}
	var thrust := 0.0
	var watts := 0
	for part in draft.parts:
		var def: Dictionary = PartCatalog.PARTS[part.definition]
		if def.function != "drive":
			continue
		drives[part.id] = "%s / %s" % [part.id, def.label]
		if drive_id == "" or part.id == drive_id:
			var settings: Dictionary = draft.tuning.get(part.id, {})
			gears[settings.get("gear", "stock")] = true
			treads[settings.get("tyre", "stock")] = true
			var motor := PartCatalog.motor(def, settings)
			thrust += motor.thrust
			watts += motor.watts
	_populate("scope", drives, drive_id)
	_populate("gear", ratios, gears.keys()[0] if gears.size() == 1 else "")
	_populate("tyre", tyres, treads.keys()[0] if treads.size() == 1 else "")
	for field in ["gear", "tyre"]:
		fields[field].disabled = drives.size() == 1
		if fields[field].selected < 0:
			fields[field].text = "No drives" if drives.size() == 1 else "Mixed"
	_focus.text = "\nRated: %.0f N  ·  %d W\nShort: more thrust.\nTall: more speed." % [thrust, watts]
	_note.text = "Choose motors in Drive. Fit 4–8 mm flanks in Armor or Panels. Road test compares handling and wall load."


func _labels(keys: Array) -> Dictionary:
	var labels := {}
	for key: String in keys:
		labels[key] = key.capitalize()
	return labels
