class_name RivalRead
extends RefCounted
## Per-bout memory. Read completed motion, never the other controller's request,
## ammunition, cooldowns, power or future aim. Two distinct passes or strokes
## buy one short, telegraphed change of line; feint or delay to punish it.
enum Reply { CUT_LEFT, CUT_RIGHT, GIVE_GROUND, BRACE }
const TELLS := ["cuts left · turn inside", "cuts right · turn inside",
	"backs off · chase", "braces · go wide"]
const WINDOW := 8.0
const WARNING := 0.24
const COMMIT := 1.35

var reply := Reply.CUT_LEFT
var cue := ""
var _pattern := ""
var _charges := 0.0
var _strokes := 0.0
var _outside := true
var _extended := false
var _rest := 0.0
var _age := INF


func observe(driver: Fighter, rival: Fighter, delta: float) -> void:
	_charges -= delta
	_strokes -= delta
	_age += delta
	_rest -= delta
	if _age >= COMMIT + WARNING:
		cue = ""
	else:
		cue = _pattern + L10n.t(TELLS[_response(driver)])
	var to_us := (driver.global_position - rival.global_position).slide(Vector3.UP)
	var gap := to_us.length()
	var line := to_us.normalized()
	var aimed := -rival.global_basis.z.dot(line) > 0.88 and rival.global_basis.y.y > 0.65
	var charge := _outside and gap < 4.4 and aimed and rival.linear_velocity.dot(line) > 2.5
	if gap > 5.4:
		_outside = true
	elif gap < 4.4:
		_outside = false
	var extended := false
	for tool in rival.condition.tools:
		if tool.intact() and (tool.stroke >= 0.35 or tool.spin >= 0.6 or (tool.data.weapon == "flame" and tool.firing)):
			extended = true
			break
	var stroke := extended and not _extended and aimed and gap < 6.0
	_extended = extended
	if _rest > 0.0 or not driver.mobile:
		return
	if (charge and _charges > 0.0) or (stroke and _strokes > 0.0):
		_pattern = (L10n.t("Rush read") if charge and _charges > 0.0 else L10n.t("Tool read")) + "  /  CPU "
		cue = _pattern + L10n.t(TELLS[_response(driver)])
		_charges = 0.0
		_strokes = 0.0
		_age = 0.0
		_rest = 3.0
		return
	if charge:
		_charges = WINDOW
	if stroke:
		_strokes = WINDOW


func _response(driver: Fighter) -> Reply:
	# Don't announce or execute a retreat over the lip.
	if reply == Reply.GIVE_GROUND and (absf(driver.position.x) > 4.6 or absf(driver.position.z) > 5.0):
		return Reply.BRACE
	return reply


func respond(command: CombatCommand, driver: Fighter) -> void:
	if _age < WARNING or _age >= WARNING + COMMIT or not driver.mobile:
		return
	# Commit for the first half, then let aim recover.
	if _response(driver) == Reply.BRACE:
		if _age < WARNING + 0.75:
			command.brake = true
			command.throttle = 0.0
	elif reply == Reply.GIVE_GROUND:
		if _age < WARNING + 0.6:
			command.brake = false
			command.throttle = -0.8
	else:
		var side := -1.0 if reply == Reply.CUT_LEFT else 1.0
		if _age < WARNING + 0.62:
			command.brake = false
			command.throttle = 0.65
			command.steering = side
		else:
			command.steering = clampf(command.steering - side * 0.45, -1.0, 1.0)
