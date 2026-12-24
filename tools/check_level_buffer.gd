extends SceneTree
## godot --headless --script tools/check_level_buffer.gd

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var provider := root.get_node("EndlessLevelProvider")
	for start in [1, 29, 31, 1]:
		provider.ensure_lookahead(start)
		var end: int = start + provider.LOOKAHEAD_BUFFER
		var deadline := Time.get_ticks_msec() + 30000
		while provider.get_ready_buffer_end(start) < end:
			if Time.get_ticks_msec() > deadline:
				push_error("Timed out preparing level %d" % start)
				quit(1)
				return
			await process_frame
		if provider._mem_cache.size() != end - start + 1:
			quit(1)
			return
		for lv in range(start, end + 1):
			var ready: LevelData = provider._mem_cache[lv]
			var then := Time.get_ticks_usec()
			var data: LevelData = provider.get_level(lv)
			var elapsed := Time.get_ticks_usec() - then
			if data == null or data != ready or data.level_number != lv or not data.solver_verified:
				push_error("Invalid buffered level %d" % lv)
				quit(1)
				return
			print("RAM level ", lv, " in ", elapsed, " us")
	while provider._loading != 0:
		await process_frame
	await process_frame
	quit()
