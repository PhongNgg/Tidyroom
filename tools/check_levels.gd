extends SceneTree


func _initialize() -> void:
	var catalog := ContentCatalog.new()
	catalog.build_default_catalog()
	if not _check_rotation(catalog):
		quit(1)
		return
	var failures := 0
	for i in range(1, 31):
		var level := load("res://data/levels/level_%03d.tres" % i) as LevelData
		var result := LevelSolver.solve(level, catalog.items)
		if not result.solvable or result.peak_tray_used >= level.base_tray_slots or not _check_layout(level, catalog):
			print("FAILED ", i, " moves ", result.total_moves, " peak ", result.peak_tray_used)
			failures += 1
	print("Starter levels passed: ", 30 - failures, "/30")
	for i in range(31, 101):
		var level := RoomGenerator.generate_verified_level(
			i, 20261222, catalog.categories, catalog.items, catalog.room_blueprints
		)
		if level == null or not level.solver_verified or not LevelSolver.solve(level, catalog.items).solvable or not _check_layout(level, catalog):
			print("Endless failed: ", i)
			failures += 1
		else:
			print("Endless passed: ", i)
	quit(1 if failures else 0)


func _check_rotation(catalog: ContentCatalog) -> bool:
	var previous := &""
	var seen := {}
	for lv in range(1, 10001):
		if (lv - 1) % 10 == 0:
			seen.clear()
		var profile := DifficultyCalculator.get_playliner_profile(lv)
		var room := catalog.room_blueprints[int(profile.room_index)].id
		if room == previous or seen.has(room):
			print("Repeated room at level ", lv, ": ", room)
			return false
		seen[room] = true
		previous = room
	print("Room rotation passed for 10000 levels")
	return true


func _check_layout(level: LevelData, catalog: ContentCatalog) -> bool:
	var room := catalog.get_room(level.room_blueprint_id)
	var profile := DifficultyCalculator.get_playliner_profile(level.level_number)
	if catalog.room_blueprints[int(profile.room_index)].id != level.room_blueprint_id:
		print("Room schedule mismatch at ", level.level_number)
		return false
	var counts := PackedInt32Array()
	counts.resize(room.spawn_zones.size())
	for item in level.placed_items:
		var found := false
		for i in range(counts.size()):
			if Geometry2D.is_point_in_polygon(item.position, room.spawn_zones[i]):
				counts[i] += 1
				found = true
				break
		if not found:
			print("Off surface ", level.level_number, " ", item.item_id, " ", item.position)
			return false
	if level.level_number <= 10 or counts.has(0):
		print(room.id, " items by surface ", counts)
	return not counts.has(0) and (level.level_number < 3 or level.placed_items.size() >= 120)
