class_name MainMenu
extends Node
## Route one active scene at a time. Never put a live scene into a save or
## reuse a damaged fighter for another round.
const MATCH := preload("res://combat/match.tscn")
const PRACTICE := preload("res://core/practice.tscn")
const Ink := preload("res://workshop/workshop_view.gd")

var desk: FreeDesk
var settings := FreeSettings.new()
var library: FreeLibrary
var series: FreeSeries
var bout: CombatMatch
var _exhibition := FreeSetup.new(false)
var _versus := FreeSetup.new(true)
var _setup: FreeSetup
var _selection := "flipper"
var _unrestricted := false
var _draft: RobotBlueprint
var _draft_slot := 0
var _draft_unrestricted := false


func _ready() -> void:
	_home()


func _unhandled_input(event: InputEvent) -> void:
	if not desk or not desk.back.is_valid() or not event.is_pressed() or event.is_echo():
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		desk.back.call()


func _close_page() -> void:
	if desk:
		desk.hide()
		desk.process_mode = PROCESS_MODE_DISABLED
		desk.queue_free()
		desk = null


func _page(section: String, back := Callable()) -> void:
	_close_page()
	desk = FreeDesk.new()
	add_child(desk)
	desk.build(section, back)


func _home(focus := "Library") -> void:
	series = null
	_page("Main menu")
	var actions := desk.column(426)
	desk.label(actions, "BUILD. DRIVE. FIGHT.", Ink.AMBER, 30)
	desk.note(actions, "Run a team in Career, or take a robot straight to the arena. Free bouts never cost parts or cash.")
	desk.space(actions)
	desk.action(actions, "Library", "  Robot library   /   Sandbox & practice", _library, true)
	desk.action(actions, "Exhibition", "  Exhibition   /   vs AI", _fixture.bind(_exhibition))
	desk.action(actions, "Local", "  Local versus   /   2 players", _fixture.bind(_versus))
	desk.action(actions, "Career", "  Career   /   Team management", open_mode.bind(preload("res://career/career.tscn"), "Career"))
	desk.action(actions, "Settings", "  Settings & controls", _settings)
	desk.action(actions, "Quit", "  Quit game", get_tree().quit)
	actions.get_node(focus).grab_focus()
	var hero := desk.column()
	desk.label(hero, "FEATURED BUILD     //     SPLIT SHIFT", Ink.MINT, 17)
	desk.model(hero, RobotAssembly.build(RobotBlueprint.starter("saw")))
	desk.label(hero, "01    Twin saw arm        /        02    Flame jet", Ink.TEXT, 19)


## Integration hook for an independently owned scene with an exit_requested signal.
func open_mode(scene: PackedScene, return_focus: String) -> void:
	var mode := scene.instantiate()
	_close_page()
	mode.connect("exit_requested", func() -> void:
		mode.queue_free()
		_home(return_focus)
	, CONNECT_ONE_SHOT)
	add_child(mode)


func _settings() -> void:
	_page("Settings & controls", _home.bind("Settings"))
	var options := desk.column(454)
	desk.label(options, "FREE PLAY    /    PRESENTATION", Ink.MINT, 18)
	desk.note(options, "Steady view holds the camera back and reduces movement and debris.")
	desk.option(options, "Camera", ["Camera   /   Follow", "Camera   /   Steady"], int(settings.steady),
		func(index: int):
			settings.steady = bool(index)
			_save_settings()
	).grab_focus()
	desk.option(options, "Audio", ["Impact sound   /   Off", "Impact sound   /   On"], int(settings.sound),
		func(index: int):
			settings.sound = bool(index)
			_save_settings()
	)
	desk.space(options)
	desk.note(options, "Applies to practice, exhibition and local versus. Press V during a fight to switch views for that bout.")
	var help := desk.column()
	desk.label(help, "DRIVE     /     TOOLS 1 + 2     /     BRAKE", Ink.AMBER)
	desk.label(help, "P1     WASD      ·      Space + E      ·      F")
	desk.label(help, "P2     Arrows     ·      Enter + K      ·      M")
	desk.label(help, "Pad   Stick or D-pad     ·      A + X      ·      B")
	desk.note(help, "Local play: use two pads or share a keyboard. A single pad belongs to P2. In solo play it drives P1.")
	desk.space(help)
	desk.label(help, "WORKSHOP    /    PRACTICE", Ink.MINT)
	desk.note(help, "On the deck, move with arrows or D-pad. Enter / A fits a part. Esc / B cancels. LB / RB jumps to the toolbar / deck. Y tests the build.")
	desk.note(help, "Practice only: R / Start resets and Tab / Back changes opponent control. Esc / Y leaves any fight or continues after the result.")


func _save_settings() -> void:
	desk.footer.text = "Free play settings saved." if settings.save() else "Could not save. Settings apply until you quit."


func _library() -> void:
	_page("Robot library", _home.bind("Library"))
	library = FreeLibrary.new()
	if not library.designs.has(_selection):
		_selection = "flipper"
	var preview := desk.column()
	desk.label(preview, "01    /    PRESETS & SAVED SLOTS", Ink.MINT)
	var options := desk.column(440)
	desk.label(options, "02    /    SANDBOX", Ink.AMBER)
	desk.note(options, "Every part unlocked. Unlimited funds. Save a design in one of five slots to use it in free play.")
	var weight := desk.option(options, "Weight", ["Mass   /   Division cap", "Mass   /   No cap"], int(_unrestricted),
		func(index: int): _unrestricted = bool(index))
	desk.note(options, "Overweight builds are for unrestricted practice only. Fit and power checks stay on.")
	desk.space(options)
	if _draft:
		desk.action(options, "Resume", "  Resume last workshop draft", _practice.bind(false, true))
	desk.action(options, "Edit", "  Open sandbox   ›", _practice.bind(false), true)
	desk.action(options, "Practice", "  Practice now   ›", _practice.bind(true))
	desk.picker(preview, library, "Design", _selection, true, RobotVisuals.DEFAULT_PAINT,
		func(id: String):
			_selection = id
			var heavy := id in library.over_cap
			weight.set_item_disabled(0, heavy)
			if heavy:
				weight.select(1)
				_unrestricted = true
	).grab_focus()
	desk.footer.text = "Practice:  R / Start   Reset      Tab / Back   AI or local      Esc / Y   Return to workshop"


func _practice(test: bool, resume := false) -> void:
	var host: Practice = PRACTICE.instantiate()
	var editor: Workshop = host.get_node("Workshop")
	var draft := _draft if resume else library.copy(_selection, _unrestricted)
	editor.unrestricted_sandbox = _draft_unrestricted if resume else _unrestricted
	editor.set_blueprint(draft)
	host.steady = settings.steady
	host.sound = settings.sound
	host.exit_requested.connect(_leave_editor.bind(host), CONNECT_ONE_SHOT)
	_close_page()
	add_child(host)
	var slot := _draft_slot if resume else library.slot_number(_selection)
	if slot == 0:
		for i in range(1, BlueprintStore.SLOT_COUNT + 1):
			if not library.designs.has("slot_%d" % i):
				slot = i
				break
	editor.ui.slot.select(maxi(0, slot - 1))
	if test:
		editor.test_current()


func _leave_editor(host: Practice) -> void:
	_draft = host.workshop.get_blueprint()
	_draft_slot = host.workshop.ui.slot.selected + 1
	_draft_unrestricted = host.workshop.unrestricted_sandbox
	host.queue_free()
	_library()


func _fixture(setup: FreeSetup) -> void:
	series = null
	_setup = setup
	library = FreeLibrary.new()
	_page("Local versus" if setup.local else "Exhibition", _home.bind("Local" if setup.local else "Exhibition"))
	setup.build(desk, library, _start)


func _start() -> void:
	series = _setup.fixture(library)
	_round()


func _round() -> void:
	_close_page()
	bout = MATCH.instantiate()
	series.begin(bout)
	_setup.configure(bout)
	bout.set_presentation(settings.steady, settings.sound)
	bout.exit_requested.connect(_leave_bout, CONNECT_ONE_SHOT)
	add_child(bout)


func _leave_bout() -> void:
	var completed := not bout.report.is_empty()
	series.pads = bout.controls.pads.duplicate()
	bout.queue_free()
	bout = null
	if not completed:
		_fixture(_setup)
		return
	_page("Local versus" if series.local else "Exhibition", _fixture.bind(_setup))
	var score := desk.column(416)
	desk.label(score, FreeSetup.FORMATS[_setup.format].to_upper(), Ink.MINT, 17)
	desk.label(score, series.title(), Ink.TEXT, 25)
	desk.label(score, "P1    %d   :   %d    %s" % [series.wins[0], series.wins[1], "P2" if series.local else "CPU"], Ink.AMBER, 38)
	desk.note(score, "Both machines restored. Draws award no wins.")
	desk.space(score)
	var next := "Rematch" if series.target == 1 else "New series"
	if not series.complete():
		next = "Next round"
	desk.action(score, "Next", "  %s   ›" % next, _round, true).grab_focus()
	desk.action(score, "Setup", "  Change setup", _fixture.bind(_setup))
	desk.action(score, "Menu", "  Main menu", _home.bind("Local" if series.local else "Exhibition"))
	for slot in 2:
		var entry := series.entries[slot]
		var panel := desk.column()
		var nameplate := desk.label(panel, entry.display_name, FightHud.TEAM[slot], 21)
		nameplate.tooltip_text = entry.display_name
		nameplate.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		desk.model(panel, RobotAssembly.build(entry), FightHud.TEAM[slot])
		desk.label(panel, "1   WIN" if series.wins[slot] == 1 else "%d   WINS" % series.wins[slot], Ink.TEXT, 16)
