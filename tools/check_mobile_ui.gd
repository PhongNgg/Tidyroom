extends SceneTree
## godot --headless --script tools/check_mobile_ui.gd

var _failures := 0
var _taps := 0


# Exercise real JSON round trips without charging a player or replacing their save.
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


func _check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		_failures += 1


func _touch(index: int, pos: Vector2, pressed: bool, canceled: bool = false) -> void:
	var event := InputEventScreenTouch.new()
	event.position = pos
	event.index = index
	event.pressed = pressed
	event.canceled = canceled
	root.push_input(event, true)


func _drag(index: int, from: Vector2, to: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = to
	event.relative = to - from
	root.push_input(event, true)


func _click(pos: Vector2, pressed: bool, device: int = 0) -> void:
	var event := InputEventMouseButton.new()
	event.device = device
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = pos
	event.pressed = pressed
	root.push_input(event, true)


func _mouse_drag(from: Vector2, to: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	event.position = to
	event.relative = to - from
	root.push_input(event, true)


func _run() -> void:
	var save := root.get_node("SaveManager")
	save.set_script(TestSave)
	if save.get_script() != TestSave:
		quit(1)
		return
	save.data = save.get_default_data()
	root.get_node("GameState").set_language("en")
	root.get_node("EconomyManager")._sync_from_save()
	root.size = Vector2i(540, 960)
	await process_frame
	var game = load("res://scenes/gameplay/game_screen.gd").new()
	root.add_child(game)
	game.start_level(3, false)
	await create_timer(0.45).timeout
	var tray = game._tray_bar_ui
	for i in [5, 6]:
		var btn: Button = tray._slot_unlock_btns[i]
		var cell: Control = tray._slot_containers[i]
		_check(btn.get_global_rect().is_equal_approx(cell.get_global_rect()), "Unlock button exceeds slot %d" % i)
		_check(btn.get_combined_minimum_size().x <= cell.size.x, "Video button exceeds slot width")
	var camera: RoomCamera = game._room_world.camera
	_check(camera.zoom == Vector2.ONE * 1.75, "Incorrect initial zoom")
	# Never change inventory or progress when testing synthetic input.
	camera.tap_detected.disconnect(game._room_world._on_camera_tap)
	camera.tap_detected.connect(func(_pos: Vector2) -> void: _taps += 1)
	var a := Vector2(370, 1130)
	var b := Vector2(670, 1130)
	_touch(0, a, true)
	_touch(0, a, false)
	_check(_taps == 1, "Single tap should be delivered once")
	_touch(0, a, true)
	_touch(0, a, false, true)
	_touch(0, a, true)
	_touch(1, b, true)
	var center := root.get_visible_rect().size * 0.5
	var anchor := camera.position + ((a + b) * 0.5 - center) / camera.zoom
	var moved := b + Vector2(110, 0)
	_drag(1, b, moved)
	_check(camera.zoom.x > 1.75, "Pinch failed")
	var after := camera.position + ((a + moved) * 0.5 - center) / camera.zoom
	_check(after.distance_to(anchor) < 0.5, "Pinch midpoint drift")
	_touch(1, moved, false)
	_touch(0, a, false)
	var pan_start := camera.position
	_touch(2, a, true)
	_drag(2, a, Vector2(300, 280))
	await process_frame
	_touch(2, Vector2(300, 280), false)
	_check(not camera.is_interacting() and _taps == 1, "Canceled touch, pinch or pan produced a tap")
	var at_release := camera.position
	await create_timer(0.18).timeout
	_check(camera.position.distance_to(pan_start) > at_release.distance_to(pan_start), "Camera pan release should glide with smooth inertia")
	await create_timer(0.75).timeout
	_check(not camera.is_processing(), "Camera inertia did not settle to idle")
	await _check_top_rebound(camera)
	var unique_mats := {}
	for item: RoomItem in game._room_world.room_items.values():
		if item._sprite != null and item._sprite.material != null:
			unique_mats[item._sprite.material.get_instance_id()] = true
	_check(unique_mats.size() <= 3, "Idle RoomItems should share <= 3 depth ShaderMaterials (got %d)" % unique_mats.size())
	await _check_blocked_badge(game)
	camera.reset_view(false)
	_touch(0, a, true)
	camera.input_enabled = false
	camera.input_enabled = true
	_touch(0, a, false)
	_check(not camera.is_interacting() and _taps == 1, "Stale touch survived a modal")
	var target := Vector2(520, 650)
	camera.reveal_hint(target, true)
	_check(camera.is_visible_target((target - camera.position) * camera.zoom + center), "Hint stayed offscreen")
	_check(camera.zoom == Vector2.ONE * 1.75, "Hint changed the zoom")
	var settings: BaseButton = game._top_bar.get_child(-1)
	var pos := settings.get_global_rect().get_center()
	_click(pos, true)
	await create_timer(0.10).timeout
	_check(settings.scale.x < 1.0, "Button press did not animate")
	_click(pos, false)
	await create_timer(0.32).timeout
	_check(settings.scale.is_equal_approx(Vector2.ONE), "Button did not return to rest")
	_check(game._settings_popup.visible and not camera.input_enabled, "Pause did not capture input")
	var settings_card: Rect2 = game._settings_popup._card_root.get_global_rect()
	var toggles := [game._settings_popup._bgm_toggle, game._settings_popup._sfx_toggle,
		game._settings_popup._haptic_toggle, game._settings_popup._hints_toggle]
	for toggle: Button in toggles:
		_check(settings_card.encloses(toggle.get_global_rect()), "Settings toggle exceeds popup")
		_check(toggle.size.x >= UIMotion.MIN_TOUCH and toggle.size.y >= UIMotion.MIN_TOUCH, "Small settings toggle")
	await _check_language(game)
	var close: BaseButton = game._settings_popup._card_root.get_child(-1)
	var x := close.get_global_rect().get_center()
	_click(x, true)
	_click(x, false)
	_click(x, true)
	_click(x, false)
	await create_timer(0.24).timeout
	_check(not game._settings_popup.visible and camera.input_enabled, "Dismiss did not restore input")
	game._show_combo_banner(3)
	var y: float = game._toast.get_meta(&"_toast_offsets").x
	await create_timer(0.08).timeout
	game._show_toast("One slot left!", Color.RED, 0.30)
	game._show_combo_banner(4)
	await create_timer(0.28).timeout
	_check(game._toast_label.text == "One slot left!", "Combo replaced a warning")
	_check(absf(game._toast.offset_top - y) < 1.0 and game._toast.size.y <= 120.0, "Toast layout drift")
	await create_timer(0.52).timeout
	_check(not game._toast.visible, "Toast stayed visible")
	var slot = game._basket_slots_ui[0]
	var catalog := ContentCatalog.new()
	catalog.build_default_catalog()
	for category: CategoryDef in catalog.categories.values():
		slot.update_view({"unlocked": true, "has_order": true, "display_name": category.display_name})
		await process_frame
		_check(slot._cat_label.get_line_count() <= 2, "Basket label overflow: " + category.display_name)
		_check(slot._cat_label.get_rect().end.y <= slot._count_label.position.y + 6, "Basket counter overlap: " + category.display_name)
	game._shop_popup.open_popup()
	await create_timer(0.28).timeout
	_check(game._shop_popup.visible and game._shop_popup._grid.columns == 2, "Shop must be a 2-column grid")
	var iap: Node = root.get_node("IAPManager")
	_check(game._shop_popup._grid.get_child_count() == iap.REAL_MONEY_PACKS.size(), "Shop pack count mismatch")
	for tile: Node in game._shop_popup._grid.get_children():
		var vb: Node = tile.get_child(0)
		var buy_btn := vb.get_child(vb.get_child_count() - 1) as Button
		_check(buy_btn != null and buy_btn.size.y >= 120.0, "Shop button height must be >= 120px")
		_check(tile.get_global_rect().encloses(buy_btn.get_global_rect()), "Price exceeds pack tile")
	var scroll: ScrollContainer = game._shop_popup._scroll
	var bar := scroll.get_v_scroll_bar()
	var first_price: Button = game._shop_popup._grid.get_child(1).get_child(0).get_child(-1)
	var start := first_price.get_global_rect().get_center()
	var end := start - Vector2(0, 110)
	_click(start, true)
	await create_timer(0.25).timeout
	_mouse_drag(start, end)
	await process_frame
	_check(abs(scroll.scroll_vertical - 110) <= 1, "Hold-drag over a price did not scroll")
	_click(end, false)
	await create_timer(0.24).timeout
	_check(not game._shop_popup._toast_panel.visible, "Drag triggered a purchase")
	_check(first_price.scale.is_equal_approx(Vector2.ONE), "Price stayed pressed after drag")
	# Android sends a matching mouse press and release for the primary finger.
	var price_pos := first_price.get_global_rect().get_center()
	var moved_price := price_pos + Vector2(0, 40)
	_touch(0, price_pos, true)
	_click(price_pos, true, InputEvent.DEVICE_ID_EMULATION)
	_drag(0, price_pos, moved_price)
	await process_frame
	_touch(0, moved_price, false)
	_click(moved_price, false, InputEvent.DEVICE_ID_EMULATION)
	_check(abs(scroll.scroll_vertical - 70) <= 1, "Touch drag over price must scroll exactly once")
	_check(not game._shop_popup._toast_panel.visible, "Touch drag triggered a purchase")
	var tile_center := scroll.get_global_rect().get_center() + Vector2(180, 80)
	_touch(0, tile_center, true)
	await create_timer(0.25).timeout
	var bottom := tile_center - Vector2(0, bar.max_value)
	_drag(0, tile_center, bottom)
	_touch(0, bottom, false)
	await process_frame
	var last_tile: Rect2 = game._shop_popup._grid.get_child(-1).get_global_rect()
	_check(scroll.get_global_rect().encloses(last_tile), "Last coin pack is unreachable")
	_check(not bar.visible or last_tile.end.x < bar.get_global_rect().position.x, "Shop scrollbar overlaps packs")
	_touch(0, tile_center, true)
	_drag(0, tile_center, tile_center + Vector2(0, bar.max_value))
	_touch(0, tile_center + Vector2(0, bar.max_value), false)
	await process_frame
	_check(scroll.scroll_vertical == 0, "Shop cannot scroll back to the top")
	_click(start, true)
	_click(start, false)
	await create_timer(0.24).timeout
	var card_rect: Rect2 = game._shop_popup._card_root.get_global_rect()
	var toast_rect: Rect2 = game._shop_popup._toast_panel.get_global_rect()
	_check(game._shop_popup._toast_panel.visible and toast_rect.position.y >= card_rect.end.y, "Shop toast overlaps popup card")
	var shop_close: Button = game._shop_popup._card_root.get_child(-1)
	var close_pos := shop_close.get_global_rect().get_center()
	_click(close_pos, true)
	_click(close_pos, false)
	await create_timer(0.24).timeout
	_check(not game._shop_popup.visible, "Shop did not close cleanly")
	await _check_video_unlocks(game)
	await _check_fill_race(game)
	await _check_pause_during_fill(game)
	await _check_basket_arrivals(game)
	await _check_full_tray(game)
	await _check_regen_in_shop(game)
	await _check_retry_shop(game)
	await _check_victory(game)
	# Let the audio thread release the looping stream before headless teardown.
	root.get_node("AudioManager")._bgm_player.stop()
	await create_timer(0.15).timeout
	print("Mobile UI failures: ", _failures)
	quit(1 if _failures else 0)


func _check_language(game: Node) -> void:
	var buttons: Dictionary = game._settings_popup._language_buttons
	var close: Button = game._settings_popup._card_root.get_child(-1)
	var close_rect := close.get_global_rect()
	_check(close.text.is_empty() and close.get_child(0) is UIThemeHelper.CircleVectorIcon, "Close icon must be drawn without a font")
	var baskets: Array = game._baskets.get_snapshot()
	var tray: Dictionary = game._tray.get_snapshot()
	var slot: Control = game._basket_slots_ui[0]
	var original_title: String = slot._cat_label.text
	for code in ["vi", "en"]:
		var button: Button = buttons[code]
		var rect := button.get_global_rect()
		_check(game._settings_popup._card_root.get_global_rect().encloses(rect), "Language button outside popup")
		_check(rect.size.y >= UIMotion.MIN_TOUCH, "Small language button")
		_click(rect.get_center(), true)
		_click(rect.get_center(), false)
		await process_frame
		_check(TranslationServer.get_locale() == code and button.button_pressed, "Language switch failed")
		_check(close.get_global_rect().is_equal_approx(close_rect), "Language switch moved the close button")
		_check(root.get_node("GameState").get_setting("language") == code, "Language choice not saved")
		_check(game._settings_popup.visible and not game._room_world.camera.input_enabled, "Language switch resumed play")
		if code == "vi":
			_check(game._level_badge.text == "Màn 3", "Level number was not localized")
			_check(slot._cat_label.text == tr(original_title), "Current basket did not update")
			_check(game._tray_bar_ui._slot_unlock_btns[5].accessibility_name.ends_with("6 trên khay"), "Tray translation missing")
			for category in root.get_node("EndlessLevelProvider").catalog.categories.values():
				var title: String = category.display_name
				slot.update_view({"unlocked": true, "has_order": true, "display_name": title, "required": 5})
				await process_frame
				_check(slot._cat_label.text != title, "Missing translation for " + title)
				_check(slot._cat_label.get_line_count() <= 2, "Basket title overflow for " + title)
				for ch in slot._cat_label.text:
					_check(UIThemeHelper.FONT_DISPLAY.has_char(ch.unicode_at(0)), "Missing glyph " + ch)
		else:
			_check(game._level_badge.text == "Level 3" and slot._cat_label.text == original_title, "English did not return")
	_check(game._baskets.get_snapshot() == baskets and game._tray.get_snapshot() == tray, "Language switch changed progress")


func _check_top_rebound(camera: RoomCamera) -> void:
	var center := root.get_visible_rect().size * 0.5
	camera.reset_view(false)
	camera._zoom_at(center, center, 0.75)
	var edge := camera.clamp_world_pos(Vector2(0, -10000)).y
	var start := Vector2(540, 780)
	var end := start + Vector2(0, 1000)
	_touch(0, start, true)
	_drag(0, start, end)
	await create_timer(0.35).timeout
	var backdrop_top: float = camera.get_parent()._backdrop_rect.position.y
	_check(absf(camera.position.y - edge) < 1.0, "Drag did not reach the top")
	_check(camera.position.y - center.y / camera.zoom.y >= backdrop_top - 0.01, "Drag exposed outside the room backdrop")
	_touch(0, end, false)
	await create_timer(0.16).timeout
	_check((camera.position.y - edge) * camera.zoom.y > 5.0, "Held drag did not rebound on release")
	# Fling diagonally into the top. Horizontal momentum must survive contact.
	camera._pan_velocity = Vector2(200, -1200)
	camera._process(0.05)
	_check(is_equal_approx(camera.position.y, edge), "Fling crossed the top boundary")
	_check(camera._pan_velocity.y > 0 and camera._pan_velocity.x > 0, "Top rebound lost diagonal momentum")
	await create_timer(0.95).timeout
	_check(not camera.is_processing() and camera.position.y > edge, "Top rebound failed to settle inside the room")
	camera._zoom_at(center, center, 0.1)
	var min_z := camera._minimum_zoom(root.get_visible_rect().size)
	_check(is_equal_approx(camera.zoom.x, min_z), "Zoom out did not clamp to minimum zoom")
	_check(is_equal_approx(camera.position.x, 0.0), "Zoom out did not center room horizontally")
	_check((RoomCamera.ROOM_VISUAL_TOP_Y - camera.position.y) * camera.zoom.y + center.y >= camera._hud_bottom - 0.5,
		"Zoom out placed room behind trays/HUD")
	_check(camera.position.y - center.y / camera.zoom.y >= backdrop_top - 0.01, "Zoom out exposed outside the room backdrop")


func _check_blocked_badge(game: Node) -> void:
	var camera: RoomCamera = game._room_world.camera
	var center := root.get_visible_rect().size * 0.5
	for item: RoomItem in game._room_world.room_items.values():
		if not item.is_occluded:
			continue
		game._on_room_item_picked(item.placed_data.instance_id)
		var badge := item._blocked_badge
		_check(is_instance_valid(badge), "Blocked tap did not show a lock")
		if not is_instance_valid(badge):
			return
		for zoom in [RoomCamera.MIN_ZOOM, RoomCamera.DEFAULT_ZOOM_MULTIPLIER, RoomCamera.MAX_ZOOM]:
			camera._zoom_at(center, center, zoom)
			camera.force_update_scroll()
			await process_frame
			await process_frame
			var pose := badge.get_global_transform_with_canvas()
			var anchor: Vector2 = game._room_world.world_to_screen(item.placed_data.position)
			_check(pose.is_equal_approx(Transform2D(0.0, anchor)), "Lock moved, rotated or scaled at zoom %s" % zoom)
		game._on_room_item_picked(item.placed_data.instance_id)
		_check(item._blocked_badge == badge, "Repeated tap stacked multiple locks")
		await create_timer(0.5).timeout
		_check(not is_instance_valid(badge), "Lock stayed visible after feedback")
		return
	_check(false, "No blocked item to test")


func _check_video_unlocks(game: Node) -> void:
	var economy := root.get_node("EconomyManager")
	var balance: int = economy.coins
	economy.coins = 0
	game.start_level(3, false)
	await create_timer(0.45).timeout
	var ui = game._tray_bar_ui
	var sixth: Button = ui._slot_unlock_btns[5]
	var seventh: Button = ui._slot_unlock_btns[6]
	var basket: Button = game._basket_slots_ui[2]._unlock_btn
	var fill: Button = game._basket_slots_ui[0]._fill_btn
	for i in range(2):
		var open_btn: Button = game._basket_slots_ui[i]._fill_btn
		_check(basket.size.is_equal_approx(open_btn.size), "Locked basket video button size differs from Fill")
		_check(UIMotion.hit_rect(basket).size.is_equal_approx(UIMotion.hit_rect(open_btn).size),
			"Locked basket video touch area differs from Fill")
	for btn: Button in [sixth, seventh]:
		_check(btn.visible and btn.text.is_empty() and btn.icon == UIThemeHelper.TEX_REWARDED_VIDEO, "Expected a video icon only")
		_check(btn.get_theme_constant("icon_max_width") == UIThemeHelper.VIDEO_ICON_WIDTH, "Video icon size mismatch")
	var fill_slot: Control = game._basket_slots_ui[0]
	var lock_slot: Control = game._basket_slots_ui[2]
	var unlock_row: HBoxContainer = lock_slot._unlock_ad_label.get_parent()
	for entry in [
		[fill, fill_slot._fill_ad_row, fill_slot._fill_ad_label, "Fill"],
		[basket, unlock_row, lock_slot._unlock_ad_label, "Unlock"],
	]:
		var b: Button = entry[0]
		var row: HBoxContainer = entry[1]
		var lbl: Label = entry[2]
		var key: String = entry[3]
		var icon_node := row.get_child(0) as TextureRect
		_check(b.visible and b.icon == null and row.visible, "Expected labeled video button row for " + key)
		_check(icon_node != null and icon_node.texture == UIThemeHelper.TEX_REWARDED_VIDEO, "Missing video icon for " + key)
		_check(lbl.text == key and row.get_combined_minimum_size().x <= b.size.x - 16.0, "Video button label overflow for " + key)
	for btn: Button in [seventh, basket]:
		var pos := btn.get_global_rect().get_center()
		_click(pos, true)
		_click(pos, false)
		_check(not btn.visible, "Video did not unlock at zero balance")
	_check(sixth.visible and game._tray.unlocked_slots == 6, "Opening slot 7 also opened slot 6")
	game.start_level(3, true)
	await create_timer(0.45).timeout
	_check(game._baskets.slots[2].unlocked and sixth.visible and not seventh.visible, "Lost video rewards on resume")
	var tray: TrayController = game._tray
	for i in range(5):
		tray.add_item(i, &"phone_v1", &"phone")
	_check(tray.add_item(5, &"pillow_v1", &"pillow") == 6, "Flight aimed at locked tray cell")
	game._refresh_tray_ui()
	_check(ui._slot_icons[6].visible and sixth.visible, "Item rendered over locked cell")
	var pulled := tray.extract_matching_items(&"pillow", 1)
	_check(pulled.size() == 1 and pulled[0].source_index == 6, "Transfer started at wrong cell")
	_click(sixth.get_global_rect().get_center(), true)
	_click(sixth.get_global_rect().get_center(), false)
	_check(tray.unlocked_slots == 7 and not sixth.visible and economy.coins == 0, "Video unlock failed or charged coins")
	economy.coins = balance
	var legacy := TrayController.new()
	legacy.restore_state({"unlocked_slots": 6})
	_check(legacy.can_unlock_slot(6) and not legacy.can_unlock_slot(5), "Old tray saves must unlock left to right")


func _check_fill_race(game: Node) -> void:
	game.start_level(5, false)
	await create_timer(0.45).timeout
	var slot = game._baskets.slots[0]
	var order = slot.order
	var economy := root.get_node("EconomyManager")
	economy.coins = 700
	game._on_fill_basket_pressed(0)
	game._on_fill_basket_pressed(1)
	_check(economy.coins == 350, "Fill should cost 350 once during overlapping taps")
	await create_timer(0.34).timeout
	for id in game._occlusion.get_all_free_ids():
		if game._baskets.find_matching_slot(game._item_data_by_id[id].category_id) == -1:
			game._on_room_item_picked(id)
			break
	_check(slot.is_full() and game._flying_count > 1, "Fill and tray flights should overlap")
	await create_timer(1.1).timeout
	_check(slot.order != order and not slot.is_full(), "Fill left an unplayable full basket")
	_check(game._flying_count == 0 and game._swapping_count == 0, "Unfinished basket animations")


func _check_pause_during_fill(game: Node) -> void:
	var economy := root.get_node("EconomyManager")
	root.get_node("SaveManager").clear_active_session()
	economy.coins = 1049
	economy.fill_tickets = 1
	game.start_level(5, false)
	await create_timer(0.45).timeout
	var ui = game._basket_slots_ui[0]
	_check(ui._fill_price.visible and ui._fill_label.text == "350" and ui._fill_btn.icon == null, "Paid fill price missing")
	var order = game._baskets.slots[0].order
	var expected_items: int = game._room_world.room_items.size() - order.required_count
	var pos: Vector2 = ui._fill_btn.get_global_rect().get_center()
	_click(pos, true)
	_click(pos, false)
	_check(game._flying_count > 0, "Paid Fill did not start")
	_check(economy.coins == 699 and economy.fill_tickets == 1, "First fill must charge coins, even with tickets")
	game.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	game.start_level(5, true)
	await create_timer(1.1).timeout
	_check(economy.coins == 699, "Incorrect Fill cost after resume")
	_check(game._room_world.room_items.size() == expected_items, "Lost paid Fill on pause")
	_check(game._baskets.slots[0].order != order, "Incomplete basket swap after resume")
	game._on_unlock_basket_pressed()
	game._on_fill_basket_pressed(2)
	_check(economy.coins == 349 and game._baskets.slots[2].is_full(), "Third basket did not accept a second paid fill")
	await create_timer(1.3).timeout
	for slot in game._basket_slots_ui:
		_check(slot._fill_ad_row.visible and slot._fill_btn.icon == null and not slot._fill_price.visible,
			"Every basket must offer a video at 349 coins")
	for index in [1, 0]:
		game._on_fill_basket_pressed(index)
		_check(game._baskets.slots[index].is_full() and economy.coins == 349 and economy.fill_tickets == 1,
			"Video fill should be repeatable without spending currency")
		await create_timer(1.3).timeout
	economy.add_coins(1)
	for slot in game._basket_slots_ui:
		_check(slot._fill_btn.icon == null and not slot._fill_ad_row.visible and slot._fill_price.visible, "Price not restored at 350 coins")
	game._on_fill_basket_pressed(0)
	_check(economy.coins == 0 and not ui._fill_price.visible, "Exact balance must buy the fill and switch to video")
	await create_timer(1.3).timeout


func _check_basket_arrivals(game: Node) -> void:
	game.start_level(1, false)
	await create_timer(0.45).timeout
	var slot = game._baskets.slots[0]
	var ui = game._basket_slots_ui[0]
	var target: Vector2 = ui.get_drop_target_screen_pos()
	var order = slot.order
	# Isolate the final two flights and deliver the callbacks separately.
	slot.collected = order.required_count - 2
	game._flying_count = 2
	var first: Callable = game._begin_basket_flight(0)
	var last: Callable = game._begin_basket_flight(0)
	game._flying_count -= 1
	first.call()
	_check(game._swapping_count == 0 and ui._count_label.text == "%d/%d" % [order.required_count - 1, order.required_count],
		"Basket swapped or counted an item before its arrival")
	game._flying_count -= 1
	last.call()
	_check(game._swapping_count == 1, "Final arrival should start one swap")
	await create_timer(0.2).timeout
	_check(ui.get_drop_target_screen_pos().is_equal_approx(target), "Swap moved the transfer target")
	await create_timer(0.46).timeout
	_check(slot.order != order and ui._bin_container.scale.is_equal_approx(Vector2.ONE), "Basket failed to settle")


func _check_full_tray(game: Node) -> void:
	var economy := root.get_node("EconomyManager")
	economy.coins = 1200
	game.start_level(15, false)
	await create_timer(0.45).timeout
	var header: Rect2 = game._top_bar.get_global_rect()
	var match_id := -1
	for id in game._occlusion.get_all_free_ids():
		if game._baskets.find_matching_slot(game._item_data_by_id[id].category_id) != -1:
			match_id = id
		elif game._tray.can_accept():
			game._on_room_item_picked(id)
	_check(match_id >= 0 and game._tray.is_full() and game._flying_count == 5, "Expected five simultaneous tray flights")
	game._on_room_item_picked(match_id)
	game._on_unlock_tray_slot_pressed(5)
	game._top_bar.get_child(-1).pressed.emit()
	_check(game._occlusion.is_active(match_id) and game._tray.unlocked_slots == 5,
		"Extra input changed the outcome after the last tray slot was filled")
	await create_timer(0.6).timeout
	_check(game._fail_popup.visible and not game._settings_popup.visible, "Full tray must exclusively own input")
	if not game._fail_popup.visible:
		return
	game._fail_popup._btn_clear_1.pressed.emit()
	await create_timer(0.25).timeout
	_check(economy.coins == 850 and game._tray.overflow_items.size() == 1 and game._tray.items.size() == 4,
		"Play On should move one item to overflow and charge once")
	_check(game._top_bar.get_global_rect().is_equal_approx(header), "Overflow box shifted the HUD")
	_check(game._room_world.camera.input_enabled and not game._fail_popup.visible, "Play On left the room locked")
	# Check incremental updates before resume rebuilds every visual.
	for item: RoomItem in game._room_world.room_items.values():
		var id := item.placed_data.instance_id
		_check(item.burial_depth == game._occlusion.get_burial_depth(id)
			and item.is_blocking_lower == game._occlusion.is_blocking_any(id), "Stale occlusion for item %d" % id)
	game.start_level(15, true)
	await create_timer(0.45).timeout
	_check(game._tray.overflow_items.size() == 1 and game._tray.items.size() == 4, "Play On lost items on resume")
	# With no direct match a suggested blocker would immediately lose the level.
	var empty_baskets := BasketController.new()
	var hints := HintSystem.new()
	_check(hints.find_best_hint_item(game._item_data_by_id, empty_baskets, game._occlusion, false) == -1,
		"Hint suggested filling the final tray slot")
	_check(game.trigger_auto_hint_now() and game._baskets.find_matching_slot(
		game._item_data_by_id[game._active_hint_item_id].category_id) >= 0, "Safe matching hint missing")
	game._clear_active_hint()
	for item: RoomItem in game._room_world.room_items.values():
		_check(not item._hint_active, "Stale highlight after clearing hint")


func _check_regen_in_shop(game: Node) -> void:
	var economy := root.get_node("EconomyManager")
	game.start_level(5, false)
	economy.coins = 0
	economy.lives = 0
	economy.next_life_regen_unix = int(Time.get_unix_time_from_system()) + 60
	game.show_out_of_lives_gate()
	economy.next_life_regen_unix -= 30
	economy._process(1.0)
	_check(game._lives_timer_label.text in ["00:29", "00:30"] and game._confirm_dialog._body_label.text.contains(
		game._lives_timer_label.text), "HUD and life dialog countdown disagree")
	game._confirm_dialog._primary_btn.pressed.emit()
	await create_timer(0.4).timeout
	_check(game._shop_popup.visible, "Insufficient refill coins should open the shop")
	economy.next_life_regen_unix = int(Time.get_unix_time_from_system()) - 1
	economy.refresh_life_regeneration()
	game._shop_popup.close_popup()
	await create_timer(0.85).timeout
	_check(economy.lives == 1 and not game._input_blocked(), "Regeneration in Shop left the room locked")
	economy.refill_all_lives_free()


func _check_retry_shop(game: Node) -> void:
	game._is_session_ended = true
	game._fail_popup.show_try_again(5)
	game._fail_popup.shop_requested.emit()
	await create_timer(0.30).timeout
	game._shop_popup.close_popup()
	await create_timer(0.24).timeout
	_check(game._fail_popup._try_again_card.visible and not game._fail_popup._rescue_view.visible,
		"Closing Shop offered a paid rescue after giving up")


func _check_victory(game: Node) -> void:
	var economy := root.get_node("EconomyManager")
	var state := root.get_node("GameState")
	state.win_streak = 2
	var popup: WinPopupUI = game._win_popup
	var center := root.get_visible_rect().get_center()
	game.start_level(7, false)
	await create_timer(0.45).timeout
	for lv in [7, 8]:
		var balance: int = economy.coins
		var base: int = economy.get_reward_for_tier(game._level_data.difficulty_tier)
		game._trigger_victory()
		game._trigger_victory()
		var reward := roundi(base * 1.20)
		await create_timer(1.48).timeout
		_check(popup.visible and not game._play_hud.visible, "Victory HUD should only show the reward")
		_check(popup._title_label.text == "PERFECT" and popup._coin.texture != null, "Victory title or coin missing")
		_check(popup._reward_label.text == "+%d" % reward and economy.coins == balance + reward, "Incorrect streak reward")
		if lv == 7:
			_touch(0, center, true)
			_touch(0, center, false)
			_click(center, true)
			_click(center, false)
			_check(game._is_transitioning, "Tapping the reward should start the transition")
		else:
			await create_timer(1.25).timeout
		await create_timer(0.85).timeout
		_check(game._level_data.level_number == lv + 1 and state.current_level == lv + 1, "Expected exactly one level advance")
		_check(not game._is_transitioning and not popup.visible and game._play_hud.visible, "Victory overlay stayed up")
		_check(game._room_world.camera.input_enabled and game._fade_rect.material == null, "Transition blocked gameplay")
