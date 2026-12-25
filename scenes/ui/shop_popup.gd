class_name ShopPopupUI
extends Control
## Popup Cửa hàng chủ đạo Vàng Cam tối ưu chạm Mobile:
## - Chỉ giữ khu vực Get Coins dạng lưới 2 cột ngang gọn gàng, rõ ràng.
## - Chữ to nét đậm (FONT_DISPLAY + viền dày), nút mua dày cao (126px) dễ bấm bằng ngón cái.
## - Kết nối IAPManager (chưa tích hợp Billing SDK thật, sẵn sàng cắm Google Play / StoreKit).

signal closed()

var _card_root: Control
var _coins_lbl: Label
var _grid: GridContainer
var _scroll: ScrollContainer
var _toast_panel: PanelContainer
var _toast_label: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	_build_ui()
	EventBus.coins_changed.connect(func(_c: int) -> void:
		if visible:
			_refresh_all()
	)
	IAPManager.purchase_completed.connect(_on_iap_completed)
	IAPManager.purchase_unavailable.connect(_on_iap_unavailable)


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.06, 0.04, 0.02, 0.78)
	add_child(bg)

	# Khung Shop cỡ lớn tối ưu chạm Mobile (990x1440, chừa khoảng sạch bên dưới cho Toast)
	_card_root = Control.new()
	_card_root.set_anchors_preset(Control.PRESET_CENTER)
	_card_root.offset_left = -495.0
	_card_root.offset_right = 495.0
	_card_root.offset_top = -755.0
	_card_root.offset_bottom = 685.0
	add_child(_card_root)

	var card := PanelContainer.new()
	card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card.offset_top = 58.0
	card.add_theme_stylebox_override("panel", UIThemeHelper.make_popup_panel_style(40, 48))
	_card_root.add_child(card)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 20)
	card.add_child(root_v)

	var top_pad := Control.new()
	top_pad.custom_minimum_size = Vector2(0.0, 30.0)
	root_v.add_child(top_pad)

	# Thanh số dư Xu nổi bật căn giữa phía trên lưới gói Xu
	var bal_pill := PanelContainer.new()
	bal_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var bsb := StyleBoxFlat.new()
	bsb.bg_color = Color("#FFF6E5")
	bsb.border_color = Color.WHITE
	bsb.border_width_left = 5
	bsb.border_width_right = 5
	bsb.border_width_top = 5
	bsb.border_width_bottom = 8
	bsb.set_corner_radius_all(32)
	bsb.shadow_color = Color(0.28, 0.11, 0.0, 0.22)
	bsb.shadow_size = 6
	bsb.shadow_offset = Vector2(0.0, 3.0)
	bsb.content_margin_left = 34
	bsb.content_margin_right = 38
	bsb.content_margin_top = 10
	bsb.content_margin_bottom = 10
	bal_pill.add_theme_stylebox_override("panel", bsb)
	root_v.add_child(bal_pill)

	var bal_hb := HBoxContainer.new()
	bal_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	bal_hb.add_theme_constant_override("separation", 14)
	bal_pill.add_child(bal_hb)

	var bal_ic := TextureRect.new()
	bal_ic.texture = UIThemeHelper.TEX_COIN
	bal_ic.material = UIThemeHelper.icon_filter
	bal_ic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	bal_ic.custom_minimum_size = Vector2(62.0, 62.0)
	bal_ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bal_ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bal_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	bal_hb.add_child(bal_ic)

	_coins_lbl = Label.new()
	_coins_lbl.text = "1,200"
	_coins_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UIThemeHelper.apply_game_label_style(_coins_lbl, 48, Color("#FFB300"), Color("#5C2500"), 10, true)
	bal_hb.add_child(_coins_lbl)

	# Khay kem sáng cuộn mượt chứa lưới 2 cột ngang
	var inner := PanelContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inner.add_theme_stylebox_override("panel", UIThemeHelper.make_orange_inner_tray_style(32, 18, 18))
	root_v.add_child(inner)

	_scroll = ScrollContainer.new()
	_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scroll.scroll_deadzone = 14
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	inner.add_child(_scroll)

	var scroll_v := VBoxContainer.new()
	scroll_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_v.add_theme_constant_override("separation", 18)
	_scroll.add_child(scroll_v)

	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 18)
	_grid.add_theme_constant_override("v_separation", 20)
	scroll_v.add_child(_grid)

	var note := Label.new()
	note.text = "In-App Purchases will be activated at store launch."
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_font_override("font", UIThemeHelper.FONT_DISPLAY)
	note.add_theme_font_size_override("font_size", 26)
	note.add_theme_color_override("font_color", Color("#9B6228"))
	scroll_v.add_child(note)

	# Thanh tiêu đề "Get Coins" bo tròn nổi trên đỉnh popup
	var header_pill := PanelContainer.new()
	header_pill.set_anchors_preset(Control.PRESET_CENTER_TOP)
	header_pill.offset_left = -310.0
	header_pill.offset_right = 310.0
	header_pill.offset_top = 0.0
	header_pill.offset_bottom = 136.0
	header_pill.add_theme_stylebox_override("panel", UIThemeHelper.make_orange_header_pill_style())
	_card_root.add_child(header_pill)

	var title := Label.new()
	title.text = "Get Coins"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UIThemeHelper.apply_game_label_style(title, 62, Color.WHITE, Color("#6D2E00"), 12, true)
	header_pill.add_child(title)

	# Nút X đỏ tròn cỡ lớn (116x116) chồng góc trên phải
	var close_x := UIThemeHelper.make_close_button(116.0)
	close_x.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	close_x.offset_left = -104.0
	close_x.offset_right = 12.0
	close_x.offset_top = -14.0
	close_x.offset_bottom = 102.0
	close_x.pressed.connect(func() -> void:
		AudioManager.play_sfx(&"click")
		close_popup()
	)
	_card_root.add_child(close_x)

	# Toast dùng chung 100% style với GameplayHUD, đặt tách biệt ngay dưới khung popup (không đè lên khung)
	_toast_panel = PanelContainer.new()
	_toast_panel.set_anchors_preset(Control.PRESET_CENTER)
	_toast_panel.offset_top = 724.0
	_toast_panel.offset_bottom = 818.0
	_toast_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.hide()
	add_child(_toast_panel)

	_toast_label = Label.new()
	_toast_label.text = ""
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UIThemeHelper.apply_game_label_style(_toast_label, 40, Color.WHITE, Color("#391D20"), 8, false)
	_toast_panel.add_child(_toast_label)


func open_popup(_initial_tab: int = 0) -> void:
	visible = true
	_toast_panel.visible = false
	_scroll.scroll_vertical = 0
	_refresh_all()
	UIMotion.enter(_card_root)


func close_popup() -> void:
	_toast_panel.hide()
	UIMotion.dismiss(self, _card_root, closed.emit)


func _refresh_all() -> void:
	_coins_lbl.text = _format_number(EconomyManager.coins)
	_rebuild_coin_grid()


func _rebuild_coin_grid() -> void:
	for ch in _grid.get_children():
		ch.queue_free()

	for pack in IAPManager.REAL_MONEY_PACKS:
		_grid.add_child(_make_pack_tile(pack))


func _make_pack_tile(pack: Dictionary) -> PanelContainer:
	var sku := String(pack["sku_id"])
	var coins_amt := int(pack.get("coins", 0))
	var fill_cnt := int(pack.get("fill_tickets", 0))
	var refill_lives := bool(pack.get("refill_lives", false))
	var badge_txt := String(pack.get("badge", ""))
	var is_one_time := bool(pack.get("one_time", false))
	var already_owned := is_one_time and IAPManager.is_one_time_purchased(sku)
	var is_featured := (sku == "com.ngpdroid.tidyroom.starter")

	# Thẻ gói Xu dày dặn kiểu 3D bo tròn lớn (2 ô ngang đều tăm tắp)
	var tile := PanelContainer.new()
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tile.custom_minimum_size = Vector2(0.0, 412.0)

	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#FFF3D4") if is_featured else Color("#FFFFFF")
	sb.border_color = Color("#FF8F00") if is_featured else Color("#FFCC70")
	sb.border_width_left = 5
	sb.border_width_right = 5
	sb.border_width_top = 5
	sb.border_width_bottom = 11
	sb.set_corner_radius_all(30)
	sb.shadow_color = Color(0.32, 0.14, 0.0, 0.16)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0.0, 4.0)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 14
	sb.content_margin_bottom = 18
	tile.add_theme_stylebox_override("panel", sb)

	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 8)
	tile.add_child(v)

	# Dải nhãn nổi bật ở đỉnh thẻ (giữ cùng chiều cao để 2 cột ngang luôn thẳng hàng nhau)
	var badge_slot := CenterContainer.new()
	badge_slot.custom_minimum_size = Vector2(0.0, 42.0)
	v.add_child(badge_slot)

	if not badge_txt.is_empty():
		var b_pill := PanelContainer.new()
		var bsb := StyleBoxFlat.new()
		bsb.bg_color = Color("#FF5722") if is_featured else Color("#FF8F00")
		bsb.border_color = Color.WHITE
		bsb.set_border_width_all(3)
		bsb.set_corner_radius_all(18)
		bsb.content_margin_left = 16
		bsb.content_margin_right = 16
		bsb.content_margin_top = 4
		bsb.content_margin_bottom = 4
		b_pill.add_theme_stylebox_override("panel", bsb)
		badge_slot.add_child(b_pill)

		var b_lbl := Label.new()
		b_lbl.text = badge_txt
		UIThemeHelper.apply_game_label_style(b_lbl, 24, Color.WHITE, Color("#6D1E00"), 6, false)
		b_pill.add_child(b_lbl)

	# Icon xu vàng cỡ lớn nổi bật chính giữa thẻ
	var ic_wrap := CenterContainer.new()
	ic_wrap.custom_minimum_size = Vector2(0.0, 114.0)
	v.add_child(ic_wrap)

	var ic := TextureRect.new()
	ic.texture = UIThemeHelper.TEX_COIN
	ic.material = UIThemeHelper.icon_filter
	ic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	ic.custom_minimum_size = Vector2(110.0, 110.0)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic_wrap.add_child(ic)

	# Số lượng Xu cực to, nét đậm viền nâu cam
	var amt_lbl := Label.new()
	amt_lbl.text = _format_number(coins_amt)
	amt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UIThemeHelper.apply_game_label_style(amt_lbl, 56, Color("#FFD54F"), Color("#6D2800"), 12, true)
	v.add_child(amt_lbl)

	# Dòng mô tả gọn đậm (tên gói hoặc bonus đi kèm)
	var perk_txt := String(pack["title"])
	if fill_cnt > 0 and refill_lives:
		perk_txt = "+%dx Fill • Full Lives" % fill_cnt
	elif badge_txt.begins_with("+"):
		perk_txt = "%s Bonus" % badge_txt
	var sub_lbl := Label.new()
	sub_lbl.text = perk_txt
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_lbl.add_theme_font_override("font", UIThemeHelper.FONT_DISPLAY)
	sub_lbl.add_theme_font_size_override("font_size", 28)
	sub_lbl.add_theme_color_override("font_color", Color("#7A3900"))
	v.add_child(sub_lbl)

	# Nút mua giá tiền DÀY & CAO (128px), rộng hết thẻ, chữ cực to nét đậm dễ bấm Mobile
	var price_txt := "OWNED" if already_owned else String(pack["price_display"])
	var btn_tex := UIThemeHelper.TEX_BTN_GREEN_RECT if not already_owned else UIThemeHelper.TEX_BTN_YELLOW_RECT
	var btn_out := Color("#0F4F19") if not already_owned else Color("#6D3200")

	var buy_btn := UIMotion.TouchButton.new()
	buy_btn.text = price_txt
	buy_btn.custom_minimum_size = Vector2(0.0, 128.0)
	buy_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buy_btn.disabled = already_owned
	UIThemeHelper.style_rect_button(buy_btn, btn_tex, 46, btn_out, 10, 14, 6, true)
	buy_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx(&"click")
		IAPManager.request_purchase(sku)
	)
	v.add_child(buy_btn)

	return tile


static func _format_number(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	var count := 0
	for i in range(s.length() - 1, -1, -1):
		if count > 0 and count % 3 == 0:
			out = "," + out
		out = s[i] + out
		count += 1
	return ("-" + out) if n < 0 else out


func _on_iap_completed(_sku_id: String, rewards: Dictionary) -> void:
	if not visible:
		return
	AudioManager.play_sfx(&"win")
	_show_toast("Received +%s Coins!" % _format_number(int(rewards.get("coins", 0))), Color("#127A69"))
	_refresh_all()


func _on_iap_unavailable(_sku_id: String, message: String) -> void:
	if not visible:
		return
	AudioManager.play_sfx(&"click")
	_show_toast(message, Color("#B53248"))


func _show_toast(msg: String, color: Color = Color("#B53248"), seconds: float = 1.8) -> void:
	_toast_label.text = msg
	var width := UIThemeHelper.FONT_DISPLAY.get_string_size(msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
	var half := clampf(width * 0.5 + 48.0, 198.0, 495.0)
	_toast_panel.offset_left = -half
	_toast_panel.offset_right = half
	_toast_panel.add_theme_stylebox_override("panel", UIThemeHelper.make_game_banner_style(color, Color("#FFF4CB"), 46, 34, 14))
	UIMotion.toast(_toast_panel, seconds)
