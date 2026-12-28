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
	L10n.use(settings.language)
	Bindings.activate(settings.bindings)
	if settings.has_display:
		FreeSettings.display(get_window(), settings.resolution, settings.fullscreen)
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
	_page(L10n.t("Main menu"))
	var actions := desk.column(426)
	actions.add_theme_constant_override("separation", 8)
	desk.label(actions, L10n.t("BUILD. DRIVE. FIGHT."), Ink.AMBER, 30)
	desk.note(actions, L10n.t("Run a team or head straight to the arena. Free bouts never cost parts or cash."))
	desk.space(actions)
	desk.action(actions, "Library", L10n.t("  Robot library   /   Sandbox & practice"), _library, true)
	desk.action(actions, "Exhibition", L10n.t("  Exhibition   /   vs AI"), _fixture.bind(_exhibition))
	desk.action(actions, "Local", L10n.t("  Local versus   /   2 players"), _fixture.bind(_versus))
	desk.action(actions, "Career", L10n.t("  Career   /   Team management"), open_mode.bind(preload("res://career/career.tscn"), "Career"))
	desk.action(actions, "School", L10n.t("  Pit school   /   Learn to play"), _school)
	desk.action(actions, "Settings", L10n.t("  Settings & controls"), _settings)
	desk.action(actions, "Quit", L10n.t("  Quit game"), get_tree().quit)
	actions.get_node(focus).grab_focus()
	var hero := desk.column()
	desk.label(hero, L10n.t("FEATURED BUILD     //     SPLIT SHIFT"), Ink.MINT, 17)
	desk.model(hero, RobotAssembly.build(RobotBlueprint.starter("saw")))
	desk.label(hero, L10n.t("G1   Twin saw arm        /        G2   Flame jet"), Ink.TEXT, 19)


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
	_page(L10n.t("Pit school"), _home.bind("School"))
	var deck := desk.column(460)
	desk.label(deck, L10n.t("01    /    LEARN THE FLIPPER"), Ink.AMBER, 22)
	desk.note(deck, L10n.t("Drive Kickstand into an idle target. Land a real hit with its front blade. Reset as often as you like. No cash or parts at risk."))
	desk.model(deck, RobotAssembly.build(RobotBlueprint.starter()), FighterSkin.COLORS[0])
	desk.action(deck, "Drill", L10n.t("  Start driving lesson   ›"), _drill, true)
	desk.action(deck, "Advanced", L10n.t("  Advanced drills   /   Hazards & jaws   ›"), _advanced)
	deck.get_node(focus).grab_focus()
	desk.action(deck, "Spar", L10n.t("  Exhibition   /   Try a moving rival   ›"), _fixture.bind(_exhibition))
	var tips := desk.column()
	desk.label(tips, L10n.t("02    /    WIN A BOUT"), Ink.MINT)
	desk.note(tips, L10n.t("Disable or overturn your rival through the count to win by KO. Upside down? Fire your flipper to recover. At time, win two of three votes: break parts, attack first and often, or pin and push."))
	desk.label(tips, L10n.t("03    /    BUILD IN THE WORKSHOP"), Ink.MINT)
	desk.note(tips, L10n.t("Start in Robot library. Pick a part and an empty cell. %s turns it. Inspect a post or fork to fit tools. %s changes trigger. Check mass and power.") % [Bindings.hint("rotate"), Bindings.hint("group")])
	desk.note(tips, L10n.t("Try Split Shift: hold %s to lower the saws. Add %s for short bursts of flame. Protect the arm: losing it costs both saws.") % [Bindings.hint("p1_primary"), Bindings.hint("p1_secondary")])
	desk.label(tips, L10n.t("04    /    FUND YOUR TEAM"), Ink.MINT)
	desk.note(tips, L10n.t("In Career, sign Jack Works before buying the starter kit in Supply. Field a flipper for a bonus. Take one contract per category."))
	desk.note(tips, L10n.t("Debrief shows a repair estimate, not a charge. Service parts below 50% before entry. Short of cash? Finish a Loaner event for $400, even if you lose."))


func _advanced(focus := "pits") -> void:
	_page(L10n.t("Advanced drills"), _school.bind("Advanced"))
	var lessons := desk.column(452)
	desk.label(lessons, L10n.t("01    /    HAZARD CONTROL"), Ink.AMBER, 20)
	desk.action(lessons, "pits", L10n.t("  Pit push   /   Force a fall"), _drill.bind("pits"))
	desk.action(lessons, "gates", L10n.t("  Crossing   /   Beat the gates"), _drill.bind("gates"))
	desk.space(lessons)
	desk.label(lessons, L10n.t("02    /    TOOTH CONTACT"), Ink.MINT, 20)
	desk.note(lessons, L10n.t("Start within reach. Hold %s to close the jaws. Release to open them.") % [Bindings.hint("p1_primary")])
	desk.action(lessons, "crusher", L10n.t("  Crusher   /   Strike and release"), _drill.bind("crusher"))
	desk.action(lessons, "clamp", L10n.t("  Clamp   /   Maintain a grip"), _drill.bind("clamp"))
	desk.action(lessons, "grappler", L10n.t("  Grappler   /   Reel in the target"), _drill.bind("grappler"))
	lessons.get_node(focus).grab_focus()
	var preview := desk.column()
	desk.label(preview, L10n.t("ANVIL KITE    /    OVERHEAD CRUSHER"), Ink.MINT)
	desk.model(preview, RobotAssembly.build(RobotBlueprint.starter("crusher")), FighterSkin.COLORS[0])
	desk.note(preview, L10n.t("All drills use real hardware against an idle target. Watch the gold coaching line for progress. Reset at any time."))
	desk.footer.text = L10n.t("%s / stick   Drive     %s   Brake     %s   Reset     %s   Return") % [Bindings.drive(0), Bindings.hint("p1_brake"), Bindings.hint("restart"), Bindings.hint("leave")]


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
	_page(L10n.t("Settings & controls"), _home.bind("Settings"))
	var options := desk.column(454)
	desk.label(options, L10n.t("ALL MODES    /    PRESENTATION"), Ink.MINT, 18)
	desk.note(options, L10n.t("Steady view reduces zoom, debris and tool motion. It also removes impact recoil."))
	desk.option(options, "Camera", [L10n.t("Camera   /   Follow"), L10n.t("Camera   /   Steady · reduced motion")], int(settings.steady),
		func(index: int):
			settings.steady = bool(index)
			_save_settings()
	)
	desk.option(options, "Audio", [L10n.t("Sound   /   Off"), L10n.t("Sound   /   Quiet"), L10n.t("Sound   /   Full")], 0 if not settings.sound else (1 if settings.quiet else 2),
		func(index: int):
			settings.sound = index > 0
			settings.quiet = index == 1
			_save_settings()
	)
	desk.option(options, "Markers", [L10n.t("Robot labels   /   Off"), L10n.t("Robot labels   /   P1, P2, CPU")], int(settings.markers),
		func(index: int):
			settings.markers = bool(index)
			_save_settings()
	)
	desk.option(options, "Graphics", [L10n.t("Arena graphics   /   Low"), L10n.t("Arena graphics   /   High")], int(settings.high_quality),
		func(index: int):
			settings.high_quality = bool(index)
			_save_settings()
	)
	desk.action(options, "Mix", L10n.t("  Sound mix   /   Four volumes   ›"), _sound_mix)
	desk.action(options, "Bindings", L10n.t("  Remap controls   ›"), _controls)
	desk.action(options, "Display", L10n.t("  Display & language   ›"), _display)
	options.get_node(focus).grab_focus()
	var help := desk.column()
	desk.label(help, L10n.t("DRIVE     /     TOOLS 1 + 2     /     BRAKE"), Ink.AMBER)
	for slot in 2:
		var prefix := "p%d_" % (slot + 1)
		desk.note(help, "P%d    %s    ·    %s + %s    ·    %s" % [slot + 1, Bindings.drive(slot),
			Bindings.hint(prefix + "primary"), Bindings.hint(prefix + "secondary"), Bindings.hint(prefix + "brake")])
	desk.note(help, L10n.t("Local play: use two pads or share a keyboard. A single pad belongs to P2. In solo play it drives P1."))
	desk.label(help, L10n.t("WORKSHOP    /    PRACTICE"), Ink.MINT)
	desk.note(help, L10n.t("Arrows / D-pad move. %s fits a part. %s cancels. %s / %s focus toolbar / deck. %s tests or saves a career plan.") % [Bindings.hint("accept"), Bindings.hint("cancel"), Bindings.hint("toolbar"), Bindings.hint("deck"), Bindings.hint("quick")])
	desk.note(help, L10n.t("Practice: %s resets, %s switches opponents. %s changes camera. %s exits, pauses or continues.") % [Bindings.hint("restart"), Bindings.hint("mode"), Bindings.hint("camera"), Bindings.hint("leave")])
	desk.note(help, L10n.t("High adds reflections, glow and spectators. Low is faster."))


func _controls() -> void:
	_close_page()
	var panel := ControlDesk.new()
	desk = panel
	add_child(panel)
	panel.open(settings, _settings.bind("Bindings"))


func _display(focus := "Language") -> void:
	_page(L10n.t("Display & language"), _settings.bind("Display"))
	var options := desk.column(470)
	desk.label(options, L10n.t("ALL MODES    /    DESKTOP"), Ink.MINT)
	desk.option(options, "Language", ["Language   /   English", "Idioma   /   Español"], L10n.LANGUAGES.find(settings.language),
		func(index: int):
			settings.language = L10n.LANGUAGES[index]
			L10n.use(settings.language)
			_display()
			_save_settings()
	)
	var sizes: Array[String] = []
	for size: Vector2i in FreeSettings.SIZES:
		sizes.append(L10n.t("Window   /   %s") % FreeSettings.size_id(size))
	var resolution := desk.option(options, "Resolution", sizes, FreeSettings.SIZES.find(settings.resolution), func(_index: int): pass)
	var mode := desk.option(options, "Mode", [L10n.t("Windowed"), L10n.t("Fullscreen")], int(settings.fullscreen),
		func(index: int): resolution.disabled = bool(index))
	resolution.disabled = settings.fullscreen
	desk.action(options, "Apply", L10n.t("  Apply display"), func():
		_confirm_display(FreeSettings.SIZES[resolution.selected], bool(mode.selected))
	, true)
	options.get_node(focus).grab_focus()
	var help := desk.column()
	desk.label(help, L10n.t("DISPLAY"), Ink.AMBER)
	desk.note(help, L10n.t("Fullscreen uses the monitor resolution. Window size is limited to the available desktop."))
	desk.note(help, L10n.t("Confirm within 12 seconds or the previous display will return."))


func _confirm_display(size: Vector2i, full: bool) -> void:
	# A manual resize or launch flag can differ from the last saved preset.
	var window := get_window()
	var previous_mode := window.mode
	var previous_rect := Rect2i(window.position, window.size)
	var revert := func():
		if DisplayServer.get_name() != "headless":
			window.mode = previous_mode
			if previous_mode == Window.MODE_WINDOWED:
				window.size = previous_rect.size
				window.position = previous_rect.position
		_display("Apply")
	_page(L10n.t("Display"), revert)
	var options := desk.column()
	desk.label(options, L10n.t("Keep this display?"), Ink.AMBER, 24)
	desk.note(options, L10n.t("Confirm within 12 seconds or the previous display will return."))
	desk.action(options, "Keep", L10n.t("  Keep"), func():
		settings.resolution = size
		settings.fullscreen = full
		_display("Apply")
		_save_settings()
	).grab_focus()
	desk.action(options, "Revert", L10n.t("  Revert"), revert)
	var deadline := Timer.new()
	deadline.one_shot = true
	desk.add_child(deadline)
	deadline.timeout.connect(revert)
	deadline.start(12.0)
	FreeSettings.display(window, size, full)


func _sound_mix() -> void:
	_page(L10n.t("Sound mix"), _settings.bind("Mix"))
	var options := desk.column(454)
	desk.label(options, L10n.t("ALL MODES    /    VOLUME"), Ink.MINT, 18)
	for channel: String in FreeSettings.CHANNELS:
		var choices: Array[String] = []
		for step in 11:
			var value := L10n.t("Off") if step == 0 else "%d%%" % (step * 10)
			choices.append(L10n.t(channel.capitalize()) + "   /   " + value)
		desk.option(options, channel.capitalize(), choices, int(settings.mix[channel]) / 10,
			func(index: int):
				settings.mix[channel] = index * 10
				_save_settings()
		)
	options.get_node("Effects").grab_focus()
	var master := L10n.t("Off") if not settings.sound else (L10n.t("Quiet") if settings.quiet else L10n.t("Full"))
	desk.note(options, L10n.t("Sound: %s. Change it in Settings & controls. Quiet lowers every channel. Off mutes all four without changing the mix.") % master)
	var help := desk.column()
	desk.label(help, L10n.t("EFFECTS"), Ink.AMBER)
	desk.note(help, L10n.t("Drives, weapons, moving gates and hits follow the action. Listen for a pulsing buzz when a motor stalls and a shower of rattling metal when a part breaks."))
	desk.label(help, L10n.t("AMBIENCE"), Ink.MINT)
	desk.note(help, L10n.t("Workshop machinery and the arena crowd. The stands react to big hits and the result."))
	desk.label(help, L10n.t("SPEECH"), Ink.MINT)
	desk.note(help, L10n.t("The arena announcer calls the start and finish."))
	desk.label(help, L10n.t("MUSIC"), Ink.MINT)
	desk.note(help, L10n.t("The rhythm picks up during close fights and the last seconds on the clock."))


func _save_settings() -> void:
	desk.footer.text = L10n.t("Settings saved for all modes.") if settings.save() else L10n.t("Could not save. Settings apply until you quit.")


func _library() -> void:
	_page(L10n.t("Robot library"), _home.bind("Library"))
	library = FreeLibrary.new()
	if not library.designs.has(_selection):
		_selection = "flipper"
	var preview := desk.column()
	desk.label(preview, L10n.t("01    /    PRESETS & SAVED SLOTS"), Ink.MINT)
	var options := desk.column(440)
	desk.label(options, L10n.t("02    /    SANDBOX"), Ink.AMBER)
	desk.note(options, L10n.t("Every part unlocked. Unlimited funds. Save a design in one of five slots to use it in free play."))
	var weight := desk.option(options, "Weight", [L10n.t("Mass   /   Division cap"), L10n.t("Mass   /   No cap")], int(_unrestricted),
		func(index: int): _unrestricted = bool(index))
	desk.note(options, L10n.t("Overweight builds are for unrestricted practice only. Fit and power checks stay on."))
	desk.space(options)
	if _draft:
		desk.action(options, "Resume", L10n.t("  Resume last workshop draft"), _practice.bind(false, true))
	desk.action(options, "Edit", L10n.t("  Open sandbox   ›"), _practice.bind(false), true)
	desk.action(options, "Practice", L10n.t("  Practice now   ›"), _practice.bind(true))
	desk.picker(preview, library, "Design", _selection, true, RobotVisuals.DEFAULT_PAINT,
		func(id: String):
			_selection = id
			var heavy := id in library.over_cap
			weight.set_item_disabled(0, heavy)
			if heavy:
				weight.select(1)
				_unrestricted = true
	).grab_focus()
	desk.footer.text = L10n.t("Practice:  %s   Reset      %s   AI or local      %s   Return to workshop") % [Bindings.hint("restart"), Bindings.hint("mode"), Bindings.hint("leave")]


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
	_page(L10n.t("Local versus") if setup.local else L10n.t("Exhibition"), _home.bind("Local" if setup.local else "Exhibition"))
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
	_page(L10n.t("Local versus") if series.local else L10n.t("Exhibition"), _fixture.bind(_setup))
	var score := desk.column(416)
	desk.label(score, L10n.t(FreeSetup.FORMATS[_setup.format]).to_upper(), Ink.MINT, 17)
	desk.label(score, series.title(), Ink.TEXT, 25)
	desk.label(score, "P1    %d   :   %d    %s" % [series.wins[0], series.wins[1], "P2" if series.local else "CPU"], Ink.AMBER, 38)
	desk.note(score, L10n.t("Both machines restored. Draws award no wins."))
	desk.space(score)
	var next := L10n.t("Rematch") if series.target == 1 else L10n.t("New series")
	if not series.complete():
		next = L10n.t("Next round")
	desk.action(score, "Next", "  %s   ›" % next, _round, true).grab_focus()
	desk.action(score, "Setup", L10n.t("  Change setup"), _fixture.bind(_setup))
	desk.action(score, "Menu", L10n.t("  Main menu"), _home.bind("Local" if series.local else "Exhibition"))
	for slot in 2:
		var entry := series.entries[slot]
		var panel := desk.column()
		var nameplate := desk.label(panel, entry.display_name, FightHud.TEAM[slot], 21)
		nameplate.tooltip_text = entry.display_name
		nameplate.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		desk.model(panel, RobotAssembly.build(entry), FightHud.TEAM[slot])
		desk.label(panel, L10n.t("1   WIN") if series.wins[slot] == 1 else L10n.t("%d   WINS") % series.wins[slot], Ink.TEXT, 16)
