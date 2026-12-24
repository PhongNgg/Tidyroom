class_name HomeScreen
extends Control
## Màn hình Home (Kiến trúc 1 — Full-Screen Game Lobby, KHÔNG Bottom Tab Bar):
## - Khoe trọn căn phòng sạch 100% không bị thanh điều hướng đáy chắn.
## - Top Bar: Avatar Gấu Hồng + Tim + Xu (bấm mở Supplies) + nút Settings tròn góc trên phải.
## - 2 nút nổi gọn sát mép trên-trái/phải: Album (3/10) và Win Streak (x5).
## - Đáy giữa: Nút Play chữ nhật xanh viền trắng ("Level X") nổi thoáng.

const TEX_HEART := preload("res://assets/sprites/ui/icon_heart_red.webp")
const TEX_COIN := preload("res://assets/sprites/ui/icon_coin_gold.webp")
const TEX_MASCOT := preload("res://assets/icons/android/ic_launcher_192.png")

var _lives_count_label: Label
var _lives_label: Label
var _coins_label: Label
var _streak_pill: Control
var _streak_label: Label
var _play_btn_label: Label
var _room_preview_title: Label
var _cta_tier_badge: PanelContainer
var _cta_tier_badge_label: Label
var _album_badge_label: Label
var _bg_tex: TextureRect
var _bg_fallback: ColorRect
var _bg_color_cache: Dictionary = {}
var _settings_popup: SettingsPopupUI
var _shop_popup: PanelContainer
var _shop_hint_label: Label
var _album_popup: RoomAlbumPopupUI
var _confirm_dialog: ConfirmDialogUI


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	EventBus.coins_changed.connect(func(_c: int) -> void: refresh_ui())
	EventBus.lives_changed.connect(func(_l: int, _m: int, _u: int) -> void: refresh_ui())
	refresh_ui()
	UIMotion.enter(_play_btn_label, 0.05)


func _process(_delta: float) -> void:
	if visible and EconomyManager.lives < EconomyManager.MAX_LIVES:
		var sec := EconomyManager.get_seconds_to_next_life()
		_lives_count_label.text = "%d" % EconomyManager.lives
		_lives_label.text = "%02d:%02d" % [sec / 60, sec % 60]


func refresh_ui() -> void:
	var lv := GameState.current_level
	var prof := DifficultyCalculator.get_playliner_profile(lv)
	var bp := EndlessLevelProvider.catalog.room_blueprints[int(prof["room_index"]) % EndlessLevelProvider.catalog.room_blueprints.size()]

	_bg_fallback.color = _get_room_backdrop_color(bp)
	_bg_tex.texture = bp.background_texture
	_room_preview_title.text = bp.display_name

	# Hiển thị "Continue Lv X (YY%)" nếu có tiến độ dọn dở được Auto-Save
	var session := SaveManager.load_active_session()
	if not session.is_empty() and int(session.get("level_number", -1)) == lv and int(session.get("version", -1)) == EndlessLevelProvider.GENERATOR_VERSION:
		var pct := clampi(int(round(float(session.get("progress_pct", 0.0)))), 1, 99)
		_play_btn_label.text = "Continue Lv %d (%d%%)" % [lv, pct]
		_play_btn_label.add_theme_font_size_override("font_size", 40)
	else:
		_play_btn_label.text = "Level %d" % lv
		_play_btn_label.add_theme_font_size_override("font_size", 62)

	_coins_label.text = "%d" % EconomyManager.coins

	if GameState.win_streak > 0:
		_streak_pill.visible = true
		_streak_label.text = "x%d" % GameState.win_streak
	else:
		_streak_pill.visible = false

	if _album_badge_label != null:
		var total_rooms := EndlessLevelProvider.catalog.room_blueprints.size()
		_album_badge_label.text = "%d/%d" % [GameState.get_unlocked_room_count(), total_rooms]

	var tier_val: LevelData.DifficultyTier = prof["tier"]
	if tier_val == LevelData.DifficultyTier.HARD or tier_val == LevelData.DifficultyTier.SUPER_HARD:
		_cta_tier_badge.visible = true
		_cta_tier_badge_label.text = "SUPER HARD!" if tier_val == LevelData.DifficultyTier.SUPER_HARD else "HARD LEVEL"
		var color := Color("#C33B52") if tier_val == LevelData.DifficultyTier.SUPER_HARD else Color("#C45B12")
		_cta_tier_badge.add_theme_stylebox_override("panel", UIThemeHelper.make_game_banner_style(color, Color.WHITE, 40, 32, 12))
	else:
		_cta_tier_badge.visible = false

	_lives_count_label.text = "%d" % EconomyManager.lives
	if EconomyManager.lives >= EconomyManager.MAX_LIVES:
		_lives_label.text = "Full"
	else:
		var sec := EconomyManager.get_seconds_to_next_life()
		_lives_label.text = "%02d:%02d" % [sec / 60, sec % 60]

	EndlessLevelProvider.ensure_lookahead(lv)


func _get_room_backdrop_color(bp: RoomBlueprint) -> Color:
	var key := String(bp.id)
	if _bg_color_cache.has(key):
		return _bg_color_cache[key] as Color
	var col := bp.wall_color
	if bp.background_texture != null:
		var img := bp.background_texture.get_image()
		if img != null and img.get_width() > 8 and img.get_height() > 8:
			if img.is_compressed():
				img.decompress()
			col = img.get_pixel(6, 6)
	_bg_color_cache[key] = col
	return col


func _build_ui() -> void:
	var safe := UIThemeHelper.get_safe_margins(get_viewport())
	var safe_top := float(safe["top"])
	var safe_bottom := float(safe["bottom"])

	_bg_fallback = ColorRect.new()
	_bg_fallback.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg_fallback.color = Color("#F8ECDF")
	add_child(_bg_fallback)

	# Ảnh nền phòng giữ đúng tỷ lệ trên mọi màn hình (9:20, 9:16, 3:4), nối màu nền liền mạch
	_bg_tex = TextureRect.new()
	_bg_tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	add_child(_bg_tex)

	# 1. Top Bar chuẩn game casual (căn giữa tối đa 1028px + safe_top): Avatar + Lives + Coins(+) + Settings ⚙️
	var top_bar := HBoxContainer.new()
	top_bar.set_anchors_preset(Control.PRESET_CENTER_TOP)
	top_bar.offset_left = -514.0
	top_bar.offset_right = 514.0
	top_bar.offset_top = 24.0 + safe_top
	top_bar.offset_bottom = 136.0 + safe_top
	top_bar.add_theme_constant_override("separation", 16)
	add_child(top_bar)

	var avatar := UIThemeHelper.make_framed_mascot(TEX_MASCOT, 102.0, true)
	top_bar.add_child(avatar)

	# Lives Pill
	var lives_wrap := Control.new()
	lives_wrap.custom_minimum_size = Vector2(210.0, 90.0)
	lives_wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top_bar.add_child(lives_wrap)

	var lives_pill := UIThemeHelper.make_tidy_white_pill(170.0, 58.0)
	lives_pill.position = Vector2(36.0, 16.0)
	lives_wrap.add_child(lives_pill)

	_lives_label = Label.new()
	_lives_label.text = "Full"
	_lives_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lives_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lives_label.add_theme_font_size_override("font_size", 36)
	_lives_label.add_theme_color_override("font_color", Color("#26354D"))
	lives_pill.add_child(_lives_label)

	var heart_wrap := Control.new()
	heart_wrap.position = Vector2(0.0, 4.0)
	heart_wrap.size = Vector2(84.0, 80.0)
	lives_wrap.add_child(heart_wrap)

	var heart_ic := TextureRect.new()
	heart_ic.material = UIThemeHelper.icon_filter
	heart_ic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	heart_ic.texture = TEX_HEART
	heart_ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	heart_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	heart_wrap.add_child(heart_ic)

	_lives_count_label = Label.new()
	_lives_count_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_lives_count_label.offset_top = -6.0
	_lives_count_label.text = "5"
	_lives_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lives_count_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UIThemeHelper.apply_game_label_style(_lives_count_label, 35, Color.WHITE, Color("#8E0000"), 7, true)
	heart_wrap.add_child(_lives_count_label)

	# Coins Pill (bấm trực tiếp để mở Supplies / Shop — không cần tab Shop riêng)
	var coins_wrap := Control.new()
	coins_wrap.custom_minimum_size = Vector2(244.0, 90.0)
	coins_wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top_bar.add_child(coins_wrap)

	var coins_pill := UIThemeHelper.make_tidy_white_pill(198.0, 58.0)
	coins_pill.position = Vector2(40.0, 16.0)
	coins_wrap.add_child(coins_pill)

	_coins_label = Label.new()
	_coins_label.text = "1200"
	_coins_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_coins_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_coins_label.add_theme_font_size_override("font_size", 36)
	_coins_label.add_theme_color_override("font_color", Color("#26354D"))
	coins_pill.add_child(_coins_label)

	var coin_ic := TextureRect.new()
	coin_ic.material = UIThemeHelper.icon_filter
	coin_ic.position = Vector2(0.0, 5.0)
	coin_ic.size = Vector2(78.0, 78.0)
	coin_ic.texture = TEX_COIN
	coin_ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	coins_wrap.add_child(coin_ic)

	var plus_badge := UIThemeHelper.make_green_plus_badge(34.0)
	plus_badge.position = Vector2(46.0, 50.0)
	coins_wrap.add_child(plus_badge)

	var coins_click := UIMotion.TouchButton.new()
	coins_click.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	coins_click.flat = true
	coins_click.pressed.connect(func() -> void:
		AudioManager.play_sfx(&"click")
		_shop_popup.visible = true
		UIMotion.enter(_shop_popup)
	)
	coins_wrap.add_child(coins_click)

	var top_sp := Control.new()
	top_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(top_sp)

	# Nút Settings tròn xanh đồng bộ 100% với màn Gameplay
	var settings_btn := UIThemeHelper.make_settings_circle_button(112.0)
	settings_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	settings_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx(&"click")
		_shop_popup.visible = false
		_settings_popup.open_popup(false)
	)
	top_bar.add_child(settings_btn)

	# 2. Tên phòng gọn thoáng ngay dưới Top Bar
	_room_preview_title = Label.new()
	_room_preview_title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_room_preview_title.offset_left = -300.0
	_room_preview_title.offset_right = 300.0
	_room_preview_title.offset_top = 154.0 + safe_top
	_room_preview_title.offset_bottom = 216.0 + safe_top
	_room_preview_title.text = "Art Studio"
	_room_preview_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_room_preview_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UIThemeHelper.apply_game_label_style(_room_preview_title, 44, Color.WHITE, Color("#3E2723"), 10, true)
	add_child(_room_preview_title)

	# 3. Hai huy hiệu nổi gọn sát 2 mép trên-trái / trên-phải (Album 3/10 & Streak x5)
	var side_row := HBoxContainer.new()
	side_row.set_anchors_preset(Control.PRESET_CENTER_TOP)
	side_row.offset_left = -514.0
	side_row.offset_right = 514.0
	side_row.offset_top = 152.0 + safe_top
	side_row.offset_bottom = 290.0 + safe_top
	side_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(side_row)

	# Trái: Nút Album vuông bo tròn viền trắng + badge cam "3/10"
	var album_v := VBoxContainer.new()
	album_v.alignment = BoxContainer.ALIGNMENT_CENTER
	album_v.add_theme_constant_override("separation", 2)
	side_row.add_child(album_v)

	var album_pair := UIThemeHelper.make_icon_badge_button(
		UIThemeHelper.TEX_BTN_SQ_BLUE_TIDY,
		UIThemeHelper.TEX_ICON_ALBUM,
		112.0,
		"0/10",
		Color("#FF8F00"),
		Color("#7A2E00")
	)
	_album_badge_label = album_pair["badge_label"]
	var album_btn: Button = album_pair["btn"]
	album_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx(&"click")
		_shop_popup.visible = false
		_album_popup.open_album()
	)
	album_v.add_child(album_pair["root"])

	var album_cap := Label.new()
	album_cap.text = "Album"
	album_cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UIThemeHelper.apply_game_label_style(album_cap, 28, Color.WHITE, Color("#194B9A"), 6, true)
	album_v.add_child(album_cap)

	var side_sp := Control.new()
	side_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	side_row.add_child(side_sp)

	# Phải: Huy hiệu Win Streak nổi gọn (chỉ hiện khi win_streak > 0)
	_streak_pill = Control.new()
	_streak_pill.custom_minimum_size = Vector2(150.0, 88.0)
	_streak_pill.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_streak_pill.visible = false
	side_row.add_child(_streak_pill)

	var st_bg := PanelContainer.new()
	st_bg.custom_minimum_size = Vector2(118.0, 54.0)
	st_bg.position = Vector2(28.0, 16.0)
	var st_sb := UIThemeHelper.make_game_banner_style(Color("#FF8F00"), Color("#FFF3E0"), 24, 16, 4)
	st_sb.content_margin_left = 38
	st_bg.add_theme_stylebox_override("panel", st_sb)
	_streak_pill.add_child(st_bg)

	_streak_label = Label.new()
	_streak_label.text = "x1"
	_streak_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_streak_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UIThemeHelper.apply_game_label_style(_streak_label, 28, Color.WHITE, Color("#8D2E00"), 6, true)
	st_bg.add_child(_streak_label)

	var flame_ic := TextureRect.new()
	flame_ic.position = Vector2(-2.0, 6.0)
	flame_ic.size = Vector2(70.0, 70.0)
	flame_ic.texture = UIThemeHelper.TEX_ICON_STREAK
	flame_ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	flame_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_streak_pill.add_child(flame_ic)

	# 4. Nút CTA chính "Level X" nổi thoáng ở đáy (KHÔNG có Bottom Tab Bar, KHÔNG có thanh Stage)
	var cta_v := VBoxContainer.new()
	cta_v.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	cta_v.offset_left = -360.0
	cta_v.offset_right = 360.0
	cta_v.offset_top = -310.0 - safe_bottom
	cta_v.offset_bottom = -64.0 - safe_bottom
	cta_v.alignment = BoxContainer.ALIGNMENT_END
	cta_v.add_theme_constant_override("separation", 8)
	add_child(cta_v)

	_cta_tier_badge = PanelContainer.new()
	_cta_tier_badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_cta_tier_badge.visible = false
	cta_v.add_child(_cta_tier_badge)

	_cta_tier_badge_label = Label.new()
	_cta_tier_badge_label.text = "HARD LEVEL"
	_cta_tier_badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UIThemeHelper.apply_game_label_style(_cta_tier_badge_label, 36, Color.WHITE, Color("#4A1414"), 6, true)
	_cta_tier_badge.add_child(_cta_tier_badge_label)

	var play_btn := UIMotion.TouchButton.new()
	play_btn.custom_minimum_size = Vector2(510.0, 156.0)
	play_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	UIThemeHelper.style_rect_button(play_btn, UIThemeHelper.TEX_BTN_GREEN_RECT, 62, Color("#145A1F"), 10, 24, 4, true)
	play_btn.pressed.connect(_on_play_pressed)
	cta_v.add_child(play_btn)

	_play_btn_label = Label.new()
	_play_btn_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_play_btn_label.offset_bottom = -14.0
	_play_btn_label.text = "Level 1"
	_play_btn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_play_btn_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UIThemeHelper.apply_game_label_style(_play_btn_label, 62, Color.WHITE, Color("#145A1F"), 11, true)
	_play_btn_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	play_btn.add_child(_play_btn_label)

	# 5. Popups (Supplies / Album / Settings / Confirm)
	_build_shop_popup()

	_album_popup = RoomAlbumPopupUI.new()
	add_child(_album_popup)

	_settings_popup = SettingsPopupUI.new()
	add_child(_settings_popup)

	_confirm_dialog = ConfirmDialogUI.new()
	add_child(_confirm_dialog)


func _build_shop_popup() -> void:
	_shop_popup = PanelContainer.new()
	_shop_popup.set_anchors_preset(Control.PRESET_CENTER)
	_shop_popup.offset_left = -410.0
	_shop_popup.offset_right = 410.0
	_shop_popup.offset_top = -310.0
	_shop_popup.offset_bottom = 310.0
	_shop_popup.add_theme_stylebox_override("panel", UIThemeHelper.make_popup_panel_style(82, 82))
	_shop_popup.visible = false
	add_child(_shop_popup)

	var sv := VBoxContainer.new()
	sv.alignment = BoxContainer.ALIGNMENT_CENTER
	sv.add_theme_constant_override("separation", 18)
	_shop_popup.add_child(sv)

	var shdr := HBoxContainer.new()
	shdr.alignment = BoxContainer.ALIGNMENT_CENTER
	shdr.add_theme_constant_override("separation", 12)
	sv.add_child(shdr)

	var shop_ic := TextureRect.new()
	shop_ic.texture = UIThemeHelper.TEX_ICON_SHOP_CART
	shop_ic.custom_minimum_size = Vector2(56.0, 56.0)
	shop_ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	shop_ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shop_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	shdr.add_child(shop_ic)

	var stitle := Label.new()
	stitle.text = "Supplies"
	stitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stitle.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UIThemeHelper.apply_game_label_style(stitle, 44, Color.WHITE, Color("#194B9A"), 8, true)
	shdr.add_child(stitle)

	var refill_btn := UIThemeHelper.make_popup_button(
		"Refill 5 Lives (%d Coins)" % EconomyManager.COST_REFILL_LIVES,
		UIThemeHelper.TEX_BTN_GREEN_RECT,
		Color("#145A1F"),
		28
	)
	refill_btn.pressed.connect(func() -> void:
		if EconomyManager.lives >= EconomyManager.MAX_LIVES:
			_shop_hint_label.text = "Lives are already full!"
			_shop_hint_label.visible = true
			return
		if EconomyManager.refill_all_lives_with_coins():
			AudioManager.play_sfx(&"basket_done")
			_shop_hint_label.visible = false
			_shop_popup.visible = false
		else:
			AudioManager.play_sfx(&"blocked")
			_shop_hint_label.text = "Need %d Coins! (You have %d)" % [EconomyManager.COST_REFILL_LIVES, EconomyManager.coins]
			_shop_hint_label.visible = true
	)
	sv.add_child(refill_btn)

	_shop_hint_label = Label.new()
	_shop_hint_label.text = ""
	_shop_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_shop_hint_label.add_theme_font_size_override("font_size", 30)
	_shop_hint_label.add_theme_color_override("font_color", Color("#D84315"))
	_shop_hint_label.visible = false
	sv.add_child(_shop_hint_label)

	var close_shop := UIThemeHelper.make_popup_button("Close", UIThemeHelper.TEX_BTN_BLUE_RECT, Color("#0E3C75"), 32)
	close_shop.pressed.connect(func() -> void:
		_shop_hint_label.visible = false
		_shop_popup.visible = false
	)
	sv.add_child(close_shop)


func _on_play_pressed() -> void:
	AudioManager.play_sfx(&"click")
	EconomyManager.refresh_life_regeneration()
	if EconomyManager.lives <= 0:
		_confirm_dialog.show_out_of_lives(func() -> void:
			EventBus.start_level_requested.emit(GameState.current_level)
		)
		return
	EventBus.start_level_requested.emit(GameState.current_level)
