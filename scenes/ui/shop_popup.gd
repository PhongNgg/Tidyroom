class_name ShopPopupUI
extends Control
## Popup Cửa hàng chủ đạo Vàng Cam tối ưu chạm Mobile:
## - Chỉ giữ khu vực Get Coins dạng lưới 2 cột ngang gọn gàng, rõ ràng.
## - Chữ to nét đậm (FONT_DISPLAY + viền dày), nút mua dày cao (126px) dễ bấm bằng ngón cái.
## - Kết nối IAPManager (chưa tích hợp Billing SDK thật, sẵn sàng cắm Google Play / StoreKit).

signal closed()

const NO_POINTER := -2
const MOUSE_POINTER := -1

var _card_root: Control
var _coins_lbl: Label
var _grid: GridContainer
var _scroll: ScrollContainer
var _restore_btn: Button
var _toast_panel: PanelContainer
var _toast_label: Label
var _pointer := NO_POINTER
var _last_y := 0.0
var _dragging := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	_build_ui()
	visibility_changed.connect(_end_drag)
	EventBus.coins_changed.connect(_on_coins_changed)
	IAPManager.store_ready_changed.connect(_on_store_state_changed)
	IAPManager.product_price_updated.connect(_on_iap_price_updated)
	IAPManager.purchase_completed.connect(_on_iap_completed)
	IAPManager.purchase_pending.connect(_on_iap_pending)
	IAPManager.purchase_cancelled.connect(_on_iap_cancelled)
	IAPManager.purchase_unavailable.connect(_on_iap_unavailable)
	IAPManager.restore_completed.connect(_on_iap_restore_completed)


func _exit_tree() -> void:
	if EventBus.coins_changed.is_connected(_on_coins_changed):
		EventBus.coins_changed.disconnect(_on_coins_changed)
	if IAPManager.store_ready_changed.is_connected(_on_store_state_changed):
		IAPManager.store_ready_changed.disconnect(_on_store_state_changed)
	if IAPManager.product_price_updated.is_connected(_on_iap_price_updated):
		IAPManager.product_price_updated.disconnect(_on_iap_price_updated)
	if IAPManager.purchase_completed.is_connected(_on_iap_completed):
		IAPManager.purchase_completed.disconnect(_on_iap_completed)
	if IAPManager.purchase_pending.is_connected(_on_iap_pending):
		IAPManager.purchase_pending.disconnect(_on_iap_pending)
	if IAPManager.purchase_cancelled.is_connected(_on_iap_cancelled):
		IAPManager.purchase_cancelled.disconnect(_on_iap_cancelled)
	if IAPManager.purchase_unavailable.is_connected(_on_iap_unavailable):
		IAPManager.purchase_unavailable.disconnect(_on_iap_unavailable)
	if IAPManager.restore_completed.is_connected(_on_iap_restore_completed):
		IAPManager.restore_completed.disconnect(_on_iap_restore_completed)


func _on_coins_changed(_coins: int) -> void:
	if visible:
		_refresh_all()


# Observe the press before a price button or panel can consume the GUI event.
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or _card_root.mouse_behavior_recursive == Control.MOUSE_BEHAVIOR_DISABLED:
		return
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventScreenTouch:
		_pointer_event(event.index, event.position, event.pressed and not event.canceled)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_pointer_event(MOUSE_POINTER, event.position, event.pressed)
	elif event is InputEventScreenDrag and event.index == _pointer:
		_drag_to(event.position.y)
	elif event is InputEventMouseMotion and _pointer == MOUSE_POINTER:
		if event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_drag_to(event.position.y)
		else:
			_end_drag()


func _pointer_event(id: int, pos: Vector2, pressed: bool) -> void:
	if not pressed:
		if id == _pointer:
			_end_drag()
		return
	if _pointer != NO_POINTER or not _scroll.get_global_rect().has_point(pos):
		return
	var bar := _scroll.get_v_scroll_bar()
	if bar.visible and bar.get_global_rect().has_point(pos):
		return
	_pointer = id
	_last_y = pos.y


func _drag_to(y: float) -> void:
	var delta := _last_y - y
	if not _dragging:
		if absf(delta) < _scroll.scroll_deadzone:
			return
		_dragging = true
		# Cancel the pending button press even if its face moves under the finger.
		_scroll.propagate_notification(NOTIFICATION_SCROLL_BEGIN)
	_scroll.get_v_scroll_bar().value += delta
	_last_y = y
	get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_end_drag()


func _end_drag() -> void:
	if _dragging:
		_scroll.propagate_notification(NOTIFICATION_SCROLL_END)
	_dragging = false
	_pointer = NO_POINTER


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = UIThemeHelper.DIM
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
	card.add_theme_stylebox_override("panel", UIThemeHelper.make_popup_panel_style(52, 52))
	_card_root.add_child(card)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 20)
	card.add_child(root_v)

	var top_pad := Control.new()
	top_pad.custom_minimum_size = Vector2(0.0, 52.0)
	root_v.add_child(top_pad)

	# Thanh số dư Xu nổi bật căn giữa phía trên lưới gói Xu
	var bal_pill := PanelContainer.new()
	bal_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	bal_pill.add_theme_stylebox_override("panel", UIThemeHelper.RaisedStyle.new(
		UIThemeHelper.CREAM, 48, 6, 0, 9, 42, 12, false))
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
	UIThemeHelper.apply_game_label_style(_coins_lbl, 48, Color("#FFCE32"), UIThemeHelper.INK, 12, true)
	bal_hb.add_child(_coins_lbl)

	# Khay kem sáng cuộn mượt chứa lưới 2 cột ngang
	var inner := PanelContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inner.add_theme_stylebox_override("panel", UIThemeHelper.make_orange_inner_tray_style(46, 24, 24))
	root_v.add_child(inner)

	_scroll = ScrollContainer.new()
	_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scroll.scroll_deadzone = 14
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	var bar := _scroll.get_v_scroll_bar()
	var track := StyleBoxFlat.new()
	track.bg_color = Color("#F0CC8E")
	track.set_corner_radius_all(9)
	track.corner_detail = 12
	track.anti_aliasing = true
	track.anti_aliasing_size = 1.5
	track.content_margin_left = 7
	track.content_margin_right = 7
	bar.add_theme_stylebox_override("scroll", track)
	var thumb := track.duplicate() as StyleBoxFlat
	thumb.bg_color = Color("#D87313")
	for state in ["grabber", "grabber_highlight", "grabber_pressed"]:
		bar.add_theme_stylebox_override(state, thumb)
	inner.add_child(_scroll)

	var gutter := MarginContainer.new()
	# Stop emulated mouse drags here so the native scroller cannot move twice.
	gutter.mouse_filter = Control.MOUSE_FILTER_STOP
	gutter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gutter.add_theme_constant_override("margin_right", 14)
	_scroll.add_child(gutter)

	var scroll_v := VBoxContainer.new()
	scroll_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_v.add_theme_constant_override("separation", 28)
	gutter.add_child(scroll_v)

	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 20)
	_grid.add_theme_constant_override("v_separation", 24)
	scroll_v.add_child(_grid)

	_restore_btn = UIMotion.TouchButton.new()
	_restore_btn.text = "Restore Purchases"
	_restore_btn.custom_minimum_size = Vector2(420.0, 92.0)
	_restore_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	UIThemeHelper.style_rect_button(_restore_btn, UIThemeHelper.AMBER, 34, 10, true)
	_restore_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx(&"click")
		IAPManager.restore_purchases()
		_refresh_all()
	)
	scroll_v.add_child(_restore_btn)

	UIThemeHelper.add_popup_header(_card_root, "Get Coins", func() -> void:
		AudioManager.play_sfx(&"click")
		close_popup()
	)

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
	_end_drag()
	_toast_panel.hide()
	UIMotion.dismiss(self, _card_root, closed.emit)


func _refresh_all() -> void:
	_coins_lbl.text = _format_number(EconomyManager.coins)
	if _restore_btn != null:
		_restore_btn.disabled = IAPManager.is_busy()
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
	var is_featured := (sku == IAPManager.SKU_STARTER)

	# Thẻ gói Xu dày dặn kiểu 3D bo tròn lớn (2 ô ngang đều tăm tắp)
	var tile := PanelContainer.new()
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tile.custom_minimum_size = Vector2(0.0, 412.0)

	var palette := UIThemeHelper.HONEY if is_featured else UIThemeHelper.CREAM
	tile.add_theme_stylebox_override("panel", UIThemeHelper.RaisedStyle.new(
		palette, 42, 7, 0, 12, 20, 20, false))

	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 8)
	tile.add_child(v)

	# Dải nhãn nổi bật ở đỉnh thẻ (giữ cùng chiều cao để 2 cột ngang luôn thẳng hàng nhau)
	var badge_slot := CenterContainer.new()
	badge_slot.custom_minimum_size = Vector2(0.0, 56.0)
	v.add_child(badge_slot)

	if not badge_txt.is_empty():
		var b_pill := PanelContainer.new()
		var badge_palette := UIThemeHelper.DANGER if is_featured else UIThemeHelper.AMBER
		b_pill.add_theme_stylebox_override("panel", UIThemeHelper.RaisedStyle.new(
			badge_palette, 28, 4, 0, 6, 24, 6))
		badge_slot.add_child(b_pill)

		var b_lbl := Label.new()
		b_lbl.text = badge_txt
		UIThemeHelper.apply_game_label_style(b_lbl, 30, Color.WHITE, badge_palette[0], 7, false)
		b_pill.add_child(b_lbl)

	# Icon xu vàng cỡ lớn nổi bật chính giữa thẻ
	var coins := Control.new()
	coins.custom_minimum_size = Vector2(250, 114)
	coins.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	coins.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(coins)
	for side in [-1, 1]:
		if coins_amt >= 8000:
			_add_coin(coins, Vector2(125 + side * 74, 30), 76)
		if coins_amt >= 3500:
			_add_coin(coins, Vector2(125 + side * 98, 64), 82)
		if coins_amt >= 1500:
			_add_coin(coins, Vector2(125 + side * 54, 70), 98)
	_add_coin(coins, Vector2(125, 54), 126)

	# Số lượng Xu cực to, nét đậm viền nâu cam
	var amt_lbl := Label.new()
	amt_lbl.text = _format_number(coins_amt)
	amt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UIThemeHelper.apply_game_label_style(amt_lbl, 58, Color("#FFD54F"), UIThemeHelper.INK, 14, true)
	v.add_child(amt_lbl)

	# Dòng mô tả gọn đậm (tên gói hoặc bonus đi kèm)
	var perk_txt := String(pack["title"])
	if fill_cnt > 0 and refill_lives:
		perk_txt = tr("+%dx Fill • Full Lives") % fill_cnt
	elif refill_lives:
		perk_txt = tr("+ Full Lives")
	elif badge_txt.begins_with("+"):
		perk_txt = tr("%s Bonus") % badge_txt
	var sub_lbl := Label.new()
	sub_lbl.text = perk_txt
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_lbl.add_theme_font_override("font", UIThemeHelper.FONT_DISPLAY)
	sub_lbl.add_theme_font_size_override("font_size", 30)
	sub_lbl.add_theme_color_override("font_color", UIThemeHelper.INK)
	v.add_child(sub_lbl)

	# Nút mua giá tiền DÀY & CAO (128px), rộng hết thẻ, chữ cực to nét đậm dễ bấm Mobile
	var price_txt := "OWNED" if already_owned else IAPManager.get_formatted_price(sku)
	var buy_btn := UIMotion.TouchButton.new()
	buy_btn.text = price_txt
	buy_btn.custom_minimum_size = Vector2(0.0, 128.0)
	buy_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buy_btn.disabled = already_owned or IAPManager.is_busy()
	UIThemeHelper.style_rect_button(buy_btn, UIThemeHelper.ACTION, 50, 14)
	buy_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx(&"click")
		IAPManager.request_purchase(sku)
		if visible:
			_refresh_all()
	)
	v.add_child(buy_btn)

	return tile


static func _add_coin(parent: Control, center: Vector2, diameter: float) -> void:
	var coin := TextureRect.new()
	coin.texture = UIThemeHelper.TEX_COIN
	coin.material = UIThemeHelper.icon_filter
	coin.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	coin.size = Vector2.ONE * diameter
	coin.position = center - coin.size * 0.5
	coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(coin)


static func _format_number(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	var count := 0
	for i in range(s.length() - 1, -1, -1):
		if count > 0 and count % 3 == 0:
			out = ("." if TranslationServer.get_locale() == "vi" else ",") + out
		out = s[i] + out
		count += 1
	return ("-" + out) if n < 0 else out


func _on_store_state_changed(_ready: bool) -> void:
	if visible:
		_refresh_all()


func _on_iap_price_updated(_sku_id: String, _formatted_price: String) -> void:
	if visible:
		_refresh_all()


func _on_iap_completed(_sku_id: String, rewards: Dictionary) -> void:
	if not visible:
		return
	AudioManager.play_sfx(&"win")
	var coins_txt := _format_number(int(rewards.get("coins", 0)))
	if bool(rewards.get("refill_lives", false)):
		_show_toast(tr("Received +%s Coins & Full Lives!") % coins_txt, Color("#127A69"))
	else:
		_show_toast(tr("Received +%s Coins!") % coins_txt, Color("#127A69"))
	_refresh_all()


func _on_iap_pending(_sku_id: String) -> void:
	if not visible:
		return
	AudioManager.play_sfx(&"click")
	_show_toast("Purchase pending approval...", Color("#B56B12"))
	_refresh_all()


func _on_iap_cancelled(_sku_id: String) -> void:
	if not visible:
		return
	AudioManager.play_sfx(&"click")
	_show_toast("Purchase cancelled.", Color("#7A5238"))
	_refresh_all()


func _on_iap_unavailable(_sku_id: String, message: String) -> void:
	if not visible:
		return
	AudioManager.play_sfx(&"click")
	_show_toast(message, Color("#B53248"))
	_refresh_all()


func _on_iap_restore_completed(status: int, _reason: String) -> void:
	if not visible:
		return
	if status == IAPManager.RestoreResult.FOUND:
		AudioManager.play_sfx(&"win")
		_show_toast("Purchases restored!", Color("#127A69"))
	elif status == IAPManager.RestoreResult.EMPTY:
		AudioManager.play_sfx(&"click")
		_show_toast("No previous purchases found.", Color("#7A5238"))
	else:
		AudioManager.play_sfx(&"click")
		_show_toast("Could not restore purchases. Please try again.", Color("#B53248"))
	_refresh_all()


func _show_toast(msg: String, color: Color = Color("#B53248"), seconds: float = 1.8) -> void:
	msg = tr(msg)
	_toast_label.text = msg
	var width := UIThemeHelper.FONT_DISPLAY.get_string_size(msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
	var half := clampf(width * 0.5 + 48.0, 198.0, 495.0)
	_toast_panel.offset_left = -half
	_toast_panel.offset_right = half
	_toast_panel.add_theme_stylebox_override("panel", UIThemeHelper.make_game_banner_style(color, Color("#FFF4CB"), 46, 34, 14))
	UIMotion.toast(_toast_panel, seconds)
