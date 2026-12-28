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
	actions.add_theme_constant_override("separation", 8)
	desk.label(actions, "BUILD. DRIVE. FIGHT.", Ink.AMBER, 30)
	desk.note(actions, "Run a team or head straight to the arena. Free bouts never cost parts or cash.")
	desk.space(actions)
	desk.action(actions, "Library", "  Robot library   /   Sandbox & practice", _library, true)
	desk.action(actions, "Exhibition", "  Exhibition   /   vs AI", _fixture.bind(_exhibition))
	desk.action(actions, "Local", "  Local versus   /   2 players", _fixture.bind(_versus))
	desk.action(actions, "Career", "  Career   /   Team management", open_mode.bind(preload("res://career/career.tscn"), "Career"))
	desk.action(actions, "School", "  Pit school   /   Learn to play", _school)
	desk.action(actions, "Settings", "  Settings & controls", _settings)
	desk.action(actions, "Quit", "  Quit game", get_tree().quit)
	actions.get_node(focus).grab_focus()
	var hero := desk.column()
	desk.label(hero, "FEATURED BUILD     //     SPLIT SHIFT", Ink.MINT, 17)
	desk.model(hero, RobotAssembly.build(RobotBlueprint.starter("saw")))
	desk.label(hero, "G1   Twin saw arm        /        G2   Flame jet", Ink.TEXT, 19)


## Integration hook for an independently owned scene with an exit_requested signal.
func open_mode(scene: PackedScene, return_focus: String) -> void:
	var mode := scene.instantiate()
	if mode is Career:
		mode.settings = settings
	_close_page()
	mode.connect("exit_requested", func() -> void:
		mode.queue_free()
		_home(return_focus)
	, CONNECT_ONE_SHOT)
	add_child(mode)


func _school(focus := "Drill") -> void:
	_page("Pit school", _home.bind("School"))
	var deck := desk.column(460)
	desk.label(deck, "01    /    LEARN THE FLIPPER", Ink.AMBER, 22)
	desk.note(deck, "Drive Kickstand into an idle target. Land a real hit with its front blade. Reset as often as you like. No cash or parts at risk.")
	desk.model(deck, RobotAssembly.build(RobotBlueprint.starter()), FighterSkin.COLORS[0])
	desk.action(deck, "Drill", "  Start driving lesson   ›", _drill, true)
	desk.action(deck, "Advanced", "  Advanced drills   /   Hazards & jaws   ›", _advanced)
	deck.get_node(focus).grab_focus()
	desk.action(deck, "Spar", "  Exhibition   /   Try a moving rival   ›", _fixture.bind(_exhibition))
	var tips := desk.column()
	desk.label(tips, "02    /    WIN A BOUT", Ink.MINT)
	desk.note(tips, "Disable or overturn your rival through the count to win by KO. Upside down? Fire your flipper to recover. At time, win two of three votes: break parts, attack first and often, or pin and push.")
	desk.label(tips, "03    /    BUILD IN THE WORKSHOP", Ink.MINT)
	desk.note(tips, "Start in Robot library. Pick a part and an empty cell. R turns it. Inspect a post or fork to fit tools in sockets. G changes trigger group. Watch mass and power. Test arena is free.")
	desk.note(tips, "Try Split Shift: hold Space / A to lower the saws. Add E / X for short bursts of flame. Protect the arm: losing it costs both saws.")
	desk.label(tips, "04    /    FUND YOUR TEAM", Ink.MINT)
	desk.note(tips, "In Career, sign Jack Works before buying the starter kit in Supply. Field a flipper for a bonus. Only one contract runs at a time.")
	desk.note(tips, "Debrief shows a repair estimate, not a charge. Service parts below 50% before entry. Short of cash? Finish a Loaner event for $400, even if you lose.")


func _advanced(focus := "pits") -> void:
	_page("Advanced drills", _school.bind("Advanced"))
	var lessons := desk.column(452)
	desk.label(lessons, "01    /    HAZARD CONTROL", Ink.AMBER, 20)
	desk.action(lessons, "pits", "  Pit push   /   Force a fall", _drill.bind("pits"))
	desk.action(lessons, "gates", "  Crossing   /   Beat the gates", _drill.bind("gates"))
	desk.space(lessons)
	desk.label(lessons, "02    /    TOOTH CONTACT", Ink.MINT, 20)
	desk.note(lessons, "Start within reach. Hold Space / A to close the jaws. Release to open them.")
	desk.action(lessons, "crusher", "  Crusher   /   Strike and release", _drill.bind("crusher"))
	desk.action(lessons, "clamp", "  Clamp   /   Maintain a grip", _drill.bind("clamp"))
	desk.action(lessons, "grappler", "  Grappler   /   Reel in the target", _drill.bind("grappler"))
	lessons.get_node(focus).grab_focus()
	var preview := desk.column()
	desk.label(preview, "ANVIL KITE    /    OVERHEAD CRUSHER", Ink.MINT)
	desk.model(preview, RobotAssembly.build(RobotBlueprint.starter("crusher")), FighterSkin.COLORS[0])
	desk.note(preview, "All drills use real hardware against an idle target. Watch the gold coaching line for progress. Reset at any time.")
	desk.footer.text = "WASD / stick   Drive     F / B   Brake     R / Start   Reset     Esc / Y   Return"


func _drill(kind := "flipper") -> void:
	_close_page()
	bout = MATCH.instantiate()
	bout.managed_round = true
	bout.lesson = DrivingLesson.new()
	bout.lesson.kind = kind
	bout.pits = kind == "pits"
	bout.gates = kind == "gates"
	var plan := kind if kind in RobotBlueprint.JAW_PLANS else "flipper"
	bout.configure(RobotAssembly.build(RobotBlueprint.starter(plan)), RobotAssembly.build(RobotBlueprint.starter("wedge")))
	settings.apply(bout)
	bout.exit_requested.connect(func():
		bout.queue_free()
		bout = null
		if kind == "flipper":
			_school()
		else:
			_advanced(kind)
	, CONNECT_ONE_SHOT)
	add_child(bout)


func _settings(focus := "Camera") -> void:
	_page("Settings & controls", _home.bind("Settings"))
	var options := desk.column(454)
	desk.label(options, "ALL MODES    /    PRESENTATION", Ink.MINT, 18)
	desk.note(options, "Steady view reduces zoom, debris and tool motion. It also removes impact recoil.")
	desk.option(options, "Camera", ["Camera   /   Follow", "Camera   /   Steady · reduced motion"], int(settings.steady),
		func(index: int):
			settings.steady = bool(index)
			_save_settings()
	)
	desk.option(options, "Audio", ["Sound   /   Off", "Sound   /   Quiet", "Sound   /   Full"], 0 if not settings.sound else (1 if settings.quiet else 2),
		func(index: int):
			settings.sound = index > 0
			settings.quiet = index == 1
			_save_settings()
	)
	desk.option(options, "Markers", ["Robot labels   /   Off", "Robot labels   /   P1, P2, CPU"], int(settings.markers),
		func(index: int):
			settings.markers = bool(index)
			_save_settings()
	)
	desk.option(options, "Graphics", ["Arena graphics   /   Low", "Arena graphics   /   High"], int(settings.high_quality),
		func(index: int):
			settings.high_quality = bool(index)
			_save_settings()
	)
	desk.action(options, "Mix", "  Sound mix   /   Four volumes   ›", _sound_mix)
	options.get_node(focus).grab_focus()
	desk.note(options, "High adds reflections, glow and spectators. Low is faster.")
	desk.space(options)
	desk.note(options, "Career, Free Mode and practice share these settings. V switches cameras for one bout.")
	var help := desk.column()
	desk.label(help, "DRIVE     /     TOOLS 1 + 2     /     BRAKE", Ink.AMBER)
	desk.label(help, "P1     WASD      ·      Space + E      ·      F")
	desk.label(help, "P2     Arrows     ·      Enter + K      ·      M")
	desk.label(help, "Pad   Stick or D-pad     ·      A + X      ·      B")
	desk.note(help, "Local play: use two pads or share a keyboard. A single pad belongs to P2. In solo play it drives P1.")
	desk.space(help)
	desk.label(help, "WORKSHOP    /    PRACTICE", Ink.MINT)
	desk.note(help, "On the deck, move with arrows or D-pad. Enter / A fits a part. Esc / B cancels. LB / RB jumps to the toolbar / deck. Y tests in sandbox or saves in Career.")
	desk.note(help, "Practice only: R / Start resets and Tab / Back changes opponent control. Esc / Y exits or continues after the result. Confirm to forfeit an official bout.")


func _sound_mix() -> void:
	_page("Sound mix", _settings.bind("Mix"))
	var options := desk.column(454)
	desk.label(options, "ALL MODES    /    VOLUME", Ink.MINT, 18)
	for channel: String in FreeSettings.CHANNELS:
		var choices: Array[String] = []
		for step in 11:
			var value := "Off" if step == 0 else "%d%%" % (step * 10)
			choices.append(channel.capitalize() + "   /   " + value)
		desk.option(options, channel.capitalize(), choices, int(settings.mix[channel]) / 10,
			func(index: int):
				settings.mix[channel] = index * 10
				_save_settings()
		)
	options.get_node("Effects").grab_focus()
	var master := "Off" if not settings.sound else ("Quiet" if settings.quiet else "Full")
	desk.note(options, "Sound: %s. Change it in Settings & controls. Quiet lowers every channel. Off mutes all four without changing the mix." % master)
	var help := desk.column()
	desk.label(help, "EFFECTS", Ink.AMBER)
	desk.note(help, "Drives, weapons, moving gates and hits follow the action. Listen for a pulsing buzz when a motor stalls and a shower of rattling metal when a part breaks.")
	desk.label(help, "AMBIENCE", Ink.MINT)
	desk.note(help, "Workshop machinery and the arena crowd. The stands react to big hits and the result.")
	desk.label(help, "SPEECH", Ink.MINT)
	desk.note(help, "The arena announcer calls the start and finish.")
	desk.label(help, "MUSIC", Ink.MINT)
	desk.note(help, "The rhythm picks up during close fights and the last seconds on the clock.")


func _save_settings() -> void:
	desk.footer.text = "Settings saved for all modes." if settings.save() else "Could not save. Settings apply until you quit."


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
	host.settings = settings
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
	settings.apply(bout)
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
