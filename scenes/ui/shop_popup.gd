class_name ShopPopupUI
extends Control
## Popup Cửa hàng chủ đạo Vàng Cam tối ưu chạm Mobile:
## - Tab 1 "Spend Coins": Tiêu xu mua Hồi đầy 5 Tim, Gói Vé Fill (1x/3x/5x) và Skin Giỏ & Khay.
## - Tab 2 "Get Coins": Danh sách gói Xu mua bằng tiền thật (kết nối IAPManager — chưa tích hợp Billing SDK).

signal closed()

const FILL_PACKS := [
	{"id": "fill_1", "title": "1x Fill Ticket", "subtitle": "Auto-collect any open basket", "tickets": 1, "cost": 220, "badge": ""},
	{"id": "fill_3", "title": "3x Fill Tickets", "subtitle": "Save 20% for tough levels", "tickets": 3, "cost": 600, "badge": "SAVE 20%"},
	{"id": "fill_5", "title": "5x Fill Tickets", "subtitle": "Best pack for Hard streaks", "tickets": 5, "cost": 950, "badge": "BEST VALUE"},
]

var _card_root: Control
var _coins_lbl: Label
var _lives_lbl: Label
var _tickets_lbl: Label
var _tab_spend_btn: Button
var _tab_coins_btn: Button
var _spend_list: VBoxContainer
var _coins_list: VBoxContainer
var _scroll: ScrollContainer
var _toast_panel: PanelContainer
var _toast_label: Label
var _toast_tween: Tween
var _active_tab: int = 0 # 0 = Spend Coins, 1 = Get Coins


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	_build_ui()
	EventBus.coins_changed.connect(func(_c: int) -> void:
		if visible:
			_refresh_all()
	)
	EventBus.lives_changed.connect(func(_l: int, _m: int, _n: int) -> void:
		if visible:
			_refresh_all()
	)
	EventBus.fill_tickets_changed.connect(func(_t: int) -> void:
		if visible:
			_refresh_all()
	)
	EventBus.skin_changed.connect(func(_s: String) -> void:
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

	# Khung Shop cỡ lớn tối ưu chạm Mobile (980x1420)
	_card_root = Control.new()
	_card_root.set_anchors_preset(Control.PRESET_CENTER)
	_card_root.offset_left = -490.0
	_card_root.offset_right = 490.0
	_card_root.offset_top = -710.0
	_card_root.offset_bottom = 710.0
	add_child(_card_root)

	var card := PanelContainer.new()
	card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card.offset_top = 56.0
	card.add_theme_stylebox_override("panel", UIThemeHelper.make_popup_panel_style(44, 52))
	_card_root.add_child(card)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 20)
	card.add_child(root_v)

	var top_pad := Control.new()
	top_pad.custom_minimum_size = Vector2(0.0, 28.0)
	root_v.add_child(top_pad)

	# Hàng số dư hiện tại: Coins | Lives | Fill Tickets
	var bal_row := HBoxContainer.new()
	bal_row.alignment = BoxContainer.ALIGNMENT_CENTER
	bal_row.add_theme_constant_override("separation", 16)
	root_v.add_child(bal_row)

	_coins_lbl = _add_balance_pill(bal_row, UIThemeHelper.TEX_COIN, "1200")
	_lives_lbl = _add_balance_pill(bal_row, UIThemeHelper.TEX_HEART, "5/5")
	_tickets_lbl = _add_balance_pill(bal_row, UIThemeHelper.TEX_ICON_FILL, "0")

	# 2 nút Tab cỡ lớn ĐỒNG KÍCH THƯỚC (420x108), viền trắng sắc nét
	var tab_row := HBoxContainer.new()
	tab_row.alignment = BoxContainer.ALIGNMENT_CENTER
	tab_row.add_theme_constant_override("separation", 18)
	root_v.add_child(tab_row)

	_tab_spend_btn = Button.new()
	_tab_spend_btn.text = "Spend Coins"
	_tab_spend_btn.custom_minimum_size = Vector2(416.0, 108.0)
	_tab_spend_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_spend_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx(&"click")
		_select_tab(0)
	)
	tab_row.add_child(_tab_spend_btn)

	_tab_coins_btn = Button.new()
	_tab_coins_btn.text = "Get Coins"
	_tab_coins_btn.custom_minimum_size = Vector2(416.0, 108.0)
	_tab_coins_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_coins_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx(&"click")
		_select_tab(1)
	)
	tab_row.add_child(_tab_coins_btn)

	# Khay kem sáng cuộn mượt chứa danh sách vật phẩm
	var inner := PanelContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inner.add_theme_stylebox_override("panel", UIThemeHelper.make_orange_inner_tray_style(32, 18, 18))
	root_v.add_child(inner)

	_scroll = ScrollContainer.new()
	_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	inner.add_child(_scroll)

	var scroll_root := VBoxContainer.new()
	scroll_root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_root.add_theme_constant_override("separation", 16)
	_scroll.add_child(scroll_root)

	_spend_list = VBoxContainer.new()
	_spend_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_spend_list.add_theme_constant_override("separation", 16)
	scroll_root.add_child(_spend_list)

	_coins_list = VBoxContainer.new()
	_coins_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_coins_list.add_theme_constant_override("separation", 16)
	_coins_list.visible = false
	scroll_root.add_child(_coins_list)

	# Thanh tiêu đề "Shop" bo tròn nổi trên đỉnh popup
	var header_pill := PanelContainer.new()
	header_pill.set_anchors_preset(Control.PRESET_CENTER_TOP)
	header_pill.offset_left = -280.0
	header_pill.offset_right = 280.0
	header_pill.offset_top = 0.0
	header_pill.offset_bottom = 130.0
	header_pill.add_theme_stylebox_override("panel", UIThemeHelper.make_orange_header_pill_style())
	_card_root.add_child(header_pill)

	var title := Label.new()
	title.text = "Shop"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UIThemeHelper.apply_game_label_style(title, 60, Color.WHITE, Color("#6D2E00"), 11, true)
	header_pill.add_child(title)

	# Nút X đỏ tròn cỡ lớn (114x114) chồng góc trên phải
	var close_x := UIThemeHelper.make_close_button(114.0)
	close_x.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	close_x.offset_left = -104.0
	close_x.offset_right = 10.0
	close_x.offset_top = -14.0
	close_x.offset_bottom = 100.0
	close_x.pressed.connect(func() -> void:
		AudioManager.play_sfx(&"click")
		close_popup()
	)
	_card_root.add_child(close_x)

	# Toast phản hồi nổi ở đáy popup Shop (mua thành công / không đủ xu / Coming Soon)
	_toast_panel = PanelContainer.new()
	_toast_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_toast_panel.offset_left = -430.0
	_toast_panel.offset_right = 430.0
	_toast_panel.offset_top = -132.0
	_toast_panel.offset_bottom = -42.0
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tsb := StyleBoxFlat.new()
	tsb.bg_color = Color(0.22, 0.11, 0.02, 0.94)
	tsb.border_color = Color("#FFD54F")
	tsb.set_border_width_all(4)
	tsb.set_corner_radius_all(26)
	tsb.content_margin_left = 24
	tsb.content_margin_right = 24
	tsb.content_margin_top = 12
	tsb.content_margin_bottom = 12
	_toast_panel.add_theme_stylebox_override("panel", tsb)
	_toast_panel.visible = false
	_card_root.add_child(_toast_panel)

	_toast_label = Label.new()
	_toast_label.text = ""
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UIThemeHelper.apply_game_label_style(_toast_label, 28, Color.WHITE, Color("#3B1A00"), 5, false)
	_toast_panel.add_child(_toast_label)


func open_popup(initial_tab: int = 0) -> void:
	EconomyManager.refresh_life_regeneration()
	visible = true
	_toast_panel.visible = false
	_select_tab(initial_tab)
	_card_root.pivot_offset = _card_root.size * 0.5
	_card_root.scale = Vector2(0.86, 0.86)
	var tw := create_tween()
	tw.tween_property(_card_root, "scale", Vector2.ONE, 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func close_popup() -> void:
	visible = false
	closed.emit()


func _select_tab(tab_idx: int) -> void:
	_active_tab = clampi(tab_idx, 0, 1)
	_spend_list.visible = (_active_tab == 0)
	_coins_list.visible = (_active_tab == 1)
	_scroll.scroll_vertical = 0

	if _active_tab == 0:
		UIThemeHelper.style_rect_button(_tab_spend_btn, UIThemeHelper.TEX_BTN_GREEN_RECT, 34, Color("#155A20"), 7, 14, 4, true)
		UIThemeHelper.style_rect_button(_tab_coins_btn, UIThemeHelper.TEX_BTN_YELLOW_RECT, 34, Color("#6D3200"), 7, 14, 4, true)
		_tab_spend_btn.modulate = Color.WHITE
		_tab_coins_btn.modulate = Color(1.0, 1.0, 1.0, 0.80)
	else:
		UIThemeHelper.style_rect_button(_tab_spend_btn, UIThemeHelper.TEX_BTN_YELLOW_RECT, 34, Color("#6D3200"), 7, 14, 4, true)
		UIThemeHelper.style_rect_button(_tab_coins_btn, UIThemeHelper.TEX_BTN_GREEN_RECT, 34, Color("#155A20"), 7, 14, 4, true)
		_tab_spend_btn.modulate = Color(1.0, 1.0, 1.0, 0.80)
		_tab_coins_btn.modulate = Color.WHITE

	_refresh_all()


func _refresh_all() -> void:
	_coins_lbl.text = "%d" % EconomyManager.coins
	_lives_lbl.text = "%d/%d" % [EconomyManager.lives, EconomyManager.MAX_LIVES]
	_tickets_lbl.text = "%d" % EconomyManager.fill_tickets
	_rebuild_spend_tab()
	_rebuild_coins_tab()


func _rebuild_spend_tab() -> void:
	for ch in _spend_list.get_children():
		ch.queue_free()

	_add_section_header(_spend_list, "BOOSTERS & LIVES")

	# 1. Hồi đầy 5 Tim
	var lives_full := (EconomyManager.lives >= EconomyManager.MAX_LIVES)
	var lives_sub := "All lives are full!" if lives_full else "Restore all 5 lives immediately"
	var lives_btn_txt := "FULL" if lives_full else "%d" % EconomyManager.COST_REFILL_LIVES
	var lives_btn_tex := UIThemeHelper.TEX_BTN_GREEN_RECT if not lives_full else UIThemeHelper.TEX_BTN_YELLOW_RECT
	var lives_card := _make_item_row(
		UIThemeHelper.TEX_HEART,
		Color.WHITE,
		"Full Lives (5/5)",
		lives_sub,
		"",
		lives_btn_txt,
		not lives_full,
		lives_btn_tex,
		Color("#155A20") if not lives_full else Color("#6D3200"),
		lives_full,
		func() -> void:
			if EconomyManager.refill_all_lives_with_coins():
				AudioManager.play_sfx(&"basket_done")
				_show_toast("Lives restored to 5/5!")
			else:
				AudioManager.play_sfx(&"blocked")
				_show_toast("Not enough Coins! Switch to 'Get Coins' tab.")
	)
	_spend_list.add_child(lives_card)

	# 2. Gói Vé Fill (1x, 3x, 5x)
	for pack in FILL_PACKS:
		var t_cnt := int(pack["tickets"])
		var cost := int(pack["cost"])
		var card := _make_item_row(
			UIThemeHelper.TEX_ICON_FILL,
			Color.WHITE,
			String(pack["title"]),
			String(pack["subtitle"]),
			String(pack["badge"]),
			"%d" % cost,
			true,
			UIThemeHelper.TEX_BTN_YELLOW_RECT,
			Color("#6D3200"),
			false,
			func() -> void:
				if EconomyManager.buy_fill_pack(t_cnt, cost):
					AudioManager.play_sfx(&"basket_done")
					_show_toast("Added +%d Fill Ticket%s!" % [t_cnt, "s" if t_cnt > 1 else ""])
				else:
					AudioManager.play_sfx(&"blocked")
					_show_toast("Not enough Coins! Need %d Coins." % cost)
		)
		_spend_list.add_child(card)

	# 3. Skin Giỏ & Khay
	_add_section_header(_spend_list, "BASKET & TRAY SKINS")
	for sk in EconomyManager.SKIN_CATALOG:
		var sid := String(sk["id"])
		var sname := String(sk["name"])
		var scost := int(sk["cost"])
		var stint: Color = sk["tint"]
		var is_owned := EconomyManager.owns_skin(sid)
		var is_eq := (EconomyManager.selected_skin == sid)
		var btn_txt := "Equipped" if is_eq else ("Equip" if is_owned else "%d" % scost)
		var show_coin := (not is_owned and scost > 0)
		var btn_tex := UIThemeHelper.TEX_BTN_GREEN_RECT if is_owned else UIThemeHelper.TEX_BTN_YELLOW_RECT
		var out_col := Color("#155A20") if is_owned else Color("#6D3200")
		var sub := "Currently active theme" if is_eq else ("Owned • Tap to apply" if is_owned else "Customizes all baskets & tray")
		var sk_card := _make_item_row(
			UIThemeHelper.TEX_BIN_OPEN_ORANGE,
			stint,
			sname,
			sub,
			"ACTIVE" if is_eq else "",
			btn_txt,
			show_coin,
			btn_tex,
			out_col,
			is_eq,
			func() -> void:
				var res := EconomyManager.buy_or_equip_skin(sid)
				if res == "purchased":
					AudioManager.play_sfx(&"win")
					_show_toast("Unlocked & equipped %s!" % sname)
				elif res == "equipped":
					AudioManager.play_sfx(&"click")
					_show_toast("Equipped %s!" % sname)
				else:
					AudioManager.play_sfx(&"blocked")
					_show_toast("Need %d Coins for %s!" % [scost, sname])
		)
		_spend_list.add_child(sk_card)


func _rebuild_coins_tab() -> void:
	for ch in _coins_list.get_children():
		ch.queue_free()

	_add_section_header(_coins_list, "COIN PACKS (IN-APP PURCHASES)")

	for pack in IAPManager.REAL_MONEY_PACKS:
		var sku := String(pack["sku_id"])
		var is_one_time := bool(pack.get("one_time", false))
		var already_owned := is_one_time and IAPManager.is_one_time_purchased(sku)
		var price_txt := "OWNED" if already_owned else String(pack["price_display"])
		var btn_tex := UIThemeHelper.TEX_BTN_GREEN_RECT if not already_owned else UIThemeHelper.TEX_BTN_YELLOW_RECT
		var row := _make_item_row(
			UIThemeHelper.TEX_COIN,
			Color.WHITE,
			String(pack["title"]),
			String(pack["subtitle"]),
			String(pack.get("badge", "")),
			price_txt,
			false,
			btn_tex,
			Color("#155A20") if not already_owned else Color("#6D3200"),
			already_owned,
			func() -> void:
				AudioManager.play_sfx(&"click")
				IAPManager.request_purchase(sku)
		)
		_coins_list.add_child(row)

	var note := Label.new()
	note.text = "Real-money purchases (Google Play / App Store IAP) are prepared and will be activated at store launch."
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_font_size_override("font_size", 22)
	note.add_theme_color_override("font_color", Color("#9B6B38"))
	_coins_list.add_child(note)


func _make_item_row(
	icon_tex: Texture2D,
	icon_tint: Color,
	title_txt: String,
	subtitle_txt: String,
	badge_txt: String,
	btn_txt: String,
	show_coin_icon: bool,
	btn_tex: Texture2D,
	btn_outline: Color,
	is_disabled: bool,
	on_pressed: Callable
) -> PanelContainer:
	var row_panel := PanelContainer.new()
	row_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var rsb := StyleBoxFlat.new()
	rsb.bg_color = Color("#FFFFFF")
	rsb.border_color = Color("#FFD68A")
	rsb.set_border_width_all(4)
	rsb.set_corner_radius_all(26)
	rsb.content_margin_left = 18
	rsb.content_margin_right = 18
	rsb.content_margin_top = 14
	rsb.content_margin_bottom = 14
	row_panel.add_theme_stylebox_override("panel", rsb)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 16)
	row_panel.add_child(hb)

	# Khung icon bên trái
	var ic_bg := PanelContainer.new()
	ic_bg.custom_minimum_size = Vector2(108.0, 108.0)
	ic_bg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var isb := StyleBoxFlat.new()
	isb.bg_color = Color("#FFF4DE")
	isb.border_color = Color("#FFE0A3")
	isb.set_border_width_all(3)
	isb.set_corner_radius_all(22)
	isb.content_margin_left = 12
	isb.content_margin_right = 12
	isb.content_margin_top = 12
	isb.content_margin_bottom = 12
	ic_bg.add_theme_stylebox_override("panel", isb)
	hb.add_child(ic_bg)

	var ic := TextureRect.new()
	ic.texture = icon_tex
	ic.modulate = icon_tint
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic_bg.add_child(ic)

	# Cột thông tin giữa
	var info_v := VBoxContainer.new()
	info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info_v.add_theme_constant_override("separation", 4)
	hb.add_child(info_v)

	var title_h := HBoxContainer.new()
	title_h.add_theme_constant_override("separation", 10)
	info_v.add_child(title_h)

	var t_lbl := Label.new()
	t_lbl.text = title_txt
	t_lbl.add_theme_font_size_override("font_size", 32)
	t_lbl.add_theme_color_override("font_color", Color("#5A2800"))
	title_h.add_child(t_lbl)

	if not badge_txt.is_empty():
		var b_pill := PanelContainer.new()
		b_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var bsb := StyleBoxFlat.new()
		bsb.bg_color = Color("#FF6D00")
		bsb.set_corner_radius_all(12)
		bsb.content_margin_left = 10
		bsb.content_margin_right = 10
		bsb.content_margin_top = 3
		bsb.content_margin_bottom = 3
		b_pill.add_theme_stylebox_override("panel", bsb)
		title_h.add_child(b_pill)
		var b_lbl := Label.new()
		b_lbl.text = badge_txt
		b_lbl.add_theme_font_size_override("font_size", 18)
		b_lbl.add_theme_color_override("font_color", Color.WHITE)
		b_pill.add_child(b_lbl)

	var sub_lbl := Label.new()
	sub_lbl.text = subtitle_txt
	sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub_lbl.add_theme_font_size_override("font_size", 23)
	sub_lbl.add_theme_color_override("font_color", Color("#8A5A2B"))
	info_v.add_child(sub_lbl)

	# Nút hành động ĐỒNG KÍCH THƯỚC (244x104), viền trắng sắc nét tối ưu chạm Mobile
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(244.0, 104.0)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.disabled = is_disabled
	UIThemeHelper.style_rect_button(btn, btn_tex, 32, btn_outline, 7, 12, 4, true)
	btn.pressed.connect(func() -> void:
		if on_pressed.is_valid():
			on_pressed.call()
	)
	hb.add_child(btn)

	if show_coin_icon:
		var bh := HBoxContainer.new()
		bh.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		bh.offset_bottom = -10.0
		bh.alignment = BoxContainer.ALIGNMENT_CENTER
		bh.add_theme_constant_override("separation", 8)
		bh.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(bh)

		var c_ic := TextureRect.new()
		c_ic.texture = UIThemeHelper.TEX_COIN
		c_ic.custom_minimum_size = Vector2(38.0, 38.0)
		c_ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		c_ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		c_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		c_ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bh.add_child(c_ic)

		var c_lbl := Label.new()
		c_lbl.text = btn_txt
		c_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		UIThemeHelper.apply_game_label_style(c_lbl, 32, Color.WHITE, btn_outline, 7, true)
		c_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bh.add_child(c_lbl)
	else:
		btn.text = btn_txt

	return row_panel


func _add_balance_pill(parent: HBoxContainer, icon_tex: Texture2D, init_txt: String) -> Label:
	var pill := PanelContainer.new()
	pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#FFF4DE")
	sb.border_color = Color.WHITE
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(24)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	pill.add_theme_stylebox_override("panel", sb)
	parent.add_child(pill)

	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 8)
	pill.add_child(hb)

	var ic := TextureRect.new()
	ic.texture = icon_tex
	ic.custom_minimum_size = Vector2(40.0, 40.0)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hb.add_child(ic)

	var lbl := Label.new()
	lbl.text = init_txt
	lbl.add_theme_font_size_override("font_size", 32)
	lbl.add_theme_color_override("font_color", Color("#6D3200"))
	hb.add_child(lbl)
	return lbl


func _add_section_header(parent: VBoxContainer, txt: String) -> void:
	var lbl := Label.new()
	lbl.text = txt
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	lbl.add_theme_font_size_override("font_size", 24)
	lbl.add_theme_color_override("font_color", Color("#9E5B16"))
	parent.add_child(lbl)


func _on_iap_completed(_sku_id: String, rewards: Dictionary) -> void:
	if not visible:
		return
	AudioManager.play_sfx(&"win")
	_show_toast("Received +%d Coins!" % int(rewards.get("coins", 0)))
	_refresh_all()


func _on_iap_unavailable(_sku_id: String, message: String) -> void:
	if not visible:
		return
	AudioManager.play_sfx(&"click")
	_show_toast(message)


func _show_toast(msg: String) -> void:
	_toast_label.text = msg
	_toast_panel.visible = true
	_toast_panel.modulate.a = 1.0
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(2.0)
	_toast_tween.tween_property(_toast_panel, "modulate:a", 0.0, 0.28)
	_toast_tween.tween_callback(func() -> void:
		_toast_panel.visible = false
	)
