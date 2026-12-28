class_name FreeSeries
extends RefCounted
## One immutable pair of entries per fixture. Only a fresh, completed bout
## can update the score. A draw ends a single game, never a race to N.
var entries: Array[RobotBlueprint]
var target: int
var local: bool
var wins: Array[int] = [0, 0]
var rounds := 0
var last_winner := -1
var _trade := false
var pads: Array[int] = []
var _awaiting_result := false


func _init(left: RobotBlueprint, right: RobotBlueprint, local_versus: bool, first_to: int) -> void:
	entries = [left.copy(), right.copy()]
	target = first_to
	local = local_versus


func complete() -> bool:
	return rounds > 0 and (target == 1 or wins.max() == target)


func begin(bout: CombatMatch) -> void:
	if complete():
		wins.fill(0)
		rounds = 0
	_awaiting_result = true
	bout.managed_round = true
	bout.configure(RobotAssembly.build(entries[0]), RobotAssembly.build(entries[1]), local)
	bout.previous_pads = pads.duplicate()
	bout.finished.connect(_finish, CONNECT_ONE_SHOT)


func _finish(report: Dictionary) -> void:
	if not _awaiting_result:
		return
	_awaiting_result = false
	rounds += 1
	last_winner = report.winner
	_trade = report.get("method") == "trade"
	if last_winner >= 0:
		wins[last_winner] += 1


func title() -> String:
	if last_winner < 0:
		return L10n.t("Draw   /   First blood trade") if _trade else L10n.t("Draw   /   Double knockout")
	var side := "P1" if last_winner == 0 else ("P2" if local else "CPU")
	if target > 1 and complete():
		return side + L10n.t(" wins the series")
	return L10n.t("%s wins round %d") % [side, rounds] if target > 1 else side + L10n.t(" wins")
