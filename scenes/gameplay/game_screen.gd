class_name GameScreen
extends Node
## Màn hình chơi chính kết hợp RoomWorld (Node2D) + GameplayHUD (CanvasLayer) chuẩn bố cục Portrait 9:16.
## Triển khai 100% cơ chế Tidy Room: Occlusion, BasketQueue (2+1), Holding Tray (5+2), Auto-Transfer,
## Fill Booster, Overflow Box (Play On), Hold to see the room, Idle Auto-Hint và FTUE Lv 1-5.

var _room_world: RoomWorld
var _hud_layer: CanvasLayer
var _top_bar: HBoxContainer
var _level_badge: Label
var _tier_badge: Label
var _coin_toast_pill: PanelContainer
var _coins_badge: Label
var _coin_toast_tween: Tween
var _basket_dock: HBoxContainer
var _basket_slots_ui: Array[BasketSlotUI] = []
var _tray_bar_ui: TrayBarUI
var _fx_layer: Control
var _intro_banner: PanelContainer
var _intro_banner_label: Label
var _combo_banner: PanelContainer
var _combo_banner_label: Label
var _warning_toast: PanelContainer
var _warning_toast_label: Label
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
var _combo_tween: Tween = null
var _toast_tween: Tween = null
var _undo_stack: Array[int] = []

const COMBO_WINDOW_SEC := 2.6


func _ready() -> void:
	_build_scene_tree()
	EventBus.coins_changed.connect(_on_coins_changed)
	EventBus.fill_tickets_changed.connect(func(_t: int) -> void:
		if _baskets != null:
			_refresh_baskets_ui()
	)
	EventBus.skin_changed.connect(func(_s: String) -> void:
		if _baskets != null:
			_refresh_baskets_ui()
	)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		_save_mid_level_session()


func _process(delta: float) -> void:
	if _is_session_ended or _is_intro_locked or _is_transitioning or _level_data == null:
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
	if _hints != null and _hints.tick(delta, GameState.is_hints_enabled(), _flying_count == 0 and _swapping_count == 0):
		trigger_auto_hint_now()


func trigger_auto_hint_now() -> bool:
	## Kích hoạt ngay gợi ý trực quan: làm sáng vật phẩm khớp tốt nhất + hiện bàn tay chỉ thẳng vào vật đó.
	if _hints == null or _level_data == null or _is_session_ended:
		return false
	var best_iid := _hints.find_best_hint_item(_item_data_by_id, _baskets, _occlusion)
	if best_iid == -1:
		return false
	var r_item := _room_world.get_room_item(best_iid)
	if r_item == null or r_item.is_collected:
		return false
	_room_world.clear_all_hints()
	r_item.set_hint_active(true)
	_active_hint_item_id = best_iid
	_tutorial_ui.point_hand_at(_room_world.world_to_screen(r_item.global_position))
	EventBus.item_hint_triggered.emit(best_iid)
	return true


func _clear_active_hint() -> void:
	_active_hint_item_id = -1
	if _room_world != null:
		_room_world.clear_all_hints()
	if _tutorial_ui != null:
		_tutorial_ui.hide_hand()


func start_level(level_number: int, allow_resume: bool = true) -> void:
	_session_generation += 1
	var gen := _session_generation
	_is_session_ended = false
	_is_intro_locked = true
	_has_made_move = false
	_flying_count = 0
	_swapping_count = 0
	_swap_pending.clear()
	_elapsed_time = 0.0
	_ftue_taps_done = 0
	_active_hint_item_id = -1
	_combo_count = 0
	_combo_timer = 0.0
	_undo_stack.clear()

	for fx_child in _fx_layer.get_children():
		fx_child.queue_free()

	_fail_popup.hide_popup()
	_win_popup.hide_popup()
	_settings_popup.visible = false
	_shop_popup.visible = false
	_confirm_dialog.hide_dialog()
	_tutorial_ui.hide_all()
	_warning_toast.visible = false
	_intro_banner.visible = false
	_combo_banner.visible = false

	# Lấy màn chơi tức thì từ Pre-Baked Starter Pack hoặc Endless Rolling Buffer
	_level_data = EndlessLevelProvider.get_level(level_number)
	GameState.active_level_data = _level_data

	var catalog := EndlessLevelProvider.catalog
	var blueprint := catalog.get_room(_level_data.room_blueprint_id)

	_item_data_by_id.clear()
	for pi in _level_data.placed_items:
		_item_data_by_id[pi.instance_id] = pi

	_baskets = BasketController.new()
	var streak_bonus_fills := GameState.get_streak_bonus_free_fills()
	_baskets.setup(_level_data, streak_bonus_fills)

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
				var raw_undo: Variant = saved.get("undo_stack", [])
				if raw_undo is Array:
					for u_id in (raw_undo as Array):
						var uid := int(u_id)
						if _tray.has_item(uid):
							_undo_stack.append(uid)
				_has_made_move = true
				resumed = true

	if not resumed:
		_occlusion.build(_level_data.placed_items, catalog.items)

	_room_world.camera.input_enabled = false
	_room_world.load_room(_level_data, blueprint, catalog, _occlusion, active_filter)

	_refresh_header()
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
		if not _is_session_ended and not _settings_popup.visible and not _fail_popup.visible and not _confirm_dialog.visible:
			_room_world.camera.input_enabled = true
			if resumed:
				_evaluate_post_move_state()
	)

	if resumed:
		_show_toast("Welcome back! Continuing Level %d" % level_number)
	elif _level_data.difficulty_tier == LevelData.DifficultyTier.HARD or _level_data.difficulty_tier == LevelData.DifficultyTier.SUPER_HARD:
		_show_difficulty_intro_banner(_level_data.difficulty_tier, gen)

	EventBus.level_loaded.emit(_level_data)


func _transition_to_level(level_number: int, allow_resume: bool = true) -> void:
	if _is_transitioning:
		return
	_is_transitioning = true
	_room_world.camera.input_enabled = false
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	var tw := create_tween()
	tw.tween_property(_fade_rect, "color:a", 1.0, 0.15).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		start_level(level_number, allow_resume)
	)
	tw.tween_property(_fade_rect, "color:a", 0.0, 0.17).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void:
		_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_is_transitioning = false
	)


func _show_difficulty_intro_banner(tier: LevelData.DifficultyTier, gen: int) -> void:
	var is_super := (tier == LevelData.DifficultyTier.SUPER_HARD)
	_intro_banner_label.text = "SUPER HARD LEVEL!" if is_super else "HARD LEVEL!"
	var rtex := UIThemeHelper.TEX_RIBBON_RED if is_super else UIThemeHelper.TEX_RIBBON_GOLD
	_intro_banner.add_theme_stylebox_override("panel", UIThemeHelper.make_ribbon_style(rtex, 76, 14))
	_intro_banner.visible = true
	_intro_banner.modulate.a = 0.0
	_intro_banner.pivot_offset = Vector2(310.0, 53.0)
	_intro_banner.scale = Vector2(0.75, 0.75)

	AudioManager.play_sfx(&"warning")
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(_intro_banner, "modulate:a", 1.0, 0.18)
	tw.tween_property(_intro_banner, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.chain().tween_interval(0.95)
	tw.tween_property(_intro_banner, "modulate:a", 0.0, 0.28)
	tw.tween_callback(func() -> void:
		if gen == _session_generation:
			_intro_banner.visible = false
	)


func _build_scene_tree() -> void:
	_room_world = RoomWorld.new()
	_room_world.name = "RoomWorld"
	add_child(_room_world)
	_room_world.item_picked.connect(_on_room_item_picked)

	_hud_layer = CanvasLayer.new()
	_hud_layer.name = "GameplayHUD"
	_hud_layer.layer = 10
	add_child(_hud_layer)

	# Bố cục Responsive cho mọi tỷ lệ màn hình (9:20, 9:16, 3:4 Tablet) với Safe Area tự động
	var safe := UIThemeHelper.get_safe_margins(get_viewport())
	var safe_top := float(safe["top"])

	# Khung HUD trên tối giản chuẩn ảnh mẫu (Level X | Settings ⚙️ + 3 giỏ vàng cam + Khay 7 ô vàng cam; đáy màn hình trống 100%)
	var top_panel := PanelContainer.new()
	top_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	top_panel.offset_left = -516.0
	top_panel.offset_right = 516.0
	top_panel.offset_top = 0.0
	top_panel.offset_bottom = 566.0 + safe_top
	top_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var top_sb := StyleBoxEmpty.new()
	top_sb.content_margin_left = 12
	top_sb.content_margin_right = 12
	top_sb.content_margin_top = 12 + int(safe_top)
	top_sb.content_margin_bottom = 6
	top_panel.add_theme_stylebox_override("panel", top_sb)
	_hud_layer.add_child(top_panel)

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
	lv_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lv_pill.add_theme_stylebox_override("panel", _make_pill(Color(0.24, 0.19, 0.22, 0.72), Color(1.0, 1.0, 1.0, 0.42), 2, 24))
	_top_bar.add_child(lv_pill)
	_level_badge = Label.new()
	_level_badge.text = "Level 1"
	UIThemeHelper.apply_game_label_style(_level_badge, 36, Color.WHITE, Color("#3B1C00"), 6, false)
	lv_pill.add_child(_level_badge)

	var tier_pill := PanelContainer.new()
	tier_pill.name = "TierPill"
	tier_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tier_pill.add_theme_stylebox_override("panel", _make_pill(Color("#F57C00"), Color.WHITE, 2, 18))
	_top_bar.add_child(tier_pill)
	_tier_badge = Label.new()
	_tier_badge.text = "NORMAL"
	UIThemeHelper.apply_game_label_style(_tier_badge, 24, Color.WHITE, Color("#5C2500"), 5, false)
	tier_pill.add_child(_tier_badge)

	var top_spacer := Control.new()
	top_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_bar.add_child(top_spacer)

	var shop_btn := UIThemeHelper.make_shop_circle_button(104.0)
	shop_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	shop_btn.pressed.connect(func() -> void:
		if _is_transitioning or _confirm_dialog.visible or _settings_popup.visible or _win_popup.visible:
			return
		AudioManager.play_sfx(&"click")
		_clear_active_hint()
		_hints.reset_idle()
		_room_world.camera.input_enabled = false
		_shop_popup.open_popup(0)
	)
	_top_bar.add_child(shop_btn)

	var settings_btn := UIThemeHelper.make_settings_circle_button(104.0)
	settings_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	settings_btn.pressed.connect(func() -> void:
		if _is_transitioning or _confirm_dialog.visible or _shop_popup.visible:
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
	_coin_toast_pill.offset_left = 300.0
	_coin_toast_pill.offset_right = 500.0
	_coin_toast_pill.offset_top = 104.0 + safe_top
	_coin_toast_pill.offset_bottom = 158.0 + safe_top
	_coin_toast_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_coin_toast_pill.add_theme_stylebox_override("panel", _make_pill(Color("#FFF8EB"), Color("#FF9800"), 3, 22))
	_coin_toast_pill.visible = false
	_hud_layer.add_child(_coin_toast_pill)
	var coin_h := HBoxContainer.new()
	coin_h.alignment = BoxContainer.ALIGNMENT_CENTER
	coin_h.add_theme_constant_override("separation", 8)
	_coin_toast_pill.add_child(coin_h)
	var coin_ic := TextureRect.new()
	coin_ic.texture = preload("res://assets/sprites/ui/icon_coin_gold.webp")
	coin_ic.custom_minimum_size = Vector2(34.0, 34.0)
	coin_ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	coin_ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	coin_h.add_child(coin_ic)
	_coins_badge = Label.new()
	_coins_badge.text = "%d" % EconomyManager.coins
	_coins_badge.add_theme_font_size_override("font_size", 26)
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

	# Banner Intro ngắn cho màn HARD / SUPER HARD (Ribbon vàng / đỏ)
	_intro_banner = PanelContainer.new()
	_intro_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_intro_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_intro_banner.offset_left = -310.0
	_intro_banner.offset_right = 310.0
	_intro_banner.offset_top = 544.0 + safe_top
	_intro_banner.offset_bottom = 656.0 + safe_top
	_intro_banner.visible = false
	_hud_layer.add_child(_intro_banner)

	_intro_banner_label = Label.new()
	_intro_banner_label.text = "HARD LEVEL!"
	_intro_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_intro_banner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UIThemeHelper.apply_game_label_style(_intro_banner_label, 36, Color.WHITE, Color("#4A1414"), 8, true)
	_intro_banner.add_child(_intro_banner_label)

	# Banner Combo nổi bật khi nhặt khớp liên tiếp (Ribbon vàng cam)
	_combo_banner = PanelContainer.new()
	_combo_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_combo_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_combo_banner.offset_left = -295.0
	_combo_banner.offset_right = 295.0
	_combo_banner.offset_top = 544.0 + safe_top
	_combo_banner.offset_bottom = 648.0 + safe_top
	_combo_banner.add_theme_stylebox_override("panel", UIThemeHelper.make_ribbon_style(UIThemeHelper.TEX_RIBBON_GOLD, 74, 6, 38))
	_combo_banner.visible = false
	_hud_layer.add_child(_combo_banner)

	_combo_banner_label = Label.new()
	_combo_banner_label.text = "COMBO x3 • NICE!"
	_combo_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_combo_banner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UIThemeHelper.apply_game_label_style(_combo_banner_label, 27, Color.WHITE, Color("#6D3200"), 6, true)
	_combo_banner.add_child(_combo_banner_label)

	# Toast cảnh báo "One slot left!" & thông báo nhanh (Ribbon đỏ)
	_warning_toast = PanelContainer.new()
	_warning_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_warning_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_warning_toast.offset_left = -310.0
	_warning_toast.offset_right = 310.0
	_warning_toast.offset_top = 544.0 + safe_top
	_warning_toast.offset_bottom = 644.0 + safe_top
	_warning_toast.add_theme_stylebox_override("panel", UIThemeHelper.make_ribbon_style(UIThemeHelper.TEX_RIBBON_RED, 76, 6, 36))
	_warning_toast.visible = false
	_hud_layer.add_child(_warning_toast)

	_warning_toast_label = Label.new()
	_warning_toast_label.text = "One slot left!"
	_warning_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_warning_toast_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_warning_toast_label.add_theme_font_size_override("font_size", 25)
	_warning_toast_label.add_theme_color_override("font_color", Color.WHITE)
	_warning_toast_label.add_theme_color_override("font_outline_color", Color("#5C0A0A"))
	_warning_toast_label.add_theme_constant_override("outline_size", 6)
	_warning_toast.add_child(_warning_toast_label)

	# Overlays & Popups
	_tutorial_ui = TutorialOverlayUI.new()
	_hud_layer.add_child(_tutorial_ui)

	_fail_popup = FailPopupUI.new()
	_fail_popup.play_on_3_pressed.connect(_on_play_on_3)
	_fail_popup.play_on_1_pressed.connect(_on_play_on_1)
	_fail_popup.give_up_pressed.connect(_on_give_up)
	_fail_popup.retry_pressed.connect(_on_retry_after_fail)
	_fail_popup.home_after_fail_pressed.connect(_on_home_after_fail)
	_fail_popup.shop_requested.connect(func() -> void:
		_shop_popup.open_popup(1)
	)
	_hud_layer.add_child(_fail_popup)

	_win_popup = WinPopupUI.new()
	_win_popup.next_level_pressed.connect(func() -> void:
		AudioManager.play_sfx(&"click")
		_transition_to_level(_level_data.level_number + 1)
	)
	_win_popup.home_pressed.connect(func() -> void:
		AudioManager.play_sfx(&"click")
		EventBus.return_home_requested.emit()
	)
	_hud_layer.add_child(_win_popup)

	_settings_popup = SettingsPopupUI.new()
	_settings_popup.resume_pressed.connect(func() -> void:
		if not _is_session_ended and not _is_intro_locked:
			_room_world.camera.input_enabled = true
	)
	_settings_popup.restart_pressed.connect(_on_settings_restart_pressed)
	_settings_popup.home_pressed.connect(_on_settings_home_pressed)
	_hud_layer.add_child(_settings_popup)

	_shop_popup = ShopPopupUI.new()
	_shop_popup.closed.connect(func() -> void:
		if _fail_popup.visible:
			_fail_popup.show_fail(_tray.get_snapshot(), EndlessLevelProvider.catalog)
		elif not _is_session_ended and not _is_intro_locked and not _settings_popup.visible and not _win_popup.visible and not _confirm_dialog.visible:
			_room_world.camera.input_enabled = true
	)
	_hud_layer.add_child(_shop_popup)

	_confirm_dialog = ConfirmDialogUI.new()
	_hud_layer.add_child(_confirm_dialog)

	# Lớp chuyển cảnh mượt giữa các màn (Next Level / Retry / Restart)
	_fade_rect = ColorRect.new()
	_fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade_rect.color = Color(0.08, 0.06, 0.14, 0.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(_fade_rect)


func _on_room_item_picked(instance_id: int) -> void:
	if _is_session_ended or _is_intro_locked or _is_transitioning or _fail_popup.visible or _win_popup.visible or _settings_popup.visible or _shop_popup.visible or _confirm_dialog.visible:
		return
	var r_item := _room_world.get_room_item(instance_id)
	if r_item == null or r_item.is_collected:
		return

	_hints.reset_idle()
	_clear_active_hint()
	EventBus.item_tapped.emit(instance_id)

	# 1. Kiểm tra che khuất (Occlusion Rule chuẩn Tidy Room)
	if not _occlusion.is_free(instance_id):
		var blockers := _occlusion.get_blockers(instance_id)
		r_item.play_blocked_feedback()
		for bid in blockers:
			var bnode := _room_world.get_room_item(bid)
			if bnode != null:
				bnode.play_blocker_flash()
		AudioManager.play_sfx(&"blocked")
		AudioManager.trigger_haptic(24)
		EventBus.item_blocked.emit(instance_id, blockers)
		if _level_data.level_number <= 3:
			_tutorial_ui.show_tip("Something is on top! Clear upper items first.", 2.6)
		return

	_has_made_move = true
	var pi: PlacedItemData = _item_data_by_id[instance_id]
	var gen := _session_generation

	# 2. Kiểm tra có khớp giỏ nào đang mở (và không đang chạy hiệu ứng đổi giỏ) không
	var match_slot := _baskets.find_matching_slot(pi.category_id)
	if match_slot != -1 and not _swap_pending.get(match_slot, false):
		_baskets.collect_into_slot(match_slot)
		_remove_item_from_graph_and_update_visuals(instance_id)
		_combo_count += 1
		_combo_timer = COMBO_WINDOW_SEC
		var cat_def := EndlessLevelProvider.catalog.get_category(pi.category_id)
		var sil_group: int = cat_def.silhouette_group if cat_def != null else int(CategoryDef.SilhouetteGroup.ROUND)
		AudioManager.play_item_pickup_sfx(sil_group, _combo_count)
		AudioManager.trigger_haptic(14)
		if _combo_count >= 3:
			_show_combo_banner(_combo_count)
		EventBus.item_sent_to_basket.emit(instance_id, match_slot, pi.category_id)

		var target_screen := _basket_slots_ui[match_slot].get_drop_target_screen_pos()
		_room_world.remove_room_item_ref(instance_id)
		_spawn_room_item_fly_to_hud(r_item, target_screen, func() -> void:
			_basket_slots_ui[match_slot].play_collect_bounce()
			_refresh_baskets_ui()
			_check_basket_completion(match_slot)
			_evaluate_post_move_state()
		)
		_advance_ftue_on_tap()
		return

	# 3. Không khớp giỏ nào -> Đưa vào Holding Tray
	if not _tray.can_accept():
		if _flying_count > 0 or _swapping_count > 0:
			AudioManager.play_sfx(&"blocked")
			return
		_trigger_fail_popup()
		return

	_combo_count = 0
	_combo_timer = 0.0
	var tray_slot_idx := _tray.add_item(pi.instance_id, pi.item_id, pi.category_id)
	_undo_stack.append(pi.instance_id)
	_remove_item_from_graph_and_update_visuals(instance_id)
	AudioManager.play_sfx(&"pop_tray")
	AudioManager.trigger_haptic(12)
	EventBus.item_sent_to_tray.emit(instance_id, tray_slot_idx, pi.item_id, pi.category_id)

	var tray_screen := _tray_bar_ui.get_slot_screen_pos(tray_slot_idx)
	_room_world.remove_room_item_ref(instance_id)
	_spawn_room_item_fly_to_hud(r_item, tray_screen, func() -> void:
		_refresh_tray_ui()
		if _tray.is_one_slot_left():
			_show_one_slot_warning()
		_evaluate_post_move_state()
	)
	_advance_ftue_on_tap()


func _remove_item_from_graph_and_update_visuals(instance_id: int) -> void:
	var freed_ids := _occlusion.remove_item(instance_id)
	for fid in freed_ids:
		var fnode := _room_world.get_room_item(fid)
		if fnode != null:
			fnode.set_occluded(false, true)
		EventBus.item_freed.emit(fid)


func _check_basket_completion(slot_index: int) -> void:
	if _swap_pending.get(slot_index, false):
		return
	if not _baskets.is_slot_completed(slot_index):
		return
	_swap_pending[slot_index] = true
	_swapping_count += 1
	var gen := _session_generation
	var st := _baskets.get_slot_state(slot_index)
	var done_cat := st.order.category_id if st != null and st.order != null else &""
	AudioManager.play_sfx(&"basket_done")
	EventBus.basket_completed.emit(slot_index, done_cat)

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
	var gen := _session_generation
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
			_baskets.collect_into_slot(target_slot_idx)
			var src_kind := String(entry["source"])
			var src_idx := int(entry["source_index"])
			var start_screen := _tray_bar_ui.get_overflow_screen_pos() if src_kind == "overflow" else _tray_bar_ui.get_slot_screen_pos(src_idx)
			var item_id: StringName = entry.get("item_id", &"")

			EventBus.item_auto_transferred.emit(
				int(entry["instance_id"]),
				src_kind,
				src_idx,
				target_slot_idx
			)

			var delay := float(stagger_idx) * 0.06
			stagger_idx += 1
			_spawn_hud_fly_sprite(item_id, start_screen, target_screen, delay, func() -> void:
				if gen != _session_generation:
					return
				AudioManager.play_sfx(&"auto_transfer")
				_basket_slots_ui[target_slot_idx].play_collect_bounce()
				_refresh_baskets_ui()
				_check_basket_completion(target_slot_idx)
				_evaluate_post_move_state()
			)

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
	if _baskets.is_all_completed():
		_trigger_victory()
		return
	_save_mid_level_session()
	if _tray.is_full():
		_trigger_fail_popup()


func _on_fill_basket_pressed(slot_index: int) -> void:
	if _is_session_ended or _is_intro_locked or _is_transitioning or _flying_count > 0 or _swapping_count > 0:
		return
	if _swap_pending.get(slot_index, false):
		return
	var st := _baskets.get_slot_state(slot_index)
	if st == null or not st.is_active() or st.is_full():
		return

	# Dùng lượt Free đầu màn -> Vé Fill mua từ Shop -> hoặc trả Coins (không Ads)
	if _baskets.free_fills_remaining > 0:
		_baskets.free_fills_remaining -= 1
	elif EconomyManager.consume_fill_ticket():
		pass
	elif not EconomyManager.spend_coins(EconomyManager.COST_FILL_BASKET):
		AudioManager.play_sfx(&"blocked")
		_show_toast("Need %d Coins! Open Shop for more." % EconomyManager.COST_FILL_BASKET)
		return

	_hints.reset_idle()
	_clear_active_hint()
	_has_made_move = true
	AudioManager.play_sfx(&"basket_done")
	var gen := _session_generation
	var cat_id := st.order.category_id
	var needed := st.remaining()
	var target_screen := _basket_slots_ui[slot_index].get_drop_target_screen_pos()

	# 1. Hút từ Overflow Box & Tray trước (bay thật lên giỏ)
	var pulled := _tray.extract_matching_items(cat_id, needed)
	var pull_idx := 0
	for entry in pulled:
		_baskets.collect_into_slot(slot_index)
		var src_kind := String(entry["source"])
		var src_idx := int(entry["source_index"])
		var start_screen := _tray_bar_ui.get_overflow_screen_pos() if src_kind == "overflow" else _tray_bar_ui.get_slot_screen_pos(src_idx)
		var item_id: StringName = entry.get("item_id", &"")
		_spawn_hud_fly_sprite(item_id, start_screen, target_screen, float(pull_idx) * 0.05, func() -> void:
			if gen != _session_generation:
				return
			_refresh_baskets_ui()
			if _flying_count == 0:
				_check_basket_completion(slot_index)
				_evaluate_post_move_state()
		)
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

	if room_matches.is_empty():
		_refresh_baskets_ui()
		if _flying_count == 0:
			_check_basket_completion(slot_index)
			_evaluate_post_move_state()
		return

	var room_pull_idx := 0
	for iid in room_matches:
		_baskets.collect_into_slot(slot_index)
		_remove_item_from_graph_and_update_visuals(iid)
		var r_item := _room_world.get_room_item(iid)
		if r_item != null:
			_room_world.remove_room_item_ref(iid)
			_spawn_room_item_fly_to_hud(r_item, target_screen, func() -> void:
				_basket_slots_ui[slot_index].play_collect_bounce()
				_refresh_baskets_ui()
				if _flying_count == 0:
					_check_basket_completion(slot_index)
					_evaluate_post_move_state()
			, float(room_pull_idx) * 0.04)
			room_pull_idx += 1
	if _flying_count == 0:
		_refresh_baskets_ui()
		_check_basket_completion(slot_index)
		_evaluate_post_move_state()


func _on_unlock_basket_pressed() -> void:
	if _is_session_ended or _is_intro_locked or _is_transitioning:
		return
	if not _baskets.can_unlock_extra_basket():
		_refresh_baskets_ui()
		return
	if not EconomyManager.spend_coins(EconomyManager.COST_UNLOCK_BASKET_3):
		AudioManager.play_sfx(&"blocked")
		_show_toast("Need %d Coins!" % EconomyManager.COST_UNLOCK_BASKET_3)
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


func _on_unlock_tray_slot_pressed() -> void:
	if _is_session_ended or _is_intro_locked or _is_transitioning or not _tray.can_unlock_more_slots():
		return
	if not EconomyManager.spend_coins(EconomyManager.COST_UNLOCK_TRAY_SLOT):
		AudioManager.play_sfx(&"blocked")
		_show_toast("Need %d Coins!" % EconomyManager.COST_UNLOCK_TRAY_SLOT)
		return
	_hints.reset_idle()
	_clear_active_hint()
	_has_made_move = true
	_tray.unlock_extra_slot()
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
	EventBus.level_failed_tray_full.emit()


func _on_play_on_3() -> void:
	if not EconomyManager.spend_coins(EconomyManager.COST_PLAY_ON_3_SLOTS):
		return
	_tray.clear_slots_to_overflow(3)
	_resume_after_play_on(3)


func _on_play_on_1() -> void:
	if not EconomyManager.spend_coins(EconomyManager.COST_PLAY_ON_1_SLOT):
		return
	_tray.clear_slots_to_overflow(1)
	_resume_after_play_on(1)


func _resume_after_play_on(cleared: int) -> void:
	_fail_popup.hide_popup()
	_hints.reset_idle()
	_room_world.camera.input_enabled = true
	AudioManager.play_sfx(&"basket_done")
	_refresh_tray_ui()
	_run_auto_transfer()
	_evaluate_post_move_state()
	EventBus.level_resumed_after_rescue.emit(cleared)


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
	_try_start_or_out_of_lives(_level_data.level_number, false, false)


func _on_home_after_fail() -> void:
	AudioManager.play_sfx(&"click")
	EventBus.return_home_requested.emit()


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
			_try_start_or_out_of_lives(_level_data.level_number, true, false),
		func() -> void:
			if not _is_session_ended and not _is_intro_locked:
				_room_world.camera.input_enabled = true
	)


func _on_settings_home_pressed() -> void:
	if not _has_made_move or _is_session_ended:
		EventBus.return_home_requested.emit()
		return
	_confirm_dialog.show_lose_life_confirm(
		"Leave Level?",
		"Leaving mid-level will cost 1 Life and reset your Win Streak!",
		"Quit (-1 Life)",
		"Keep Playing",
		func() -> void:
			SaveManager.clear_active_session()
			GameState.reset_win_streak()
			EconomyManager.consume_life()
			EventBus.return_home_requested.emit(),
		func() -> void:
			if not _is_session_ended and not _is_intro_locked:
				_room_world.camera.input_enabled = true
	)


func _try_start_or_out_of_lives(level_number: int, return_home_on_close: bool, allow_resume: bool = false) -> void:
	EconomyManager.refresh_life_regeneration()
	if EconomyManager.lives <= 0:
		_confirm_dialog.show_out_of_lives(
			func() -> void:
				_transition_to_level(level_number, allow_resume),
			func() -> void:
				if return_home_on_close:
					EventBus.return_home_requested.emit()
		)
		return
	_transition_to_level(level_number, allow_resume)


func _trigger_victory() -> void:
	_is_session_ended = true
	var gen := _session_generation
	_clear_active_hint()
	_room_world.camera.input_enabled = false
	_tutorial_ui.hide_all()
	_warning_toast.visible = false
	_combo_banner.visible = false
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

	# Kích hoạt Endless Pre-Gen đảm bảo luôn đủ 10 màn tiếp theo sẵn sàng trên luồng nền
	EndlessLevelProvider.ensure_lookahead(_level_data.level_number + 1)
	EventBus.level_completed.emit(_level_data.level_number, reward)

	var tw := create_tween()
	tw.tween_interval(0.24)
	tw.tween_callback(func() -> void:
		if gen == _session_generation:
			_room_world.play_victory_sheen()
	)
	tw.tween_interval(0.68)
	tw.tween_callback(func() -> void:
		if gen == _session_generation:
			_win_popup.show_win(_level_data, reward, _elapsed_time, victory_meta)
	)


func _setup_ftue_for_level() -> void:
	match _level_data.tutorial_step_type:
		"tap_basic":
			_tutorial_ui.show_tip("Tap matching items to fill the baskets above!")
			_point_hand_to_first_matching_item()
		"occlusion_zoom":
			_tutorial_ui.show_tip("Pinch to zoom & drag to pan. Clear top items first!", 4.5)
		"tray_autotransfer":
			_tutorial_ui.show_tip("Items that don't match wait in the Tray until needed.", 4.5)
		"boosters_intro":
			_tutorial_ui.show_tip("Tip: Tap 'Fill' on a basket to collect its items instantly!", 4.5)
		_:
			_tutorial_ui.hide_all()


func _point_hand_to_first_matching_item() -> void:
	var free_ids := _occlusion.get_all_free_ids()
	var best := LevelSolver._pick_best_matching_free_item(free_ids, _item_data_by_id, _baskets, _occlusion)
	if best != -1:
		var node := _room_world.get_room_item(best)
		if node != null:
			_active_hint_item_id = best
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
	if _combo_banner == null or _combo_banner_label == null:
		return
	var label_txt := "COMBO x%d  •  NICE!" % combo
	if combo >= 8:
		label_txt = "COMBO x%d  •  SUPER TIDY!" % combo
	elif combo >= 5:
		label_txt = "COMBO x%d  •  GREAT!" % combo
	_combo_banner_label.text = label_txt
	_combo_banner.add_theme_stylebox_override("panel", UIThemeHelper.make_ribbon_style(UIThemeHelper.TEX_RIBBON_GOLD, 74, 12))
	_combo_banner.visible = true
	_combo_banner.modulate.a = 1.0
	_combo_banner.pivot_offset = Vector2(295.0, 45.0)
	_combo_banner.scale = Vector2(0.72, 0.72)
	if _combo_tween != null and _combo_tween.is_valid():
		_combo_tween.kill()
	var gen := _session_generation
	_combo_tween = create_tween()
	_combo_tween.tween_property(_combo_banner, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_combo_tween.tween_interval(0.9)
	_combo_tween.tween_property(_combo_banner, "modulate:a", 0.0, 0.25)
	_combo_tween.tween_callback(func() -> void:
		if gen == _session_generation:
			_combo_banner.visible = false
	)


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
	if _flying_count > 0 or _swapping_count > 0:
		return
	if _baskets == null or _tray == null or _occlusion == null:
		return
	var active_ids: Array[int] = []
	for pi in _level_data.placed_items:
		if _occlusion.is_active(pi.instance_id):
			active_ids.append(pi.instance_id)
	var total := maxi(1, _level_data.placed_items.size())
	var progress_pct := clampf(float(total - active_ids.size()) / float(total) * 100.0, 0.0, 100.0)
	var clean_undo: Array[int] = []
	for uid in _undo_stack:
		if _tray.has_item(uid):
			clean_undo.append(uid)
	SaveManager.save_active_session({
		"version": EndlessLevelProvider.GENERATOR_VERSION,
		"level_number": _level_data.level_number,
		"generation_seed": _level_data.generation_seed,
		"elapsed_time": snappedf(_elapsed_time, 0.1),
		"progress_pct": snappedf(progress_pct, 0.1),
		"active_item_ids": active_ids,
		"baskets": _baskets.serialize_state(),
		"tray": _tray.serialize_state(),
		"undo_stack": clean_undo,
	})


func _show_one_slot_warning() -> void:
	AudioManager.play_sfx(&"warning")
	EventBus.tray_one_slot_warning.emit()
	_show_toast("One slot left!")


func _show_toast(msg: String) -> void:
	_warning_toast_label.text = msg
	_warning_toast.visible = true
	_warning_toast.modulate.a = 1.0
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	var gen := _session_generation
	_toast_tween = create_tween()
	_toast_tween.tween_interval(1.6)
	_toast_tween.tween_property(_warning_toast, "modulate:a", 0.0, 0.3)
	_toast_tween.tween_callback(func() -> void:
		if gen == _session_generation:
			_warning_toast.visible = false
	)


func _refresh_header() -> void:
	_level_badge.text = "Level %d" % _level_data.level_number
	_tier_badge.text = _level_data.get_tier_label()
	var tier_pill := _top_bar.get_node_or_null("TierPill") as PanelContainer
	if tier_pill != null:
		var show_tier := (_level_data.difficulty_tier == LevelData.DifficultyTier.HARD or _level_data.difficulty_tier == LevelData.DifficultyTier.SUPER_HARD)
		tier_pill.visible = show_tier
		if show_tier:
			tier_pill.add_theme_stylebox_override("panel", _make_pill(_level_data.get_tier_color(), Color.WHITE, 2, 16))
	_coins_badge.text = "%d" % EconomyManager.coins


func _refresh_baskets_ui() -> void:
	var snap := _baskets.get_snapshot()
	var can_unlock := _baskets.can_unlock_extra_basket()
	for i in range(mini(snap.size(), _basket_slots_ui.size())):
		_basket_slots_ui[i].update_view(snap[i], _baskets.free_fills_remaining, can_unlock)
	EventBus.basket_state_changed.emit(snap)


func _refresh_tray_ui() -> void:
	var snap := _tray.get_snapshot()
	_tray_bar_ui.update_view(snap, EndlessLevelProvider.catalog)
	EventBus.tray_state_changed.emit(snap)


func _on_coins_changed(new_coins: int) -> void:
	if _coins_badge != null:
		_coins_badge.text = "%d" % new_coins
	if _coin_toast_pill != null and is_inside_tree() and not _is_session_ended:
		if _coin_toast_tween != null and _coin_toast_tween.is_valid():
			_coin_toast_tween.kill()
		_coin_toast_pill.visible = true
		_coin_toast_pill.modulate.a = 0.0
		_coin_toast_tween = create_tween()
		_coin_toast_tween.tween_property(_coin_toast_pill, "modulate:a", 1.0, 0.14)
		_coin_toast_tween.tween_interval(1.9)
		_coin_toast_tween.tween_property(_coin_toast_pill, "modulate:a", 0.0, 0.28)
		_coin_toast_tween.tween_callback(func() -> void:
			_coin_toast_pill.visible = false
		)


static func _make_pill(fill_col: Color, border_col: Color, bw: int, radius: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill_col
	sb.border_color = border_col
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb
