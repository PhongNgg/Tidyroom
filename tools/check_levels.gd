extends SceneTree


func _initialize() -> void:
	var catalog := ContentCatalog.new()
	catalog.build_default_catalog()
	if not _check_rotation(catalog):
		quit(1)
		return
	var failures := 0
	for i in range(1, 101):
		var level := RoomGenerator.generate_verified_level(
			i, 20261222, catalog.categories, catalog.items, catalog.room_blueprints
		)
		if level == null or not level.solver_verified:
			print("Generation failed: ", i)
			failures += 1
			continue
		var result := LevelSolver.solve(level, catalog.items)
		if not result.solvable or result.peak_tray_used >= level.base_tray_slots or not _check_layout(level, catalog):
			print("FAILED ", i, " moves ", result.total_moves, " peak ", result.peak_tray_used)
			failures += 1
	print("Levels passed: ", 100 - failures, "/100")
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
	var positions_by_name := {}
	var floor_positions := PackedVector2Array()
	for item in level.placed_items:
		var label := catalog.get_item(item.item_id).display_label
		var previous: Array = positions_by_name.get_or_add(label, [])
		for pos: Vector2 in previous:
			if item.position.distance_to(pos) < RoomGenerator.MIN_SAME_NAME_DISTANCE:
				print("Too close at level ", level.level_number, ": ", label, " ", pos, " ", item.position)
				return false
		previous.append(item.position)
		var found := false
		for i in range(counts.size()):
			if Geometry2D.is_point_in_polygon(item.position, room.spawn_zones[i]):
				counts[i] += 1
				if i == 0:
					floor_positions.append(item.position)
				found = true
				break
		if not found:
			print("Off surface ", level.level_number, " ", item.item_id, " ", item.position)
			return false
	# A shelf item near a floor target must not mask a bare patch below it.
	for pair: Array in RoomGenerator.FLOOR_TARGETS.get(String(room.id), []):
		var target := Vector2(pair[0], pair[1])
		var nearest := INF
		for pos in floor_positions:
			nearest = minf(nearest, pos.distance_to(target))
		if nearest > 120.0:
			print("Empty floor at level ", level.level_number, " near ", target, " distance ", nearest)
			return false
	if level.level_number <= 10 or counts.has(0):
		print(room.id, " items by surface ", counts)
	return not counts.has(0) and (level.level_number < 3 or level.placed_items.size() >= 120)
