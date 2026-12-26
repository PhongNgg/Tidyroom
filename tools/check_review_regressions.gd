extends SceneTree
## Unit & regression tests for review findings.
## Run: godot --headless --script tools/check_review_regressions.gd

var _passed := 0
var _failed := 0


# Keep real player save data untouched during headless test runs.
class TestSave extends "res://autoloads/save_manager.gd":
	var session := ""

	func save() -> void:
		pass

	func save_active_session(snapshot: Dictionary) -> void:
		session = JSON.stringify(snapshot)

	func load_active_session() -> Dictionary:
		return {} if session.is_empty() else JSON.parse_string(session)

	func clear_active_session() -> void:
		session = ""


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, name: String, detail: String = "") -> void:
	if ok:
		_passed += 1
		print("[PASS] ", name)
	else:
		_failed += 1
		var msg := "[FAIL] %s" % name
		if not detail.is_empty():
			msg += " — " + detail
		printerr(msg)


func _run() -> void:
	var save := root.get_node("SaveManager")
	save.set_script(TestSave)
	if save.get_script() != TestSave:
		printerr("[FAIL] Could not install TestSave stub")
		quit(1)
		return
	save.data = save.get_default_data()
	save.data.settings.bgm_enabled = false
	root.get_node("EconomyManager")._sync_from_save()
	root.size = Vector2i(540, 960)
	await process_frame

	_test_catalog_and_new_categories()
	_test_tray_extract_source_indices()
	await _test_eventbus_disconnect_on_game_screen_free()
	await _test_out_of_lives_restart_does_not_bypass()
	_test_endless_provider_overwrites_corrupt_cache()
	_test_soft_drape_set_projection_after_shadow_freed()

	var provider := root.get_node("EndlessLevelProvider")
	while provider._loading != 0:
		await process_frame
	await process_frame

	print("Review regression summary: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_catalog_and_new_categories() -> void:
	var catalog := ContentCatalog.new()
	catalog.build_default_catalog()
	_check(catalog.categories.size() == 50, "Catalog category count == 50", "got %d" % catalog.categories.size())
	_check(catalog.items.size() == 250, "Catalog item count == 250", "got %d" % catalog.items.size())

	var missing_tex: Array[String] = []
	var missing_hull: Array[String] = []
	var missing_mask: Array[String] = []
	var masks := load(ItemDef.MASK_PATH) as Resource
	for id: StringName in catalog.items:
		var def: ItemDef = catalog.items[id]
		if def.texture == null:
			missing_tex.append(String(id))
		if masks == null or not masks.has_meta(id) or def.get_hit_bitmap() != masks.get_meta(id):
			missing_mask.append(String(id))
		if ItemSilhouettes.get_local_hull(id).size() < 3:
			missing_hull.append(String(id))
	_check(missing_tex.is_empty(), "All 250 catalog items have textures", "missing: %s" % [missing_tex])
	_check(missing_mask.is_empty(), "Catalog uses baked hit masks", "missing: %s" % [missing_mask])
	_check(missing_hull.is_empty(), "All 250 catalog items have silhouette hulls", "missing: %s" % [missing_hull])

	var new_cats: Array[StringName] = [&"alarm_clock", &"mirror", &"night_lamp", &"phone", &"tissue_box", &"pillow"]
	var bad_variants: Array[String] = []
	for cid in new_cats:
		for v in range(1, 6):
			var iid := StringName("%s_v%d" % [String(cid), v])
			var def := catalog.get_item(iid)
			if def == null or def.texture == null or def.get_hit_bitmap() == null:
				bad_variants.append(String(iid))
	_check(bad_variants.is_empty(), "New & refreshed categories have valid v1..v5 textures and hit bitmaps", "bad: %s" % [bad_variants])

	var upright_ok := (
		RoomGenerator.UPRIGHT_CATEGORIES.has(&"alarm_clock")
		and RoomGenerator.UPRIGHT_CATEGORIES.has(&"mirror")
		and RoomGenerator.UPRIGHT_CATEGORIES.has(&"night_lamp")
		and RoomGenerator.UPRIGHT_CATEGORIES.has(&"tissue_box")
		and not RoomGenerator.UPRIGHT_CATEGORIES.has(&"phone")
	)
	_check(upright_ok, "UPRIGHT_CATEGORIES matches new categories")


func _test_tray_extract_source_indices() -> void:
	var tray := TrayController.new()
	tray.setup(5, 7)
	tray.add_item(101, &"pillow_v1", &"pillow") # slot 0
	tray.add_item(102, &"phone_v1", &"phone")   # slot 1
	tray.add_item(103, &"pillow_v2", &"pillow") # slot 2
	tray.add_item(104, &"mirror_v1", &"mirror") # slot 3
	tray.add_item(105, &"pillow_v3", &"pillow") # slot 4

	var pulled := tray.extract_matching_items(&"pillow", 3)
	var indices: Array[int] = []
	for entry in pulled:
		indices.append(int(entry["source_index"]))
	_check(
		indices == [0, 2, 4],
		"TrayController.extract_matching_items preserves original slot source_index",
		"expected [0, 2, 4], got %s" % [indices]
	)
	_check(
		tray.items.size() == 2 and tray.items[0].instance_id == 102 and tray.items[1].instance_id == 104,
		"TrayController.extract_matching_items leaves non-matching items intact"
	)

	# Also verify overflow priority + tray source_index preservation together.
	tray.setup(5, 7)
	tray.add_item(201, &"phone_v1", &"phone")
	tray.clear_slots_to_overflow(1)
	tray.add_item(202, &"mirror_v1", &"mirror") # slot 0
	tray.add_item(203, &"phone_v2", &"phone")   # slot 1
	tray.add_item(204, &"pillow_v1", &"pillow") # slot 2
	tray.add_item(205, &"phone_v3", &"phone")   # slot 3
	var mixed := tray.extract_matching_items(&"phone", 3)
	var sources: Array[String] = []
	var mixed_idx: Array[int] = []
	for entry in mixed:
		sources.append(String(entry["source"]))
		mixed_idx.append(int(entry["source_index"]))
	_check(
		sources == ["overflow", "tray", "tray"] and mixed_idx == [0, 1, 3],
		"Mixed overflow + tray extraction preserves order and original tray indices",
		"got sources=%s indices=%s" % [sources, mixed_idx]
	)


func _test_eventbus_disconnect_on_game_screen_free() -> void:
	var bus := root.get_node("EventBus")
	var coins_before: int = bus.coins_changed.get_connections().size()
	var tickets_before: int = bus.fill_tickets_changed.get_connections().size()

	var game = load("res://scenes/gameplay/game_screen.gd").new()
	root.add_child(game)
	await process_frame
	game.queue_free()
	await process_frame
	await process_frame

	var coins_after: int = bus.coins_changed.get_connections().size()
	var tickets_after: int = bus.fill_tickets_changed.get_connections().size()
	_check(
		coins_after == coins_before,
		"EventBus.coins_changed has no leaked connections after GameScreen free",
		"before=%d after=%d" % [coins_before, coins_after]
	)
	_check(
		tickets_after == tickets_before,
		"EventBus.fill_tickets_changed has no leaked connections after GameScreen free",
		"before=%d after=%d" % [tickets_before, tickets_after]
	)


func _test_out_of_lives_restart_does_not_bypass() -> void:
	var economy := root.get_node("EconomyManager")
	var main_scene := load("res://scenes/main.tscn") as PackedScene
	var main := main_scene.instantiate()
	economy.lives = 1
	economy.coins = 0
	root.add_child(main)
	await main.startup_finished

	var game: Node = main._game_instance
	economy.lives = 1
	economy.coins = 0
	game._has_made_move = true
	game._on_settings_restart_pressed()
	await create_timer(0.25).timeout

	# Confirm "Restart (-1 Life)" -> drops lives to 0 and shows Out of Lives dialog.
	game._confirm_dialog._on_secondary_pressed()
	await create_timer(0.25).timeout
	_check(economy.lives == 0, "Restart confirmation consumed the last life", "lives=%d" % economy.lives)
	_check(
		game._confirm_dialog.visible and game._confirm_dialog._mode == "out_of_lives",
		"Out of Lives dialog opened after consuming the last life"
	)

	# Close Out of Lives dialog -> must NOT mount a playable room at 0 lives.
	game._confirm_dialog._on_close_pressed()
	await create_timer(0.65).timeout

	var current_game: Node = main._game_instance
	var bypassed: bool = (
		economy.lives <= 0
		and is_instance_valid(current_game)
		and current_game._room_world != null
		and current_game._room_world.camera.input_enabled
		and not current_game._confirm_dialog.visible
		and not current_game._fail_popup.visible
	)
	_check(
		not bypassed,
		"Closing Out of Lives after Restart does not bypass 0-life lock",
		"lives=%d camera_enabled=%s confirm_visible=%s fail_visible=%s" % [
			economy.lives,
			current_game._room_world.camera.input_enabled if is_instance_valid(current_game) else false,
			current_game._confirm_dialog.visible if is_instance_valid(current_game) else false,
			current_game._fail_popup.visible if is_instance_valid(current_game) else false,
		]
	)

	main.queue_free()
	await process_frame
	await process_frame


func _test_endless_provider_overwrites_corrupt_cache() -> void:
	var provider := root.get_node("EndlessLevelProvider")
	var test_lv := 9998
	var path: String = provider._cache_path(test_lv)
	var tmp: String = path.get_basename() + ".tmp.res"
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())

	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string("CORRUPT_LEVEL_CACHE_DATA")
		f.close()

	var generated: LevelData = provider._load_or_generate(test_lv)
	_check(
		generated != null and generated.solver_verified and generated.level_number == test_lv,
		"EndlessLevelProvider regenerates valid level when cache is corrupt"
	)

	var reloaded := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as LevelData
	_check(
		reloaded != null and reloaded.solver_verified and reloaded.level_number == test_lv,
		"EndlessLevelProvider overwrites corrupt .res cache file on disk",
		"reloaded=%s" % [reloaded]
	)

	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	if FileAccess.file_exists(tmp):
		DirAccess.remove_absolute(tmp)


func _test_soft_drape_set_projection_after_shadow_freed() -> void:
	var catalog := ContentCatalog.new()
	catalog.build_default_catalog()
	var def := catalog.get_item(&"pillow_v1")
	var SoftDrapeScript := load("res://scenes/gameplay/soft_drape.gd")
	var drape = SoftDrapeScript.new()
	drape.setup(def, 0.25)
	drape.shadow.free()

	drape.polygon = PackedVector2Array()
	drape.set_projection(Vector2(4.0, 6.0))
	_check(
		drape.polygon.size() > 0,
		"SoftDrape.set_projection() completes _redraw_mesh() safely after shadow is freed",
		"polygon remained empty because set_projection aborted on freed shadow"
	)
	drape.free()
