extends SceneTree
## Run with --headless --fixed-fps 60 for uncapped simulation throughput.
## For real display throughput omit both switches. Do not use in CI as an FPS gate.
const MATCH := preload("res://combat/match.tscn")
const PAIRS := [["flipper", "wedge"], ["saw", "hammer"], ["lifter", "saw"]]
var rendered := DisplayServer.get_name() != "headless"
var hits := 0
var high := "--high" in OS.get_cmdline_user_args()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if rendered and "--fixed-fps" in OS.get_cmdline_args():
		push_error("Remove --fixed-fps for the rendered benchmark")
		quit(1)
		return
	print(OS.get_processor_name(), " / ", RenderingServer.get_video_adapter_name(), " / ", root.size,
		" / ", DisplayServer.get_name(), " / physics Hz ", Engine.physics_ticks_per_second, " / High" if high else " / Low")
	for i in PAIRS.size():
		var bout: CombatMatch = MATCH.instantiate()
		var pair: Array = PAIRS[i]
		bout.configure(RobotAssembly.build(RobotBlueprint.starter(pair[0])),
			RobotAssembly.build(RobotBlueprint.starter(pair[1])))
		bout.set_presentation(false, true, 0.0, true, high)
		bout.venue = i
		bout.drums = i == 2
		bout.hazards = i != 0
		bout.impact.connect(func(_slot, _hit, _result): hits += 1)
		root.add_child(bout)
		for frame in 8:
			await process_frame
		hits = 0
		for key in [KEY_W, KEY_SPACE, KEY_E]:
			var event := InputEventKey.new()
			event.keycode = key
			event.pressed = true
			root.push_input(event, true)
		var ticks := Engine.get_physics_frames()
		var frames := Engine.get_frames_drawn()
		var start := Time.get_ticks_usec()
		var prev := start
		var intervals: Array[int] = []
		while Engine.get_physics_frames() - ticks < 360:
			await process_frame
			var now := Time.get_ticks_usec()
			intervals.append(now - prev)
			prev = now
		var wall := (prev - start) / 1000000.0
		var steps := Engine.get_physics_frames() - ticks
		var samples := Engine.get_frames_drawn() - frames if rendered else steps
		if samples == 0 or hits == 0:
			push_error("No frames or contact samples in " + FoundryArena.NAMES[i])
			quit(1)
			return
		intervals.sort()
		print("%s vs %s / %s: %d hits, %d ticks, %.3fs wall, %d %s, %.2f/s, %.2f ms mean, %.2f ms p95 loop, %d last draw calls" % [
			pair[0], pair[1], FoundryArena.NAMES[i], hits, steps, wall, samples, "drawn" if rendered else "steps",
			samples / wall, wall * 1000.0 / samples, intervals[floori(0.95 * intervals.size())] / 1000.0,
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
		bout.free()
		await process_frame
	if rendered:
		# Give the asynchronous mixer time to retire stopped playbacks.
		await create_timer(0.35).timeout
	quit()
