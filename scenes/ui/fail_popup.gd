class_name FailPopupUI
extends Control
## Màn hình Fail State chuẩn ảnh tham chiếu "Tray is full!" dùng đầy đủ texture UI thật:
## - icon_coin_gold.webp, overflow_box_gold.webp
## - Mini-tray hiển thị sprite thật các vật phẩm đang kẹt + "Hold to see the room".

signal play_on_3_pressed()
signal play_on_1_pressed()
signal give_up_pressed()
signal retry_pressed()
signal shop_requested()

const TEX_COIN := preload("res://assets/sprites/ui/icon_coin_gold.webp")
const TEX_HEART := preload("res://assets/sprites/ui/icon_heart_red.webp")
const TEX_OVERFLOW := preload("res://assets/sprites/ui/overflow_box_gold.webp")

var _dim_bg: ColorRect
var _content_root: Control
var _rescue_view: VBoxContainer
var _try_again_card: PanelContainer
var _try_again_lives_label: Label
var _try_again_sub_label: Label
var _coin_pill: PanelContainer
var _coins_label: Label
var _no_coins_label: Label
var _btn_clear_3: BaseButton
var _btn_clear_1: BaseButton
var _hold_btn: Button
var _hold_tween: Tween
var _no_coins_tween: Tween
var _mini_tray_hbox: HBoxContainer
var _overflow_box_label: Label
var _close_btn: BaseButton


func refresh_try_again_lives() -> void:
	if not _try_again_card.visible:
		return
	var lives := EconomyManager.lives
	var max_lives := EconomyManager.MAX_LIVES
	var sec := EconomyManager.get_seconds_to_next_life()
	if lives >= max_lives:
		_try_again_lives_label.text = tr("Lives: %d/%d (Full)") % [lives, max_lives]
	else:
		_try_again_lives_label.text = tr("Lives: %d/%d  ·  +1 in %02d:%02d") % [lives, max_lives, sec / 60, sec % 60]


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	_build_ui()


func _build_ui() -> void:
	_dim_bg = ColorRect.new()
	_dim_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim_bg.color = UIThemeHelper.DIM
	add_child(_dim_bg)

	_content_root = Control.new()
	_content_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_content_root)

	var safe := UIThemeHelper.get_safe_margins(get_viewport())
	var safe_top := float(safe["top"])
	var safe_bottom := float(safe["bottom"])

	# Thanh trên chuẩn Tidy Room (căn giữa tối đa 1020px, nút X & Coins cỡ lớn dễ chạm Mobile)
	var top_bar := HBoxContainer.new()
	top_bar.set_anchors_preset(Control.PRESET_CENTER_TOP)
	top_bar.offset_left = -510.0
	top_bar.offset_right = 510.0
	top_bar.offset_top = 10.0 + safe_top
	top_bar.offset_bottom = 124.0 + safe_top
	_content_root.add_child(top_bar)

	var coins_wrap := Control.new()
	coins_wrap.custom_minimum_size = Vector2(276.0, 104.0)
	coins_wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top_bar.add_child(coins_wrap)

	_coin_pill = UIThemeHelper.make_tidy_white_pill(224.0, 68.0)
	_coin_pill.position = Vector2(46.0, 18.0)
	coins_wrap.add_child(_coin_pill)

	_coins_label = Label.new()
	_coins_label.text = "1200"
	_coins_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_coins_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_coins_label.add_theme_font_size_override("font_size", 36)
	_coins_label.add_theme_color_override("font_color", Color("#26354D"))
	_coin_pill.add_child(_coins_label)

	var coin_ic := TextureRect.new()
	coin_ic.material = UIThemeHelper.icon_filter
	coin_ic.position = Vector2(0.0, 6.0)
	coin_ic.size = Vector2(92.0, 92.0)
	coin_ic.texture = TEX_COIN
	coin_ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	coins_wrap.add_child(coin_ic)

	var plus_badge := UIThemeHelper.make_green_plus_badge(38.0)
	plus_badge.position = Vector2(56.0, 58.0)
	coins_wrap.add_child(plus_badge)

	# Chạm vào pill Coins + dấu + xanh để mở thẳng tab Get Coins của Shop
	var coins_hit := UIMotion.TouchButton.new()
	coins_hit.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	coins_hit.flat = true
	coins_hit.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	coins_hit.pressed.connect(func() -> void:
		AudioManager.play_sfx(&"click")
		shop_requested.emit()
	)
	coins_wrap.add_child(coins_hit)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(spacer)

	# --- VIEW 1: RESCUE ("Tray is full!") ---
	_rescue_view = VBoxContainer.new()
	_rescue_view.set_anchors_preset(Control.PRESET_CENTER)
	_rescue_view.offset_left = -500.0
	_rescue_view.offset_right = 500.0
	_rescue_view.offset_top = -560.0
	_rescue_view.offset_bottom = 480.0
	_rescue_view.alignment = BoxContainer.ALIGNMENT_CENTER
	_rescue_view.add_theme_constant_override("separation", 38)
	_content_root.add_child(_rescue_view)

	_close_btn = UIThemeHelper.make_close_button(104.0)
	_close_btn.set_anchors_preset(Control.PRESET_CENTER)
	_close_btn.offset_left = 300.0
	_close_btn.offset_right = 404.0
	_close_btn.offset_top = -530.0
	_close_btn.offset_bottom = -426.0
	_close_btn.pressed.connect(func() -> void: give_up_pressed.emit())
	_content_root.add_child(_close_btn)

	var title := Label.new()
	title.text = "Tray is full!"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UIThemeHelper.apply_game_label_style(title, 102, Color.WHITE, Color("#8D3B00"), 22, true)
	_rescue_view.add_child(title)

	# Sơ đồ trực quan Mini Tray -> Mũi tên cong xanh lá -> Hộp Vàng thật
	var diagram_v := VBoxContainer.new()
	diagram_v.alignment = BoxContainer.ALIGNMENT_CENTER
	diagram_v.add_theme_constant_override("separation", 18)
	_rescue_view.add_child(diagram_v)

	var mini_frame := PanelContainer.new()
	mini_frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mini_frame.add_theme_stylebox_override("panel", _make_style(Color("#FFF5E4"), Color("#F58B00"), 7, 26))
	diagram_v.add_child(mini_frame)

	_mini_tray_hbox = HBoxContainer.new()
	_mini_tray_hbox.add_theme_constant_override("separation", 10)
	mini_frame.add_child(_mini_tray_hbox)

	var box_row := HBoxContainer.new()
	box_row.alignment = BoxContainer.ALIGNMENT_CENTER
	box_row.add_theme_constant_override("separation", 14)
	diagram_v.add_child(box_row)

	var arrow_holder := Control.new()
	arrow_holder.custom_minimum_size = Vector2(156.0, 156.0)
	arrow_holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box_row.add_child(arrow_holder)

	var arrow_ic := TextureRect.new()
	arrow_ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	arrow_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	arrow_ic.texture = UIThemeHelper.TEX_ARROW_CURVED_GREEN
	arrow_ic.custom_minimum_size = Vector2(148.0, 148.0)
	arrow_ic.offset_left = 4.0
	arrow_ic.offset_top = 4.0
	arrow_ic.offset_right = 152.0
	arrow_ic.offset_bottom = 152.0
	arrow_ic.flip_h = true
	arrow_ic.pivot_offset = Vector2(74.0, 74.0)
	arrow_ic.rotation = -PI * 0.5
	arrow_holder.add_child(arrow_ic)

	var box_holder := Control.new()
	box_holder.custom_minimum_size = Vector2(228.0, 208.0)
	box_holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box_row.add_child(box_holder)

	var box_tex := TextureRect.new()
	box_tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box_tex.texture = TEX_OVERFLOW
	box_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	box_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	box_holder.add_child(box_tex)

	_overflow_box_label = Label.new()
	_overflow_box_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overflow_box_label.offset_top = 28.0
	_overflow_box_label.text = "0"
	_overflow_box_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_overflow_box_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UIThemeHelper.apply_game_label_style(_overflow_box_label, 56, Color.WHITE, Color("#7C4700"), 10, true)
	box_holder.add_child(_overflow_box_label)

	# Cân đối phải để Hộp Vàng nằm đúng chính giữa trục dọc
	var bal_sp := Control.new()
	bal_sp.custom_minimum_size = Vector2(156.0, 10.0)
	box_row.add_child(bal_sp)

	# 2 nút Play On cỡ lớn viền trắng dày: Clear 3 slots (xanh lá) & Clear 1 slot (vàng cam)
	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 24)
	_rescue_view.add_child(btn_row)

	var left_wrap := _make_play_on_card(
		"Clear 3 slots",
		UIThemeHelper.ACTION,
		EconomyManager.COST_PLAY_ON_3_SLOTS
	)
	_btn_clear_3 = left_wrap["btn"]
	_btn_clear_3.pressed.connect(func() -> void:
		if not EconomyManager.can_afford(EconomyManager.COST_PLAY_ON_3_SLOTS):
			_show_not_enough_coins(EconomyManager.COST_PLAY_ON_3_SLOTS)
			return
		play_on_3_pressed.emit()
	)
	btn_row.add_child(left_wrap["root"])

	var right_wrap := _make_play_on_card(
		"Clear 1 slot",
		UIThemeHelper.AMBER,
		EconomyManager.COST_PLAY_ON_1_SLOT
	)
	_btn_clear_1 = right_wrap["btn"]
	_btn_clear_1.pressed.connect(func() -> void:
		if not EconomyManager.can_afford(EconomyManager.COST_PLAY_ON_1_SLOT):
			give_up_pressed.emit()
			return
		play_on_1_pressed.emit()
	)
	btn_row.add_child(right_wrap["root"])

	_no_coins_label = Label.new()
	_no_coins_label.set_anchors_preset(Control.PRESET_CENTER)
	_no_coins_label.offset_left = -480.0
	_no_coins_label.offset_right = 480.0
	_no_coins_label.offset_top = 360.0
	_no_coins_label.offset_bottom = 440.0
	_no_coins_label.text = ""
	_no_coins_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_no_coins_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_no_coins_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_no_coins_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_no_coins_label.add_theme_font_size_override("font_size", 34)
	_no_coins_label.add_theme_color_override("font_color", Color("#FF8A80"))
	_no_coins_label.visible = false
	_content_root.add_child(_no_coins_label)

	# --- VIEW 2: TRY AGAIN (cỡ lớn tối ưu chạm Mobile, chủ đạo vàng cam) ---
	_try_again_card = PanelContainer.new()
	_try_again_card.set_anchors_preset(Control.PRESET_CENTER)
	_try_again_card.offset_left = -480.0
	_try_again_card.offset_right = 480.0
	_try_again_card.offset_top = -390.0
	_try_again_card.offset_bottom = 390.0
	_try_again_card.add_theme_stylebox_override("panel", UIThemeHelper.make_popup_panel_style(56, 58))
	_try_again_card.visible = false
	_content_root.add_child(_try_again_card)

	var tv := VBoxContainer.new()
	tv.alignment = BoxContainer.ALIGNMENT_CENTER
	tv.add_theme_constant_override("separation", 26)
	_try_again_card.add_child(tv)

	var inner := PanelContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_theme_stylebox_override("panel", UIThemeHelper.make_orange_inner_tray_style(32, 26, 28))
	tv.add_child(inner)

	var iv := VBoxContainer.new()
	iv.alignment = BoxContainer.ALIGNMENT_CENTER
	iv.add_theme_constant_override("separation", 18)
	inner.add_child(iv)

	var fail_title := Label.new()
	fail_title.text = "Level Failed!"
	fail_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UIThemeHelper.apply_game_label_style(fail_title, 62, Color("#FF5252"), Color("#7F0000"), 10, true)
	iv.add_child(fail_title)

	_try_again_sub_label = Label.new()
	_try_again_sub_label.text = "You were so close! Try tidying again?"
	_try_again_sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_try_again_sub_label.add_theme_font_size_override("font_size", 36)
	_try_again_sub_label.add_theme_color_override("font_color", Color("#7A4A18"))
	iv.add_child(_try_again_sub_label)

	var lives_row := HBoxContainer.new()
	lives_row.alignment = BoxContainer.ALIGNMENT_CENTER
	lives_row.add_theme_constant_override("separation", 12)
	iv.add_child(lives_row)

	var h_ic := TextureRect.new()
	h_ic.material = UIThemeHelper.icon_filter
	h_ic.texture = TEX_HEART
	h_ic.custom_minimum_size = Vector2(54.0, 50.0)
	h_ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h_ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	h_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	lives_row.add_child(h_ic)

	_try_again_lives_label = Label.new()
	_try_again_lives_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UIThemeHelper.apply_game_label_style(_try_again_lives_label, 38, Color("#FF5252"), Color("#7F0000"), 7, true)
	lives_row.add_child(_try_again_lives_label)

	var retry_btn := UIThemeHelper.make_popup_button("Try Again", UIThemeHelper.ACTION, 42)
	retry_btn.pressed.connect(func() -> void: retry_pressed.emit())
	tv.add_child(retry_btn)

	# Dòng chữ trắng thuần "Hold to see the room" vùng chạm lớn dễ giữ ngón tay
	_hold_btn = UIMotion.TouchButton.new()
	_hold_btn.text = "Hold to see the room"
	_hold_btn.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hold_btn.offset_left = -380.0
	_hold_btn.offset_right = 380.0
	_hold_btn.offset_top = -245.0 - safe_bottom
	_hold_btn.offset_bottom = -135.0 - safe_bottom
	_hold_btn.add_theme_font_size_override("font_size", 42)
	_hold_btn.add_theme_color_override("font_color", Color.WHITE)
	_hold_btn.add_theme_color_override("font_hover_color", Color("#FFF8E1"))
	_hold_btn.add_theme_color_override("font_pressed_color", Color("#FFE082"))
	_hold_btn.add_theme_color_override("font_outline_color", Color("#121218"))
	_hold_btn.add_theme_constant_override("outline_size", 9)
	_hold_btn.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	_hold_btn.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	_hold_btn.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
	_hold_btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_hold_btn.button_down.connect(_on_hold_down)
	_hold_btn.button_up.connect(_on_hold_up)
	add_child(_hold_btn)


func show_fail(tray_snapshot: Dictionary, catalog: ContentCatalog) -> void:
	_stop_no_coins_tween()
	visible = true
	_rescue_view.visible = true
	UIMotion.enter(_rescue_view)
	_try_again_card.visible = false
	_hold_btn.visible = true
	_close_btn.visible = true
	_dim_bg.modulate.a = 1.0
	_content_root.modulate.a = 1.0
	refresh_balance()
	_overflow_box_label.text = "%d" % int(tray_snapshot.get("overflow_count", 0))

	for ch in _mini_tray_hbox.get_children():
		ch.queue_free()
	var items_arr: Array = tray_snapshot.get("items", [])
	for e in items_arr:
		var cell := PanelContainer.new()
		cell.custom_minimum_size = Vector2(96.0, 96.0)
		cell.add_theme_stylebox_override("panel", _make_style(Color("#FAF1E4"), Color("#B8A594"), 2, 14))
		var idef := catalog.get_item(e.get("item_id", &""))
		var ic := TextureRect.new()
		ic.material = UIThemeHelper.icon_filter
		ic.texture = idef.texture if idef != null else null
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		cell.add_child(ic)
		_mini_tray_hbox.add_child(cell)


func refresh_balance() -> void:
	_coins_label.text = "%d" % EconomyManager.coins
	if not _rescue_view.visible:
		return
	var can_3 := EconomyManager.can_afford(EconomyManager.COST_PLAY_ON_3_SLOTS)
	var can_1 := EconomyManager.can_afford(EconomyManager.COST_PLAY_ON_1_SLOT)
	_btn_clear_3.modulate = Color.WHITE if can_3 else Color(0.62, 0.62, 0.66, 0.82)
	_btn_clear_1.modulate = Color.WHITE if can_1 else Color(0.62, 0.62, 0.66, 0.82)
	_no_coins_label.visible = not can_1
	if not can_1:
		_no_coins_label.text = tr("Not enough Coins for Play On (Need %d+)") % EconomyManager.COST_PLAY_ON_1_SLOT


func show_try_again(level_number: int) -> void:
	_stop_no_coins_tween()
	_no_coins_label.visible = false
	visible = true
	_rescue_view.visible = false
	_try_again_card.visible = true
	_hold_btn.visible = false
	_close_btn.visible = false
	_dim_bg.modulate.a = 1.0
	_content_root.modulate.a = 1.0
	refresh_balance()
	_try_again_sub_label.text = tr("Level %d — Ready to give it another shot?") % level_number
	refresh_try_again_lives()
	UIMotion.enter(_try_again_card)


func hide_popup() -> void:
	_stop_no_coins_tween()
	visible = false


func _stop_no_coins_tween() -> void:
	if _no_coins_tween != null and _no_coins_tween.is_valid():
		_no_coins_tween.kill()
	_no_coins_tween = null
	if _no_coins_label != null:
		_no_coins_label.modulate.a = 1.0


func _show_not_enough_coins(required_cost: int) -> void:
	AudioManager.play_sfx(&"blocked")
	_stop_no_coins_tween()
	_no_coins_label.text = tr("Not enough Coins! Need %d (You have %d)") % [required_cost, EconomyManager.coins]
	_no_coins_label.visible = true
	_no_coins_tween = create_tween()
	_no_coins_tween.tween_interval(2.0)
	_no_coins_tween.tween_property(_no_coins_label, "modulate:a", 0.0, 0.25)
	_no_coins_tween.tween_callback(func() -> void:
		_no_coins_label.visible = false
		_no_coins_label.modulate.a = 1.0
	)
	_coin_pill.pivot_offset = _coin_pill.size * 0.5
	var tw := create_tween()
	tw.tween_property(_coin_pill, "scale", Vector2(1.12, 1.12), 0.08)
	tw.tween_property(_coin_pill, "scale", Vector2.ONE, 0.12)


func _on_hold_down() -> void:
	_set_preview_alpha(0.04)


func _on_hold_up() -> void:
	_set_preview_alpha(1.0)


func _set_preview_alpha(alpha: float) -> void:
	if _hold_tween != null and _hold_tween.is_valid():
		_hold_tween.kill()
	_hold_tween = create_tween().set_parallel(true)
	_hold_tween.tween_property(_dim_bg, "modulate:a", alpha, 0.12)
	_hold_tween.tween_property(_content_root, "modulate:a", alpha, 0.12)


static func _make_play_on_card(tag_txt: String, palette: Array, cost: int) -> Dictionary:
	var root := Control.new()
	root.custom_minimum_size = Vector2(460.0, 200.0)

	var b := UIMotion.TouchButton.new()
	b.position = Vector2(0.0, 38.0)
	b.size = Vector2(460.0, 162.0)
	UIThemeHelper.style_rect_button(b, palette, 38, 16)
	root.add_child(b)

	var bh := HBoxContainer.new()
	bh.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bh.offset_bottom = -14.0
	bh.alignment = BoxContainer.ALIGNMENT_CENTER
	bh.add_theme_constant_override("separation", 12)
	bh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(bh)

	var l1 := Label.new()
	l1.text = "Play On"
	l1.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UIThemeHelper.apply_game_label_style(l1, 42, Color.WHITE, palette[0], 9, true)
	l1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bh.add_child(l1)

	var ic := TextureRect.new()
	ic.material = UIThemeHelper.icon_filter
	ic.texture = TEX_COIN
	ic.custom_minimum_size = Vector2(52.0, 52.0)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bh.add_child(ic)

	var l2 := Label.new()
	l2.text = "%d" % cost
	l2.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UIThemeHelper.apply_game_label_style(l2, 42, Color.WHITE, palette[0], 9, true)
	l2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bh.add_child(l2)

	# Tag vàng "Clear 3 slots" / "Clear 1 slot" cỡ lớn gắn sát đỉnh nút Play On
	var tag := PanelContainer.new()
	tag.position = Vector2(82.0, 0.0)
	tag.size = Vector2(296.0, 56.0)
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.add_theme_stylebox_override("panel", UIThemeHelper.RaisedStyle.new(UIThemeHelper.AMBER, 26, 4, 3, 5, 14, 2))
	root.add_child(tag)

	var tl := Label.new()
	tl.text = tag_txt
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UIThemeHelper.apply_game_label_style(tl, 34, Color.WHITE, Color("#6D3B00"), 6, true)
	tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.add_child(tl)

	return {"root": root, "btn": b}


static func _make_style(fill_col: Color, border_col: Color, bw: int, radius: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill_col
	sb.border_color = border_col
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.corner_detail = 16
	sb.anti_aliasing = true
	sb.anti_aliasing_size = 1.5
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb
