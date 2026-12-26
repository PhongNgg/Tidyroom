class_name GameScreen
extends Node
## Màn hình chơi chính kết hợp RoomWorld (Node2D) + GameplayHUD (CanvasLayer) chuẩn bố cục Portrait 9:16.
## Triển khai 100% cơ chế Tidy Room: Occlusion, BasketQueue (2+1), Holding Tray (5+2), Auto-Transfer,
## Fill Booster, Overflow Box (Play On), Hold to see the room, Idle Auto-Hint và FTUE Lv 1-5.

var _room_world: RoomWorld
var _hud_layer: CanvasLayer
var _play_hud: Control
var _victory_motion: Tween
var _top_bar: HBoxContainer
var _level_badge: Label
var _lives_count_label: Label
var _lives_timer_label: Label
var _lives_plus_badge: Control
var _last_lives_sec: int = -1
var _last_lives_cnt: int = -1
var _coin_toast_pill: PanelContainer
var _coins_badge: Label
var _basket_dock: HBoxContainer
var _basket_slots_ui: Array[BasketSlotUI] = []
var _tray_bar_ui: TrayBarUI
var _fx_layer: Control
var _toast: PanelContainer
var _toast_label: Label
var _toast_priority := 0
var _tutorial_ui: TutorialOverlayUI
var _fail_popup: FailPopupUI
var _win_popup: WinPopupUI
var _settings_popup: SettingsPopupUI
var _shop_popup: ShopPopupUI
var _confirm_dialog: ConfirmDialogUI
var _fade_rect: ColorRect

var _level_data: LevelData
var _occlusion: OcclusionGraph
var _baskets: BasketController
var _tray: TrayController
var _hints: HintSystem
var _item_data_by_id: Dictionary = {} # instance_id -> PlacedItemData

var _flying_count: int = 0
var _basket_flights: Dictionary[int, int] = {}
var _swapping_count: int = 0
var _swap_pending: Dictionary = {} # slot_index -> bool
var _session_generation: int = 0
var _is_session_ended: bool = false
var _is_intro_locked: bool = false
var _is_transitioning: bool = false
var _has_made_move: bool = false
var _elapsed_time: float = 0.0
var _ftue_taps_done: int = 0
var _active_hint_item_id: int = -1

var _combo_count: int = 0
var _combo_timer: float = 0.0

const COMBO_WINDOW_SEC := 2.6


func _ready() -> void:
	AudioManager.start_room_music()
	_build_scene_tree()
	EventBus.coins_changed.connect(_on_coins_changed)
	EventBus.lives_changed.connect(_on_lives_changed)
	EconomyManager.life_timer_tick.connect(_on_lives_changed)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready() and _level_data != null:
		_refresh_header()
		_refresh_baskets_ui()
		_refresh_tray_ui()
		_toast.hide()
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		# Collections and payments are committed before their animations start.
		# A restored session settles any pending full baskets after the intro.
		if not _is_transitioning:
			_save_mid_level_session()


func _process(delta: float) -> void:
	if _is_session_ended or _is_intro_locked or _is_transitioning or _level_data == null:
		return
	if AdManager.is_ad_in_progress():
		return
	if _fail_popup.visible or _win_popup.visible or _settings_popup.visible or _shop_popup.visible or _confirm_dialog.visible:
		return
	_elapsed_time += delta

	if _combo_timer > 0.0:
		_combo_timer -= delta
		if _combo_timer <= 0.0:
			_combo_count = 0

	# Cập nhật vị trí bàn tay gợi ý theo thời gian thực khi người chơi pan/zoom phòng
	if _active_hint_item_id != -1:
		if not GameState.is_hints_enabled():
			_clear_active_hint()
		else:
			var active_item := _room_world.get_room_item(_active_hint_item_id)
			if active_item != null and not active_item.is_collected:
				_tutorial_ui.update_hand_target(_room_world.world_to_screen(active_item.global_position))
			else:
				_clear_active_hint()

	# Tự động gợi ý bằng bàn tay chỉ thẳng vào đồ vật khớp khi người chơi đợi lâu (bật/tắt trong Cài đặt)
	var can_hint := not _tutorial_ui.is_showing_tip() and not _room_world.camera.is_interacting() and _flying_count == 0 and _swapping_count == 0
	if _hints != null and _hints.tick(delta, GameState.is_hints_enabled(), can_hint):
		trigger_auto_hint_now()


func trigger_auto_hint_now() -> bool:
	## Kích hoạt ngay gợi ý trực quan: làm sáng vật phẩm khớp tốt nhất + hiện bàn tay chỉ thẳng vào vật đó.
	if _hints == null or _input_blocked() or not GameState.is_hints_enabled():
		return false
	var best_iid := _hints.find_best_hint_item(_item_data_by_id, _baskets, _occlusion, not _tray.is_one_slot_left())
	if best_iid == -1:
		return false
	var r_item := _room_world.get_room_item(best_iid)
	if r_item == null or r_item.is_collected:
		return false
	_clear_active_hint()
	r_item.set_hint_active(true)
	_active_hint_item_id = best_iid
	_room_world.focus_camera_on_world_pos(r_item.global_position)
	_tutorial_ui.point_hand_at(_room_world.world_to_screen(r_item.global_position))
	return true


func _clear_active_hint() -> void:
	if _active_hint_item_id == -1:
		return
	var item := _room_world.get_room_item(_active_hint_item_id)
	if item != null:
		item.set_hint_active(false)
	_active_hint_item_id = -1
	_tutorial_ui.hide_hand()


func _prepare_background(level_number: int) -> void:
	var profile := DifficultyCalculator.get_playliner_profile(level_number)
	_room_world.prepare_background(EndlessLevelProvider.catalog.room_blueprints[int(profile.room_index)])


func start_level(level_number: int, allow_resume: bool = true) -> void:
	if _victory_motion != null and _victory_motion.is_valid():
		_victory_motion.kill()
	_play_hud.position.y = 0.0
	_play_hud.modulate.a = 1.0
	_play_hud.show()
	_prepare_background(level_number)
	_session_generation += 1
	var gen := _session_generation
	_is_session_ended = false
	_is_intro_locked = true
	_has_made_move = false
	_flying_count = 0
	_basket_flights.clear()
	_swapping_count = 0
	_swap_pending.clear()
	for slot in _basket_slots_ui:
		slot.reset_motion()
	_elapsed_time = 0.0
	_ftue_taps_done = 0
	_active_hint_item_id = -1
	_combo_count = 0
	_combo_timer = 0.0

	for fx_child in _fx_layer.get_children():
		fx_child.queue_free()

	_fail_popup.hide_popup()
	_win_popup.hide_popup()
	_settings_popup.visible = false
	_shop_popup.visible = false
	_confirm_dialog.hide_dialog()
	_tutorial_ui.hide_all()
	for panel in [_toast, _coin_toast_pill]:
		UIMotion.stop(panel)
		panel.hide()
	_toast_priority = 0

	_level_data = EndlessLevelProvider.get_level(level_number)

	var catalog := EndlessLevelProvider.catalog
	var blueprint := catalog.get_room(_level_data.room_blueprint_id)

	_item_data_by_id.clear()
	for pi in _level_data.placed_items:
		_item_data_by_id[pi.instance_id] = pi

	_baskets = BasketController.new()
	_baskets.setup(_level_data)

	_tray = TrayController.new()
	_tray.setup(_level_data.base_tray_slots, _level_data.max_tray_slots)

	_hints = HintSystem.new()
	_occlusion = OcclusionGraph.new()

	# Thử khôi phục tiến độ dọn dở (Mid-Level Auto-Save & Resume)
	var resumed := false
	var active_filter: Dictionary = {}
	if allow_resume:
		var saved := SaveManager.load_active_session()
		if _can_resume_session(saved, level_number):
			if _baskets.restore_state(saved.get("baskets", {}) as Dictionary):
				_tray.restore_state(saved.get("tray", {}) as Dictionary)
				var active_placed: Array[PlacedItemData] = []
				var raw_ids: Variant = saved.get("active_item_ids", [])
				if raw_ids is Array:
					for raw_id in (raw_ids as Array):
						var iid := int(raw_id)
						if _item_data_by_id.has(iid):
							active_filter[iid] = true
							active_placed.append(_item_data_by_id[iid])
				# Đánh dấu sentinel -1 để RoomWorld luôn dùng filter ngay cả khi sàn còn 0 vật
				active_filter[-1] = true
				_occlusion.build(active_placed, catalog.items)
				_elapsed_time = maxf(0.0, float(saved.get("elapsed_time", 0.0)))
				_has_made_move = true
				resumed = true

	if not resumed:
		_occlusion.build(_level_data.placed_items, catalog.items)

	_room_world.camera.input_enabled = false
	_room_world.load_room(_level_data, blueprint, catalog, _occlusion, active_filter)

	_refresh_header()
	UIMotion.enter(_top_bar, 0.0, 0.97)
	UIMotion.enter(_basket_dock, 0.04, 0.96)
	UIMotion.enter(_tray_bar_ui, 0.08, 0.97)
	_refresh_baskets_ui()
	_refresh_tray_ui()
	if not resumed:
		_setup_ftue_for_level()

	# Khóa tap ngắn ~0.26s trong lúc vật phẩm pop-in đầu màn
	var intro_tw := create_tween()
	intro_tw.tween_interval(0.26)
	intro_tw.tween_callback(func() -> void:
		if gen != _session_generation:
			return
		_is_intro_locked = false
		if not _is_session_ended and not _settings_popup.visible and not _shop_popup.visible and not _fail_popup.visible and not _confirm_dialog.visible:
			_room_world.camera.input_enabled = true
			if resumed:
				_evaluate_post_move_state()
	)

	if resumed:
		_show_toast(tr("Welcome back! Continuing Level %d") % level_number, Color("#315681"))
	elif _level_data.difficulty_tier == LevelData.DifficultyTier.HARD or _level_data.difficulty_tier == LevelData.DifficultyTier.SUPER_HARD:
		_show_difficulty_intro_banner(_level_data.difficulty_tier)


func _transition_to_level(level_number: int, allow_resume: bool = true) -> void:
	if _is_transitioning:
		return
	_is_transitioning = true
	_room_world.camera.input_enabled = false
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	var tw := create_tween()
	var wipe: ShaderMaterial
	if _win_popup.visible:
		wipe = ShaderMaterial.new()
		wipe.shader = preload("res://shaders/victory_wipe.gdshader")
		_fade_rect.material = wipe
		_fade_rect.color = Color.WHITE
		tw.tween_method(func(t: float) -> void: wipe.set_shader_parameter("progress", t),
			0.0, 1.0, 0.30).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	else:
		tw.tween_property(_fade_rect, "color:a", 1.0, 0.15).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		start_level(level_number, allow_resume)
	)
	if wipe != null:
		tw.tween_method(func(t: float) -> void: wipe.set_shader_parameter("progress", t),
			1.0, 2.0, 0.32).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	else:
		tw.tween_property(_fade_rect, "color:a", 0.0, 0.17).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void:
		_fade_rect.material = null
		_fade_rect.color = Color(0.08, 0.06, 0.14, 0.0)
		_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_is_transitioning = false
	)


func _show_difficulty_intro_banner(tier: LevelData.DifficultyTier) -> void:
	var is_super := tier == LevelData.DifficultyTier.SUPER_HARD
	AudioManager.play_sfx(&"warning")
	_show_toast("SUPER HARD LEVEL!" if is_super else "HARD LEVEL!", Color("#C43554") if is_super else Color("#B45311"), 1.2, 1)


func _build_scene_tree() -> void:
	_room_world = RoomWorld.new()
	_room_world.name = "RoomWorld"
	add_child(_room_world)
	_room_world.item_picked.connect(_on_room_item_picked)
	_room_world.camera.gesture_started.connect(func() -> void:
		if _hints != null:
			_hints.reset_idle()
		if _active_hint_item_id != -1:
			_clear_active_hint()
	)

	_hud_layer = CanvasLayer.new()
	_hud_layer.name = "GameplayHUD"
	_hud_layer.layer = 10
	add_child(_hud_layer)

	_play_hud = Control.new()
	_play_hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_play_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(_play_hud)

	# Bố cục Responsive cho mọi tỷ lệ màn hình (9:20, 9:16, 3:4 Tablet) với Safe Area tự động
	var safe := UIThemeHelper.get_safe_margins(get_viewport())
	var safe_top := float(safe["top"])

	# Khung HUD trên tối giản chuẩn ảnh mẫu (Level X | Settings ⚙️ + 3 giỏ vàng cam + Khay 7 ô vàng cam; đáy màn hình trống 100%)
	var shade := TextureRect.new()
	shade.set_anchors_preset(Control.PRESET_TOP_WIDE)
	shade.offset_bottom = RoomCamera.HUD_HEIGHT + safe_top + 84.0
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fade := GradientTexture2D.new()
	fade.width = 4
	fade.height = 256
	fade.fill_to = Vector2.DOWN
	fade.gradient = Gradient.new()
	fade.gradient.offsets = PackedFloat32Array([0.0, 0.68, 1.0])
	fade.gradient.colors = PackedColorArray([Color("#331C28AD"), Color("#341D2988"), Color("#341D2900")])
	shade.texture = fade
	_play_hud.add_child(shade)

	var top_panel := PanelContainer.new()
	top_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	top_panel.offset_left = -516.0
	top_panel.offset_right = 516.0
	top_panel.offset_top = 0.0
	top_panel.offset_bottom = RoomCamera.HUD_HEIGHT + safe_top
	top_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var top_sb := StyleBoxEmpty.new()
	top_sb.content_margin_left = 12
	top_sb.content_margin_right = 12
	top_sb.content_margin_top = 12 + int(safe_top)
	top_sb.content_margin_bottom = 6
	top_panel.add_theme_stylebox_override("panel", top_sb)
	_play_hud.add_child(top_panel)

	var header_v := VBoxContainer.new()
	header_v.add_theme_constant_override("separation", 6)
	header_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_panel.add_child(header_v)

	# 1. Top Utility Bar tối giản tuyệt đối (chỉ Level X bên trái + nút Settings vàng cam cỡ lớn bên phải)
	_top_bar = HBoxContainer.new()
	_top_bar.add_theme_constant_override("separation", 12)
	_top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_v.add_child(_top_bar)

	var lv_pill := PanelContainer.new()
	lv_pill.name = "LevelPill"
	lv_pill.custom_minimum_size = Vector2(216.0, 74.0)
	lv_pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	lv_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lv_pill.add_theme_stylebox_override("panel", _make_pill(Color(0.24, 0.19, 0.22, 0.72), Color(1.0, 1.0, 1.0, 0.42), 2, 24))
	_top_bar.add_child(lv_pill)
	_level_badge = Label.new()
	_level_badge.text = tr("Level %d") % 1
	_level_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_level_badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UIThemeHelper.apply_game_label_style(_level_badge, 40, Color.WHITE, Color("#3B1C00"), 6, false)
	lv_pill.add_child(_level_badge)

	# Pill Trái tim chuẩn Circle Games: kích thước cố định 244x74 đủ chứa tim + MM:SS + dấu '+' tròn bằng chiều cao chữ giờ
	var lives_btn := UIMotion.TouchButton.new()
	lives_btn.name = "LivesPill"
	lives_btn.custom_minimum_size = Vector2(244.0, 74.0)
	lives_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	lives_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var lives_sb := _make_pill(Color("#FFF8EB"), Color("#FF9800"), 3, 24)
	lives_sb.content_margin_left = 10
	lives_sb.content_margin_right = 12
	lives_sb.content_margin_top = 4
	lives_sb.content_margin_bottom = 4
	for st in ["normal", "hover", "pressed", "disabled"]:
		lives_btn.add_theme_stylebox_override(st, lives_sb)
	lives_btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	lives_btn.pressed.connect(func() -> void:
		if _input_blocked():
			return
		AudioManager.play_sfx(&"click")
		_clear_active_hint()
		_hints.reset_idle()
		_room_world.camera.input_enabled = false
		_confirm_dialog.show_lives_info(func() -> void:
			if not _is_session_ended and not _is_intro_locked:
				_room_world.camera.input_enabled = true
		)
	)
	_top_bar.add_child(lives_btn)

	var lives_row := HBoxContainer.new()
	lives_row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lives_row.offset_left = 12.0
	lives_row.offset_right = -12.0
	lives_row.alignment = BoxContainer.ALIGNMENT_CENTER
	lives_row.add_theme_constant_override("separation", 8)
	lives_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lives_btn.add_child(lives_row)

	var heart_wrap := Control.new()
	heart_wrap.custom_minimum_size = Vector2(52.0, 48.0)
	heart_wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	heart_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lives_row.add_child(heart_wrap)

	var heart_ic := TextureRect.new()
	heart_ic.material = UIThemeHelper.icon_filter
	heart_ic.texture = preload("res://assets/sprites/ui/icon_heart_red.webp")
	heart_ic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	heart_ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	heart_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	heart_ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	heart_wrap.add_child(heart_ic)

	_lives_count_label = Label.new()
	_lives_count_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_lives_count_label.offset_top = -2.0
	_lives_count_label.text = "%d" % EconomyManager.lives
	_lives_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lives_count_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lives_count_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIThemeHelper.apply_game_label_style(_lives_count_label, 26, Color.WHITE, Color("#7F0000"), 5, false)
	heart_wrap.add_child(_lives_count_label)

	_lives_timer_label = Label.new()
	_lives_timer_label.custom_minimum_size = Vector2(88.0, 0.0)
	_lives_timer_label.text = "Full"
	_lives_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lives_timer_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lives_timer_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIThemeHelper.apply_game_label_style(_lives_timer_label, 30, Color("#6D3200"), Color.WHITE, 4, false)
	lives_row.add_child(_lives_timer_label)

	_lives_plus_badge = UIThemeHelper.make_green_plus_badge(36.0)
	_lives_plus_badge.visible = false
	lives_row.add_child(_lives_plus_badge)

	var top_spacer := Control.new()
	top_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_bar.add_child(top_spacer)

	var shop_btn := UIThemeHelper.make_shop_circle_button(120.0)
	shop_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	shop_btn.pressed.connect(func() -> void:
		if _input_blocked():
			return
		AudioManager.play_sfx(&"click")
		_clear_active_hint()
		_hints.reset_idle()
		_room_world.camera.input_enabled = false
		_shop_popup.open_popup(0)
	)
	_top_bar.add_child(shop_btn)

	var settings_btn := UIThemeHelper.make_settings_circle_button(120.0)
	settings_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	settings_btn.pressed.connect(func() -> void:
		if _input_blocked():
			return
		AudioManager.play_sfx(&"click")
		_clear_active_hint()
		_hints.reset_idle()
		_room_world.camera.input_enabled = false
		_settings_popup.open_popup(true, _has_made_move)
	)
	_top_bar.add_child(settings_btn)

	# Pill Coins ẩn mặc định — chỉ hiện thoáng 2.2s ở góc trên phải khi người chơi vừa chi/nhận Coins
	_coin_toast_pill = PanelContainer.new()
	_coin_toast_pill.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_coin_toast_pill.offset_left = 20.0
	_coin_toast_pill.offset_right = 232.0
	_coin_toast_pill.offset_top = 34.0 + safe_top
	_coin_toast_pill.offset_bottom = 108.0 + safe_top
	_coin_toast_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_coin_toast_pill.add_theme_stylebox_override("panel", _make_pill(Color("#FFF8EB"), Color("#FF9800"), 3, 22))
	_coin_toast_pill.visible = false
	_play_hud.add_child(_coin_toast_pill)
	var coin_h := HBoxContainer.new()
	coin_h.alignment = BoxContainer.ALIGNMENT_CENTER
	coin_h.add_theme_constant_override("separation", 8)
	_coin_toast_pill.add_child(coin_h)
	var coin_ic := TextureRect.new()
	coin_ic.material = UIThemeHelper.icon_filter
	coin_ic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	coin_ic.texture = UIThemeHelper.TEX_COIN
	coin_ic.custom_minimum_size = Vector2(54.0, 54.0)
	coin_ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	coin_ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	coin_h.add_child(coin_ic)
	_coins_badge = Label.new()
	_coins_badge.text = "%d" % EconomyManager.coins
	_coins_badge.add_theme_font_size_override("font_size", 36)
	_coins_badge.add_theme_color_override("font_color", Color("#6D3200"))
	coin_h.add_child(_coins_badge)

	# 2. Basket Dock (3 giỏ vàng cam: 2 mở + 1 khóa)
	_basket_dock = HBoxContainer.new()
	_basket_dock.alignment = BoxContainer.ALIGNMENT_CENTER
	_basket_dock.add_theme_constant_override("separation", 18)
	header_v.add_child(_basket_dock)

	for i in range(3):
		var slot_ui := BasketSlotUI.new(i)
		slot_ui.fill_pressed.connect(_on_fill_basket_pressed)
		slot_ui.unlock_pressed.connect(_on_unlock_basket_pressed)
		_basket_dock.add_child(slot_ui)
		_basket_slots_ui.append(slot_ui)

	# 3. Holding Tray Bar (5 ô mở + 2 ô khóa + Overflow Box badge)
	_tray_bar_ui = TrayBarUI.new()
	_tray_bar_ui.unlock_slot_pressed.connect(_on_unlock_tray_slot_pressed)
	header_v.add_child(_tray_bar_ui)

	# Lớp hiệu ứng bay trên HUD (Auto-Transfer từ Tray / Overflow Box lên Giỏ)
	_fx_layer = Control.new()
	_fx_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fx_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(_fx_layer)

	# A single notification below the tray keeps warnings readable during a combo.
	_toast = PanelContainer.new()
	_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast.offset_top = RoomCamera.HUD_HEIGHT + safe_top + 12.0
	_toast.offset_bottom = _toast.offset_top + 94.0
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast.hide()
	_hud_layer.add_child(_toast)
	_toast_label = Label.new()
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UIThemeHelper.apply_game_label_style(_toast_label, 40, Color.WHITE, Color("#391D20"), 8, false)
	_toast.add_child(_toast_label)

	# Overlays & Popups
	_tutorial_ui = TutorialOverlayUI.new()
	_tutorial_ui.tip_hidden.connect(_clear_active_hint)
	_hud_layer.add_child(_tutorial_ui)

	_fail_popup = FailPopupUI.new()
	_fail_popup.play_on_3_pressed.connect(_on_play_on_3)
	_fail_popup.play_on_1_pressed.connect(_on_play_on_1)
	_fail_popup.give_up_pressed.connect(_on_give_up)
	_fail_popup.retry_pressed.connect(_on_retry_after_fail)
	_fail_popup.shop_requested.connect(func() -> void:
		_shop_popup.open_popup(1)
	)
	_hud_layer.add_child(_fail_popup)

	_win_popup = WinPopupUI.new()
	_win_popup.advance_requested.connect(func() -> void:
		_transition_to_level(_level_data.level_number + 1)
	)
	_hud_layer.add_child(_win_popup)

	_settings_popup = SettingsPopupUI.new()
	_settings_popup.resume_pressed.connect(func() -> void:
		if not _is_session_ended and not _is_intro_locked:
			_room_world.camera.input_enabled = true
	)
	_settings_popup.restart_pressed.connect(_on_settings_restart_pressed)
	_hud_layer.add_child(_settings_popup)

	_confirm_dialog = ConfirmDialogUI.new()
	_confirm_dialog.shop_requested.connect(func() -> void:
		_shop_popup.open_popup(1)
	)
	_hud_layer.add_child(_confirm_dialog)

	_shop_popup = ShopPopupUI.new()
	_shop_popup.closed.connect(func() -> void:
		if _fail_popup.visible:
			_fail_popup.refresh_balance()
		elif _is_session_ended and not _win_popup.visible and not _is_transitioning:
			# A life may have regenerated while the refill shop was open.
			show_out_of_lives_gate()
		elif not _is_session_ended and not _is_intro_locked and not _settings_popup.visible and not _win_popup.visible and not _confirm_dialog.visible:
			_room_world.camera.input_enabled = true
	)
	_hud_layer.add_child(_shop_popup)

	# Lớp chuyển cảnh mượt giữa các màn (Next Level / Retry / Restart)
	_fade_rect = ColorRect.new()
	_fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade_rect.color = Color(0.08, 0.06, 0.14, 0.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(_fade_rect)


func _input_blocked() -> bool:
	# Reserve the final move immediately. Flights and automatic transfers
	# still settle before deciding whether the player needs a rescue.
	return (_level_data == null or _is_session_ended or _is_intro_locked or _is_transitioning or not _room_world.camera.input_enabled
		or AdManager.is_ad_in_progress()
		or _tray.is_full() or _room_world.room_items.is_empty()
		or _fail_popup.visible or _win_popup.visible or _settings_popup.visible or _shop_popup.visible or _confirm_dialog.visible)


func _on_room_item_picked(instance_id: int) -> void:
	if _input_blocked():
		return
	var r_item := _room_world.get_room_item(instance_id)
	if r_item == null or r_item.is_collected:
		return

	_hints.reset_idle()
	_clear_active_hint()

	# 1. Kiểm tra che khuất (Occlusion Rule chuẩn Tidy Room)
	if not _occlusion.is_free(instance_id):
		var blockers := _occlusion.get_blockers(instance_id)
		r_item.play_blocked_feedback(_fx_layer)
		for bid in blockers:
			var bnode := _room_world.get_room_item(bid)
			if bnode != null:
				bnode.play_blocker_flash()
		AudioManager.play_sfx(&"blocked")
		AudioManager.trigger_haptic(24)
		if _level_data.level_number <= 3:
			_tutorial_ui.show_tip("Something is on top! Clear upper items first.", 2.6)
		return

	_has_made_move = true
	var pi: PlacedItemData = _item_data_by_id[instance_id]
	_room_world.remove_free_item(_occlusion, instance_id)
	_room_world.remove_room_item_ref(instance_id)

	# 2. Kiểm tra có khớp giỏ nào đang mở (và không đang chạy hiệu ứng đổi giỏ) không
	var match_slot := _baskets.find_matching_slot(pi.category_id)
	if match_slot != -1 and not _swap_pending.get(match_slot, false):
		_combo_count += 1
		_combo_timer = COMBO_WINDOW_SEC
		var cat_def := EndlessLevelProvider.catalog.get_category(pi.category_id)
		var sil_group: int = cat_def.silhouette_group if cat_def != null else int(CategoryDef.SilhouetteGroup.ROUND)
		AudioManager.play_item_pickup_sfx(sil_group, _combo_count)
		AudioManager.trigger_haptic(14)
		if _combo_count >= 3:
			_show_combo_banner(_combo_count)

		var target_screen := _basket_slots_ui[match_slot].get_drop_target_screen_pos()
		_spawn_room_item_fly_to_hud(r_item, target_screen, _begin_basket_flight(match_slot))
		_advance_ftue_on_tap()
		return

	# 3. Không khớp giỏ nào -> Đưa vào Holding Tray
	_combo_count = 0
	_combo_timer = 0.0
	var tray_slot_idx := _tray.add_item(pi.instance_id, pi.item_id, pi.category_id)
	var warn_on_arrival := _tray.is_one_slot_left()
	AudioManager.play_sfx(&"pop_tray")
	AudioManager.trigger_haptic(12)

	var tray_screen := _tray_bar_ui.get_slot_screen_pos(tray_slot_idx)
	_spawn_room_item_fly_to_hud(r_item, tray_screen, func() -> void:
		_refresh_tray_ui()
		if warn_on_arrival and _tray.is_one_slot_left():
			_show_one_slot_warning()
		_evaluate_post_move_state()
	)
	_advance_ftue_on_tap()


func _begin_basket_flight(slot_index: int, auto_transfer: bool = false) -> Callable:
	# Commit immediately for saving, but wait for each basket's own last
	# arrival before swapping it. Flights to other baskets can continue.
	_baskets.collect_into_slot(slot_index)
	_basket_flights[slot_index] = _basket_flights.get(slot_index, 0) + 1
	return _on_basket_arrival.bind(slot_index, auto_transfer)


func _on_basket_arrival(slot_index: int, auto_transfer: bool) -> void:
	_basket_flights[slot_index] -= 1
	if auto_transfer:
		AudioManager.play_sfx(&"auto_transfer")
	_refresh_baskets_ui()
	if _basket_flights[slot_index] == 0 and _baskets.is_slot_completed(slot_index):
		_check_basket_completion(slot_index)
	else:
		_basket_slots_ui[slot_index].play_collect_bounce()
	_evaluate_post_move_state()


func _check_basket_completion(slot_index: int) -> void:
	if _swap_pending.get(slot_index, false):
		return
	if not _baskets.is_slot_completed(slot_index):
		return
	_swap_pending[slot_index] = true
	_swapping_count += 1
	var gen := _session_generation
	AudioManager.play_sfx(&"basket_done")

	_basket_slots_ui[slot_index].play_complete_swap_anim(func() -> void:
		if gen != _session_generation:
			return
		_swap_pending.erase(slot_index)
		_swapping_count = maxi(0, _swapping_count - 1)
		_baskets.advance_slot(slot_index)
		_refresh_baskets_ui()
		_run_auto_transfer()
		_evaluate_post_move_state()
	)


func _run_auto_transfer() -> void:
	## Hút tự động mọi item khớp từ Hộp Vàng Overflow & Holding Tray bay thật lên Giỏ mới mở!
	var any_transferred := false
	var stagger_idx := 0

	for st in _baskets.slots:
		if not st.is_active() or st.is_full() or _swap_pending.get(st.slot_index, false):
			continue
		var pulled := _tray.extract_matching_items(st.order.category_id, st.remaining())
		if pulled.is_empty():
			continue
		any_transferred = true
		var target_screen := _basket_slots_ui[st.slot_index].get_drop_target_screen_pos()
		var target_slot_idx := st.slot_index

		for entry in pulled:
			var src_kind := String(entry["source"])
			var src_idx := int(entry["source_index"])
			var start_screen := _tray_bar_ui.get_overflow_screen_pos() if src_kind == "overflow" else _tray_bar_ui.get_slot_screen_pos(src_idx)
			var item_id: StringName = entry.get("item_id", &"")

			var delay := float(stagger_idx) * 0.06
			stagger_idx += 1
			_spawn_hud_fly_sprite(item_id, start_screen, target_screen, delay, _begin_basket_flight(target_slot_idx, true))

		_refresh_tray_ui()

	if any_transferred:
		if _level_data.level_number == 3:
			_tutorial_ui.show_tip("Awesome! Tray items jump into matching baskets automatically!", 3.2)


func _spawn_room_item_fly_to_hud(r_item: RoomItem, target_screen: Vector2, on_arrived: Callable, delay_sec: float = 0.0) -> void:
	## Chuyển vật phẩm từ RoomWorld lên _fx_layer (trên cùng _hud_layer, trước cả Khay và 3 Hộp đồ)
	## và bay theo quỹ đạo Quadratic Bézier vồng phía trước rồi rơi gọn vào miệng hộp/ô khay.
	var gen := _session_generation
	_flying_count += 1

	var start_screen := _room_world.world_to_screen(r_item.global_position)
	var cam_zoom := _room_world.camera.zoom.x if _room_world != null and _room_world.camera != null else 1.0
	var idef := r_item.item_def
	var screen_sz := (idef.get_effective_size() * r_item.scale * cam_zoom) if idef != null else Vector2(96.0, 96.0)
	var start_rot := r_item.rotation_degrees

	r_item.is_collected = true
	r_item.set_hint_active(false)
	r_item.queue_free()

	var icon := TextureRect.new()
	icon.material = UIThemeHelper.icon_filter
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.texture = idef.texture if idef != null else null
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size = screen_sz
	icon.pivot_offset = screen_sz * 0.5
	icon.position = start_screen - screen_sz * 0.5
	icon.rotation_degrees = start_rot
	icon.scale = Vector2.ONE
	_fx_layer.add_child(icon)
	r_item.move_drape_to_icon(icon)

	var dx := target_screen.x - start_screen.x
	var mid := Vector2(
		(start_screen.x + target_screen.x) * 0.5 + clampf(-dx * 0.14, -65.0, 65.0),
		minf(start_screen.y, target_screen.y) - 110.0
	)
	var kick_rot := start_rot + 12.0

	var tw := icon.create_tween()
	if delay_sec > 0.0:
		tw.tween_interval(delay_sec)
	# Pha bật (0.05s): Squash (1.14, 0.86) + nghiêng +12°
	tw.tween_property(icon, "scale", Vector2(1.14, 0.86), 0.05)
	tw.parallel().tween_property(icon, "rotation_degrees", kick_rot, 0.05)
	# Pha bay (0.34s, Quadratic Bézier): phóng nổi phía trước (1.0 -> 1.24) rồi thu gọn vào miệng hộp (1.24 -> 0.44)
	tw.tween_method(
		func(t: float) -> void:
			var a := start_screen.lerp(mid, t)
			var b := mid.lerp(target_screen, t)
			var pos := a.lerp(b, t)
			icon.position = pos - screen_sz * 0.5
			var s := lerpf(1.0, 1.24, t * 2.0) if t < 0.5 else lerpf(1.24, 0.44, (t - 0.5) * 2.0)
			icon.scale = Vector2(s, s)
			icon.rotation_degrees = lerpf(kick_rot, 0.0, t),
		0.0,
		1.0,
		0.34
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func() -> void:
		if is_instance_valid(icon):
			icon.queue_free()
		if gen != _session_generation:
			return
		_flying_count = maxi(0, _flying_count - 1)
		if on_arrived.is_valid():
			on_arrived.call()
	)


func _spawn_hud_fly_sprite(item_id: StringName, from_screen: Vector2, to_screen: Vector2, delay_sec: float, on_arrived: Callable) -> void:
	## Tạo sprite bay parabol mượt trên HUD từ Tray / Overflow Box lên miệng Giỏ.
	var gen := _session_generation
	_flying_count += 1
	var idef := EndlessLevelProvider.catalog.get_item(item_id)
	var icon := TextureRect.new()
	icon.material = UIThemeHelper.icon_filter
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.texture = idef.texture if idef != null else null
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var icon_sz := Vector2(82.0, 82.0)
	icon.size = icon_sz
	icon.pivot_offset = icon_sz * 0.5
	icon.position = from_screen - icon_sz * 0.5
	icon.scale = Vector2(0.88, 0.88)
	_fx_layer.add_child(icon)

	var mid := (from_screen + to_screen) * 0.5 + Vector2(0.0, -78.0)
	var tw := icon.create_tween()
	if delay_sec > 0.0:
		tw.tween_interval(delay_sec)
	tw.tween_method(
		func(t: float) -> void:
			var a := from_screen.lerp(mid, t)
			var b := mid.lerp(to_screen, t)
			var pos := a.lerp(b, t)
			icon.position = pos - icon_sz * 0.5
			var s := lerpf(1.12, 0.52, t)
			icon.scale = Vector2(s, s),
		0.0,
		1.0,
		0.24
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func() -> void:
		icon.queue_free()
		if gen != _session_generation:
			return
		_flying_count = maxi(0, _flying_count - 1)
		if on_arrived.is_valid():
			on_arrived.call()
	)


func _evaluate_post_move_state() -> void:
	## Grace Check: chỉ chốt Thắng hoặc Thua khi toàn bộ item đang bay và hiệu ứng đổi giỏ đã xong.
	if _is_session_ended or _flying_count > 0 or _swapping_count > 0:
		return
	# The last arrival can belong to another basket or the tray. Also repair
	# sessions saved with a full basket that never started its swap.
	for slot in _baskets.slots:
		if slot.is_active() and slot.is_full():
			_check_basket_completion(slot.slot_index)
	if _swapping_count > 0:
		return
	if _baskets.is_all_completed():
		_trigger_victory()
		return
	_save_mid_level_session()
	if _tray.is_full():
		_trigger_fail_popup()


func _on_fill_basket_pressed(slot_index: int) -> void:
	if _input_blocked() or _flying_count > 0 or _swapping_count > 0:
		return
	if _swap_pending.get(slot_index, false):
		return
	var st := _baskets.get_slot_state(slot_index)
	if st == null or not st.is_active() or st.is_full():
		return

	if EconomyManager.spend_coins(EconomyManager.COST_FILL_BASKET):
		_execute_fill_basket(slot_index)
		return

	_request_rewarded_ad("fill_basket", func() -> void:
		_execute_fill_basket(slot_index)
	)


func _execute_fill_basket(slot_index: int) -> void:
	if _is_session_ended or _fail_popup.visible or _win_popup.visible or _swap_pending.get(slot_index, false):
		return
	var st := _baskets.get_slot_state(slot_index)
	if st == null or not st.is_active() or st.is_full():
		return

	_hints.reset_idle()
	_clear_active_hint()
	_has_made_move = true
	AudioManager.play_sfx(&"basket_done")
	var cat_id := st.order.category_id
	var needed := st.remaining()
	var target_screen := _basket_slots_ui[slot_index].get_drop_target_screen_pos()

	# 1. Hút từ Overflow Box & Tray trước (bay thật lên giỏ)
	var pulled := _tray.extract_matching_items(cat_id, needed)
	var pull_idx := 0
	for entry in pulled:
		var src_kind := String(entry["source"])
		var src_idx := int(entry["source_index"])
		var start_screen := _tray_bar_ui.get_overflow_screen_pos() if src_kind == "overflow" else _tray_bar_ui.get_slot_screen_pos(src_idx)
		var item_id: StringName = entry.get("item_id", &"")
		_spawn_hud_fly_sprite(item_id, start_screen, target_screen, float(pull_idx) * 0.05, _begin_basket_flight(slot_index))
		pull_idx += 1
	needed = st.remaining()
	_refresh_tray_ui()

	# 2. Hút phần còn lại trực tiếp từ phòng (kể cả vật đang bị chôn sâu!)
	var room_matches: Array[int] = []
	for iid in _item_data_by_id.keys():
		if room_matches.size() >= needed:
			break
		if not _occlusion.is_active(int(iid)):
			continue
		var pi: PlacedItemData = _item_data_by_id[iid]
		if pi.category_id == cat_id:
			room_matches.append(int(iid))

	var room_pull_idx := 0
	for iid in room_matches:
		_occlusion.remove_item(iid)
		var r_item := _room_world.get_room_item(iid)
		if r_item != null:
			_room_world.remove_room_item_ref(iid)
			_spawn_room_item_fly_to_hud(r_item, target_screen, _begin_basket_flight(slot_index), float(room_pull_idx) * 0.04)
			room_pull_idx += 1
		else:
			_baskets.collect_into_slot(slot_index)
	if not room_matches.is_empty():
		_room_world.sync_occlusion_visuals(_occlusion)
	# Persist both the fill and its cost before the flight animations finish.
	_save_mid_level_session()
	if _flying_count == 0:
		_refresh_baskets_ui()
		_check_basket_completion(slot_index)
		_evaluate_post_move_state()


func _restore_camera_input_if_playable() -> void:
	if _room_world == null or _room_world.camera == null:
		return
	if _is_session_ended or _is_intro_locked or _is_transitioning or AdManager.is_ad_in_progress():
		return
	if _fail_popup.visible or _win_popup.visible or _settings_popup.visible or _shop_popup.visible or _confirm_dialog.visible:
		return
	_room_world.camera.input_enabled = true


func _request_rewarded_ad(placement: String, on_granted: Callable) -> void:
	if not AdManager.is_rewarded_ready():
		_show_toast("Loading ad...", Color("#2C6E8A"), 1.2, 1)
	var gen := _session_generation
	if _room_world != null and _room_world.camera != null:
		_room_world.camera.input_enabled = false
	var started := AdManager.show_rewarded(placement, func() -> void:
		if gen != _session_generation:
			return
		_restore_camera_input_if_playable()
		if _is_session_ended or _fail_popup.visible or _win_popup.visible:
			return
		on_granted.call()
	, func(reason: String) -> void:
		if gen != _session_generation:
			return
		_restore_camera_input_if_playable()
		_on_rewarded_ad_not_completed(reason)
	)
	if not started:
		_restore_camera_input_if_playable()


func _on_rewarded_ad_not_completed(reason: String) -> void:
	if _is_session_ended:
		return
	if reason == "dismissed":
		_show_toast("Watch the full video to get the reward.")
	else:
		_show_toast("Ad not ready. Please try again.")


func _on_unlock_basket_pressed() -> void:
	if _input_blocked() or _flying_count > 0 or _swapping_count > 0:
		return
	if not _baskets.can_unlock_extra_basket():
		_refresh_baskets_ui()
		return
	_request_rewarded_ad("unlock_basket", _execute_unlock_basket)


func _execute_unlock_basket() -> void:
	if _is_session_ended or _fail_popup.visible or _win_popup.visible:
		return
	if not _baskets.can_unlock_extra_basket():
		_refresh_baskets_ui()
		return
	var unlocked_idx := _baskets.unlock_extra_basket()
	if unlocked_idx != -1:
		_hints.reset_idle()
		_clear_active_hint()
		_has_made_move = true
		AudioManager.play_sfx(&"basket_done")
		_refresh_baskets_ui()
		_run_auto_transfer()
		_evaluate_post_move_state()


func _on_unlock_tray_slot_pressed(slot_index: int) -> void:
	if _input_blocked() or _flying_count > 0 or _swapping_count > 0 or not _tray.can_unlock_slot(slot_index):
		return
	_request_rewarded_ad("unlock_tray_slot", func() -> void:
		_execute_unlock_tray_slot(slot_index)
	)


func _execute_unlock_tray_slot(slot_index: int) -> void:
	if _is_session_ended or _fail_popup.visible or _win_popup.visible:
		return
	if not _tray.can_unlock_slot(slot_index) or not _tray.unlock_extra_slot(slot_index):
		return
	_hints.reset_idle()
	_clear_active_hint()
	_has_made_move = true
	AudioManager.play_sfx(&"pop_match")
	_refresh_tray_ui()
	_save_mid_level_session()


func _trigger_fail_popup() -> void:
	if _fail_popup.visible or _is_session_ended:
		return
	_clear_active_hint()
	_room_world.camera.input_enabled = false
	AudioManager.play_sfx(&"fail")
	_fail_popup.show_fail(_tray.get_snapshot(), EndlessLevelProvider.catalog)
	if not EconomyManager.can_afford(EconomyManager.COST_PLAY_ON_1_SLOT):
		_on_give_up()


func _on_play_on_3() -> void:
	if _is_session_ended or not _tray.is_full() or not EconomyManager.spend_coins(EconomyManager.COST_PLAY_ON_3_SLOTS):
		return
	_tray.clear_slots_to_overflow(3)
	_resume_after_play_on()


func _on_play_on_1() -> void:
	if _is_session_ended or not _tray.is_full() or not EconomyManager.spend_coins(EconomyManager.COST_PLAY_ON_1_SLOT):
		return
	_tray.clear_slots_to_overflow(1)
	_resume_after_play_on()


func _resume_after_play_on() -> void:
	_fail_popup.hide_popup()
	_hints.reset_idle()
	_room_world.camera.input_enabled = true
	AudioManager.play_sfx(&"basket_done")
	_refresh_tray_ui()
	_run_auto_transfer()
	_evaluate_post_move_state()


func _on_give_up() -> void:
	_confirm_dialog.show_lose_life_confirm(
		"Give Up?",
		"If you give up now, you will lose 1 Life and reset your Win Streak!",
		"Give Up (-1 Life)",
		"Keep Playing",
		func() -> void:
			_is_session_ended = true
			SaveManager.clear_active_session()
			GameState.reset_win_streak()
			EconomyManager.consume_life()
			_fail_popup.show_try_again(_level_data.level_number)
	)


func _on_retry_after_fail() -> void:
	AudioManager.play_sfx(&"click")
	SaveManager.clear_active_session()
	_try_start_or_out_of_lives(_level_data.level_number, false)


func _on_settings_restart_pressed() -> void:
	if not _has_made_move:
		SaveManager.clear_active_session()
		_transition_to_level(_level_data.level_number, false)
		return
	_confirm_dialog.show_lose_life_confirm(
		"Restart Level?",
		"Restarting after making moves will cost 1 Life and reset your Win Streak!",
		"Restart (-1 Life)",
		"Keep Playing",
		func() -> void:
			SaveManager.clear_active_session()
			GameState.reset_win_streak()
			EconomyManager.consume_life()
			_try_start_or_out_of_lives(_level_data.level_number, false),
		func() -> void:
			if not _is_session_ended and not _is_intro_locked:
				_room_world.camera.input_enabled = true
	)


func show_out_of_lives_gate() -> void:
	if _level_data != null:
		_try_start_or_out_of_lives(_level_data.level_number, false)


func _try_start_or_out_of_lives(level_number: int, allow_resume: bool = false) -> void:
	EconomyManager.refresh_life_regeneration()
	if EconomyManager.lives <= 0:
		_is_session_ended = true
		_clear_active_hint()
		_room_world.camera.input_enabled = false
		_confirm_dialog.show_out_of_lives(
			func() -> void:
				_transition_to_level(level_number, allow_resume),
			func() -> void:
				_fail_popup.show_try_again(level_number)
		)
		return
	_transition_to_level(level_number, allow_resume)


func _trigger_victory() -> void:
	if _is_session_ended:
		return
	_is_session_ended = true
	_clear_active_hint()
	_room_world.camera.input_enabled = false
	_tutorial_ui.hide_all()
	_toast.hide()
	AudioManager.play_sfx(&"win")

	# Zoom-out mượt về toàn cảnh căn phòng sạch sẽ chuẩn Tidy Room!
	_room_world.camera.reset_view(true, 0.36, true)

	var victory_meta := GameState.mark_level_cleared(
		_level_data.level_number,
		_level_data.room_blueprint_id,
		_elapsed_time
	)
	var base_reward := EconomyManager.get_reward_for_tier(_level_data.difficulty_tier)
	var bonus_pct := int(victory_meta.get("streak_bonus_pct", 0))
	var reward := int(round(float(base_reward) * (1.0 + float(bonus_pct) / 100.0)))
	EconomyManager.add_coins(reward)
	if bonus_pct > 0:
		AudioManager.play_sfx(&"streak")

	EndlessLevelProvider.ensure_lookahead(_level_data.level_number + 1)
	_prepare_background(_level_data.level_number + 1)

	_victory_motion = create_tween()
	_victory_motion.tween_property(_play_hud, "position:y", -180.0, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_victory_motion.parallel().tween_property(_play_hud, "modulate:a", 0.0, 0.24)
	_victory_motion.tween_callback(_play_hud.hide)
	_victory_motion.tween_callback(_room_world.play_victory_sheen)
	_victory_motion.tween_interval(0.46)
	_victory_motion.tween_callback(_win_popup.show_win.bind(reward))


func _setup_ftue_for_level() -> void:
	match _level_data.tutorial_step_type:
		"tap_basic":
			_tutorial_ui.show_tip("Tap matching items to fill the baskets above!")
			_point_hand_to_first_matching_item()
		"occlusion_zoom":
			_tutorial_ui.show_tip("Pinch to zoom & drag to pan. Clear top items first!")
		"tray_autotransfer":
			_tutorial_ui.show_tip("Items that don't match wait in the Tray until needed.")
		"boosters_intro":
			_tutorial_ui.show_tip("Tip: Tap 'Fill' on a basket to collect its items instantly!")
		_:
			_tutorial_ui.hide_all()


func _point_hand_to_first_matching_item() -> void:
	if _is_session_ended or not _tutorial_ui.is_showing_tip() or not GameState.is_hints_enabled():
		return
	if _level_data.tutorial_step_type != "tap_basic" or _ftue_taps_done >= 3:
		return
	var free_ids := _occlusion.get_all_free_ids()
	# Prefer an item already inside the usable viewport before moving the camera.
	var cam := _room_world.camera
	var available := get_viewport().get_visible_rect().size
	var visible_ids: Array[int] = []
	for iid in free_ids:
		var data: PlacedItemData = _item_data_by_id[iid]
		var pt := (data.position - cam.position) * cam.zoom + available * 0.5
		if cam.is_visible_target(pt):
			visible_ids.append(iid)
	var best := LevelSolver._pick_best_matching_free_item(visible_ids, _item_data_by_id, _baskets, _occlusion)
	if best == -1:
		best = LevelSolver._pick_best_matching_free_item(free_ids, _item_data_by_id, _baskets, _occlusion)
	if best != -1:
		var node := _room_world.get_room_item(best)
		if node != null:
			_clear_active_hint()
			_active_hint_item_id = best
			_room_world.camera.reveal_hint(node.global_position, _ftue_taps_done == 0)
			node.set_hint_active(true)
			_tutorial_ui.point_hand_at(_room_world.world_to_screen(node.global_position))


func _advance_ftue_on_tap() -> void:
	_ftue_taps_done += 1
	if _level_data.tutorial_step_type == "tap_basic":
		if _ftue_taps_done < 3:
			call_deferred("_point_hand_to_first_matching_item")
		else:
			_tutorial_ui.hide_all()


func _show_combo_banner(combo: int) -> void:
	var label_txt := tr("COMBO x%d  •  NICE!") % combo
	if combo >= 8:
		label_txt = tr("COMBO x%d  •  SUPER TIDY!") % combo
	elif combo >= 5:
		label_txt = tr("COMBO x%d  •  GREAT!") % combo
	_show_toast(label_txt, Color("#127A69"), 0.9, 1)


func _can_resume_session(saved: Dictionary, level_number: int) -> bool:
	if saved.is_empty():
		return false
	if int(saved.get("version", -1)) != EndlessLevelProvider.GENERATOR_VERSION:
		return false
	if int(saved.get("level_number", -1)) != level_number:
		return false
	if int(saved.get("generation_seed", -1)) != _level_data.generation_seed:
		return false
	if not (saved.get("baskets", null) is Dictionary) or not (saved.get("tray", null) is Dictionary):
		return false
	return saved.get("active_item_ids", null) is Array


func _save_mid_level_session() -> void:
	if _level_data == null or not _has_made_move or _is_session_ended:
		return
	if _baskets == null or _tray == null or _occlusion == null:
		return
	var active_ids: Array[int] = []
	for pi in _level_data.placed_items:
		if _occlusion.is_active(pi.instance_id):
			active_ids.append(pi.instance_id)
	var total := maxi(1, _level_data.placed_items.size())
	var progress_pct := clampf(float(total - active_ids.size()) / float(total) * 100.0, 0.0, 100.0)
	SaveManager.save_active_session({
		"version": EndlessLevelProvider.GENERATOR_VERSION,
		"level_number": _level_data.level_number,
		"generation_seed": _level_data.generation_seed,
		"elapsed_time": snappedf(_elapsed_time, 0.1),
		"progress_pct": snappedf(progress_pct, 0.1),
		"active_item_ids": active_ids,
		"baskets": _baskets.serialize_state(),
		"tray": _tray.serialize_state(),
	})


func _show_one_slot_warning() -> void:
	AudioManager.play_sfx(&"warning")
	_show_toast("One slot left!")


func _show_toast(msg: String, color: Color = Color("#B53248"), seconds: float = 1.6, priority: int = 2) -> void:
	if _toast.visible and priority < _toast_priority:
		return
	_toast_priority = priority
	msg = tr(msg)
	_toast_label.text = msg
	var width := UIThemeHelper.FONT_DISPLAY.get_string_size(msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
	var half := clampf(width * 0.5 + 48.0, 198.0, 470.0)
	_toast.offset_left = -half
	_toast.offset_right = half
	_toast.add_theme_stylebox_override("panel", UIThemeHelper.make_game_banner_style(color, Color("#FFF4CB"), 46, 34, 14))
	UIMotion.toast(_toast, seconds)


func _refresh_header() -> void:
	_level_badge.text = tr("Level %d") % _level_data.level_number
	_coins_badge.text = "%d" % EconomyManager.coins
	_refresh_lives_pill(true)


func _refresh_lives_pill(force: bool = false) -> void:
	if _lives_count_label == null or _lives_timer_label == null:
		return
	var lives := EconomyManager.lives
	var sec := EconomyManager.get_seconds_to_next_life()
	if not force and lives == _last_lives_cnt and sec == _last_lives_sec:
		return
	_last_lives_cnt = lives
	_last_lives_sec = sec
	_lives_count_label.text = "%d" % lives
	var is_full := lives >= EconomyManager.MAX_LIVES
	if is_full:
		_lives_timer_label.text = "Full"
	else:
		_lives_timer_label.text = "%02d:%02d" % [sec / 60, sec % 60]
	if _lives_plus_badge != null:
		_lives_plus_badge.visible = not is_full


func _on_lives_changed(_new_lives: int = 0) -> void:
	_refresh_lives_pill()
	if _confirm_dialog != null and _confirm_dialog.visible:
		_confirm_dialog.refresh_lives_view()
	if _fail_popup != null and _fail_popup.visible:
		_fail_popup.refresh_try_again_lives()


func _refresh_baskets_ui() -> void:
	var snap := _baskets.get_snapshot()
	var can_unlock := _baskets.can_unlock_extra_basket()
	for i in range(mini(snap.size(), _basket_slots_ui.size())):
		snap[i]["collected"] -= _basket_flights.get(i, 0)
		_basket_slots_ui[i].update_view(snap[i], can_unlock)


func _refresh_tray_ui() -> void:
	var snap := _tray.get_snapshot()
	_tray_bar_ui.update_view(snap, EndlessLevelProvider.catalog)


func _on_coins_changed(new_coins: int) -> void:
	for slot in _basket_slots_ui:
		slot.refresh_fill_price()
	if _coins_badge != null:
		_coins_badge.text = "%d" % new_coins
	if _coin_toast_pill != null and is_inside_tree() and not _is_session_ended:
		UIMotion.toast(_coin_toast_pill, 1.9)


static func _make_pill(fill_col: Color, border_col: Color, bw: int, radius: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill_col
	sb.border_color = border_col
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.corner_detail = 16
	sb.anti_aliasing = true
	sb.anti_aliasing_size = 1.5
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb
