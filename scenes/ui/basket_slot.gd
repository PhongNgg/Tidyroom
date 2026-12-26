class_name BasketSlotUI
extends Control
## Giao diện 1 giỏ chứa chủ đạo màu vàng cam chuẩn ảnh tham chiếu:
## - Nút Fill hiển thị giá xu hoặc video khi số dư không đủ.
## - Tên danh mục chữ trắng viền nâu đậm nổi bật ở mặt trước + bộ đếm "0/5" ở rãnh dưới.
## - Giỏ thứ 3 có nút xem video bên dưới ổ khóa.

signal fill_pressed(slot_index: int)
signal unlock_pressed()

const RaisedStyle := preload("res://scenes/ui/raised_style.gd")
const AD_ICON_SIZE := UIThemeHelper.VIDEO_ICON_SIZE
const AD_ROW_SEPARATION := 8
const AD_LABEL_OUTLINE := 5

var slot_index: int = 0

var _bin_container: Control
var _bin_bg: BasketVectorBg
var _fill_btn: Button
var _fill_price: HBoxContainer
var _fill_ad_row: HBoxContainer
var _fill_ad_label: Label
var _fill_label: Label
var _cat_label: Label
var _count_label: Label
var _unlock_btn: Button
var _unlock_ad_label: Label
var _basket_motion: Tween


class BasketVectorBg extends Control:
	var is_locked: bool = false:
		set(value):
			if is_locked != value:
				is_locked = value
				queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w <= 20.0 or h <= 20.0:
			return
		var ci := get_canvas_item()
		var s := minf(w / 310.0, h / 276.0)
		var stroke := 5.5 * s
		if is_locked:
			_draw_locked(ci, w, h, s, stroke)
		else:
			_draw_open(ci, w, h, s, stroke)

	func _draw_open(ci: RID, w: float, h: float, s: float, stroke: float) -> void:
		# Main orange basket body (tight bounds so no shadow bleeds onto the tray below)
		var body_outer := Rect2(w * 0.03, h * 0.31, w * 0.94, h * 0.64)
		RaisedStyle.draw_round_rect(ci, body_outer, 34.0 * s, Color("#6D2A05"), Color("#561F02"))
		var body := body_outer.grow(-stroke)
		RaisedStyle.draw_round_rect(ci, body, 29.0 * s, Color("#FFC74B"), Color("#E67208"))
		# Subtle recessed front label panel
		var inset_outer := Rect2(w * 0.095, h * 0.42, w * 0.81, h * 0.43)
		RaisedStyle.draw_round_rect(ci, inset_outer, 20.0 * s, Color("#C95D07"), Color("#FFD97A"))
		var inset := inset_outer.grow(-3.2 * s)
		RaisedStyle.draw_round_rect(ci, inset, 17.0 * s, Color("#FFB333"), Color("#EC7C0C"))
		# Dark recessed pill at bottom for counter "0/5"
		var pill := Rect2(w * 0.23, h * 0.765, w * 0.54, h * 0.145)
		RaisedStyle.draw_round_rect(ci, pill, 18.0 * s, Color("#B44A05"), Color("#873103"))
		# Top overhanging rim + dark mouth opening
		var rim_outer := Rect2(0.0, h * 0.21, w, h * 0.185)
		RaisedStyle.draw_round_rect(ci, rim_outer, 24.0 * s, Color("#6D2A05"), Color("#561F02"))
		var rim := rim_outer.grow(-stroke)
		RaisedStyle.draw_round_rect(ci, rim, 19.0 * s, Color("#FFE89A"), Color("#E87E0B"))
		var mouth := Rect2(w * 0.065, h * 0.255, w * 0.87, h * 0.095)
		RaisedStyle.draw_round_rect(ci, mouth, 12.0 * s, Color("#883303"), Color("#C65A0A"))

	func _draw_locked(ci: RID, w: float, h: float, s: float, stroke: float) -> void:
		# Chest body
		var body_outer := Rect2(w * 0.03, h * 0.34, w * 0.94, h * 0.61)
		RaisedStyle.draw_round_rect(ci, body_outer, 34.0 * s, Color("#6E320B"), Color("#562304"))
		var body := body_outer.grow(-stroke)
		RaisedStyle.draw_round_rect(ci, body, 29.0 * s, Color("#E9AB5D"), Color("#BD732C"))
		# Chest lid
		var lid_outer := Rect2(0.0, h * 0.21, w, h * 0.22)
		RaisedStyle.draw_round_rect(ci, lid_outer, 24.0 * s, Color("#6E320B"), Color("#562304"))
		var lid := lid_outer.grow(-stroke)
		RaisedStyle.draw_round_rect(ci, lid, 19.0 * s, Color("#F6C987"), Color("#C98034"))
		var gloss := Rect2(lid.position.x + 8.0 * s, lid.position.y + 4.0 * s, lid.size.x - 16.0 * s, lid.size.y * 0.42)
		RaisedStyle.draw_round_rect(ci, gloss, 12.0 * s, Color("#FFF4D6E0"), Color("#FDE2AD80"))
		# Center clasp plate + keyhole
		var latch_w := w * 0.195
		var latch_h := h * 0.205
		var latch_outer := Rect2((w - latch_w) * 0.5, h * 0.32, latch_w, latch_h)
		RaisedStyle.draw_round_rect(ci, latch_outer, 13.0 * s, Color("#5C2506"), Color("#4B1D04"))
		var latch := latch_outer.grow(-stroke * 0.85)
		RaisedStyle.draw_round_rect(ci, latch, 9.0 * s, Color("#FFF4D8"), Color("#D9A05B"))
		var cx := latch.get_center().x
		var cy := latch.position.y + latch.size.y * 0.40
		var kr := 7.2 * s
		draw_circle(Vector2(cx, cy), kr, Color("#4D1E04"), true, -1.0, true)
		var stem := PackedVector2Array([
			Vector2(cx - kr * 0.52, cy + kr * 0.3),
			Vector2(cx + kr * 0.52, cy + kr * 0.3),
			Vector2(cx + kr * 0.90, latch.end.y - 6.5 * s),
			Vector2(cx - kr * 0.90, latch.end.y - 6.5 * s),
		])
		draw_colored_polygon(stem, Color("#4D1E04"))


func _init(idx: int = 0) -> void:
	slot_index = idx


func _ready() -> void:
	custom_minimum_size = Vector2(304.0, 286.0)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_build_ui()
	resized.connect(_refresh_ad_labels)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_refresh_ad_labels()


func _make_basket_button(description: String, top: float) -> Button:
	var button := UIThemeHelper.make_video_button(description)
	button.icon = null
	button.anchor_left = 0.12
	button.anchor_right = 0.88
	button.anchor_top = top
	button.anchor_bottom = top + 0.21
	_bin_container.add_child(button)
	return button


static func _make_fill_tab_style(bg: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = Color("#6D2A05")
	sb.border_width_left = 5
	sb.border_width_right = 5
	sb.border_width_top = 5
	sb.border_width_bottom = 0
	sb.corner_radius_top_left = 22
	sb.corner_radius_top_right = 22
	sb.corner_radius_bottom_left = 0
	sb.corner_radius_bottom_right = 0
	sb.corner_detail = 16
	sb.anti_aliasing = true
	sb.anti_aliasing_size = 1.5
	return sb


static func _apply_fill_tab_style(button: Button) -> void:
	button.add_theme_stylebox_override("normal", _make_fill_tab_style(Color("#FFBD33")))
	button.add_theme_stylebox_override("hover", _make_fill_tab_style(Color("#FFCC54")))
	button.add_theme_stylebox_override("pressed", _make_fill_tab_style(Color("#E69214")))
	button.add_theme_stylebox_override("disabled", _make_fill_tab_style(Color("#C2B6A8")))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


func _build_ad_row(button: Button, text_key: String, top_inset: float = 0.0, bottom_inset: float = -4.0) -> Dictionary:
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 10.0
	row.offset_right = -10.0
	row.offset_top = top_inset
	row.offset_bottom = bottom_inset
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", AD_ROW_SEPARATION)
	row.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	button.add_child(row)

	var icon := TextureRect.new()
	icon.texture = UIThemeHelper.TEX_REWARDED_VIDEO
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.custom_minimum_size = AD_ICON_SIZE
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(icon)

	var label := Label.new()
	label.text = text_key
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UIThemeHelper.apply_game_label_style(label, 28, Color.WHITE, Color("#6D3200"), AD_LABEL_OUTLINE, true)
	row.add_child(label)
	return {"row": row, "label": label}


func _fit_ad_label(button: Button, label: Label) -> void:
	if button == null or label == null:
		return
	var btn_w := maxf(button.size.x, custom_minimum_size.x * (button.anchor_right - button.anchor_left))
	var usable_text_w := maxf(64.0, btn_w - 32.0 - AD_ICON_SIZE.x - float(AD_ROW_SEPARATION) - float(AD_LABEL_OUTLINE * 2))
	var base_size := 26 if TranslationServer.get_locale() == "vi" else 28
	var display_text := tr(label.text)
	var text_w := UIThemeHelper.FONT_DISPLAY.get_string_size(display_text, HORIZONTAL_ALIGNMENT_LEFT, -1, base_size).x
	var fitted := base_size
	if text_w > usable_text_w and text_w > 0.0:
		fitted = maxi(20, floori(float(base_size) * usable_text_w / text_w))
	label.add_theme_font_size_override("font_size", fitted)


func _refresh_ad_labels() -> void:
	_fit_ad_label(_fill_btn, _fill_ad_label)
	_fit_ad_label(_unlock_btn, _unlock_ad_label)


func _build_ui() -> void:
	_bin_container = Control.new()
	_bin_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_bin_container)

	_bin_bg = BasketVectorBg.new()
	_bin_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bin_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bin_container.add_child(_bin_bg)

	# Nút Fill dạng tai phía trên nắp thùng, nằm gọn hoàn toàn trong vùng 0..0.21 không đè lên viền nắp
	_fill_btn = _make_basket_button("Watch a video to fill this basket", 0.0)
	_apply_fill_tab_style(_fill_btn)
	_bin_container.move_child(_fill_btn, 0)
	_fill_btn.pressed.connect(func() -> void: fill_pressed.emit(slot_index))

	_fill_price = HBoxContainer.new()
	_fill_price.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fill_price.offset_top = 5.0
	_fill_price.offset_bottom = -2.0
	_fill_price.alignment = BoxContainer.ALIGNMENT_CENTER
	_fill_price.add_theme_constant_override("separation", 6)
	_fill_price.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	_fill_btn.add_child(_fill_price)

	var coin := TextureRect.new()
	coin.texture = UIThemeHelper.TEX_COIN
	coin.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	coin.custom_minimum_size = Vector2(34, 34)
	coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_fill_price.add_child(coin)

	_fill_label = Label.new()
	_fill_label.text = str(EconomyManager.COST_FILL_BASKET)
	_fill_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fill_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UIThemeHelper.apply_game_label_style(_fill_label, 32, Color.WHITE, Color("#6D3200"), 5, true)
	_fill_price.add_child(_fill_label)

	var fill_ad := _build_ad_row(_fill_btn, "Fill", 5.0, -2.0)
	_fill_ad_row = fill_ad["row"]
	_fill_ad_label = fill_ad["label"]
	refresh_fill_price()

	# Tên danh mục chữ trắng viền nâu đậm căn giữa mặt trước giỏ
	_cat_label = Label.new()
	_cat_label.anchor_left = 0.08
	_cat_label.anchor_right = 0.92
	_cat_label.anchor_top = 0.42
	_cat_label.anchor_bottom = 0.76
	_cat_label.text = "Pillow"
	_cat_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cat_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_cat_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UIThemeHelper.apply_game_label_style(_cat_label, 40, Color.WHITE, Color("#6D2E00"), 7, true)
	_bin_container.add_child(_cat_label)

	# Bộ đếm "0/5" đặt gọn vào rãnh nâu cam đậm ở đáy mặt trước giỏ
	_count_label = Label.new()
	_count_label.anchor_left = 0.22
	_count_label.anchor_right = 0.78
	_count_label.anchor_top = 0.75
	_count_label.anchor_bottom = 0.92
	_count_label.text = "0/5"
	_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_count_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UIThemeHelper.apply_game_label_style(_count_label, 36, Color.WHITE, Color("#5A2200"), 6, false)
	_bin_container.add_child(_count_label)

	_unlock_btn = _make_basket_button("Watch a video to unlock the third basket", 0.595)
	UIThemeHelper.style_rect_button(_unlock_btn, UIThemeHelper.AMBER, 18, 4, true)
	_unlock_btn.visible = false
	_unlock_btn.pressed.connect(func() -> void: unlock_pressed.emit())
	var unlock_ad := _build_ad_row(_unlock_btn, "Unlock", 0.0, -4.0)
	_unlock_ad_label = unlock_ad["label"]
	_refresh_ad_labels()


func refresh_fill_price() -> void:
	var cost := EconomyManager.COST_FILL_BASKET
	var paid := EconomyManager.can_afford(cost)
	_fill_price.visible = paid
	_fill_ad_row.visible = not paid
	_fill_btn.accessibility_name = tr("Fill basket for %d coins") % cost if paid else tr("Watch a video to fill this basket")
	if not paid:
		_fit_ad_label(_fill_btn, _fill_ad_label)


func update_view(state_dict: Dictionary, can_unlock_more: bool = true) -> void:
	var unlocked: bool = bool(state_dict.get("unlocked", false))
	var has_order: bool = bool(state_dict.get("has_order", false))

	_bin_bg.modulate = EconomyManager.get_selected_skin_tint()

	if not unlocked:
		_unlock_btn.accessibility_name = tr("Watch a video to unlock the third basket")
		_fill_btn.visible = false
		_cat_label.visible = false
		_count_label.visible = false
		_unlock_btn.visible = can_unlock_more
		_unlock_btn.disabled = not can_unlock_more
		_fit_ad_label(_unlock_btn, _unlock_ad_label)
		_bin_bg.is_locked = true
		_bin_container.modulate = Color.WHITE if can_unlock_more else Color(0.75, 0.75, 0.80, 0.55)
		return

	_unlock_btn.visible = false
	_cat_label.visible = true
	_count_label.visible = true
	_bin_bg.is_locked = false

	if not has_order:
		_fill_btn.visible = false
		_cat_label.text = "DONE!"
		_count_label.text = ""
		_bin_container.modulate = Color(0.95, 0.96, 0.90, 0.72)
		return

	_bin_container.modulate = Color.WHITE
	_fill_btn.visible = true
	refresh_fill_price()
	var title := tr(String(state_dict.get("display_name", "")))
	if title != _cat_label.text:
		_cat_label.text = title
		# Fit long single words without splitting them across two lines.
		var usable := maxf(custom_minimum_size.x, size.x) * 0.84 - 12.0
		var text_size := 40
		# Leave space for Vietnamese diacritics above the item counter.
		if TranslationServer.get_locale() == "vi":
			var line_width := UIThemeHelper.FONT_DISPLAY.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
			if line_width > usable:
				text_size = 36
		for word in title.split(" "):
			var width := UIThemeHelper.FONT_DISPLAY.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
			if width > usable:
				text_size = mini(text_size, floori(40.0 * usable / width))
		_cat_label.add_theme_font_size_override("font_size", maxi(30, text_size))
	_count_label.text = "%d/%d" % [int(state_dict.get("collected", 0)), int(state_dict.get("required", 0))]


func get_drop_target_screen_pos() -> Vector2:
	# Transfers start while the previous basket is scaled down to 5%.
	# Aim at the mouth of the replacement in its resting pose.
	return get_global_transform_with_canvas() * (size * Vector2(0.5, 0.30))


func reset_motion() -> void:
	if _basket_motion != null and _basket_motion.is_valid():
		_basket_motion.kill()
	_bin_container.scale = Vector2.ONE


func _start_motion() -> Tween:
	if _basket_motion != null and _basket_motion.is_valid():
		_basket_motion.kill()
	_bin_container.pivot_offset = _bin_container.size * 0.5
	_basket_motion = create_tween()
	return _basket_motion


func play_collect_bounce() -> void:
	var tw := _start_motion()
	tw.tween_property(_bin_container, "scale", Vector2(1.09, 0.92), 0.07).set_trans(Tween.TRANS_BACK)
	tw.tween_property(_bin_container, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func play_complete_swap_anim(on_mid_swap: Callable) -> void:
	_spawn_complete_sparkles()
	var tw := _start_motion()
	tw.tween_property(_bin_container, "scale", Vector2(1.16, 0.88), 0.08).set_trans(Tween.TRANS_BACK)
	tw.tween_property(_bin_container, "scale", Vector2(1.14, 1.16), 0.08).set_trans(Tween.TRANS_BACK)
	tw.tween_property(_bin_container, "scale", Vector2(0.05, 0.05), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		if on_mid_swap.is_valid():
			on_mid_swap.call()
	)
	tw.tween_property(_bin_container, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _spawn_complete_sparkles() -> void:
	var p := CPUParticles2D.new()
	p.position = _bin_container.size * 0.5
	p.one_shot = true
	p.explosiveness = 0.92
	p.amount = 18
	p.lifetime = 0.58
	p.direction = Vector2(0.0, -1.0)
	p.spread = 155.0
	p.initial_velocity_min = 140.0
	p.initial_velocity_max = 320.0
	p.gravity = Vector2(0.0, 480.0)
	p.scale_amount_min = 5.0
	p.scale_amount_max = 11.0
	p.color = Color("#FFD54F")
	_bin_container.add_child(p)
	p.emitting = true
	var cleanup_tw := create_tween()
	cleanup_tw.tween_interval(0.75)
	cleanup_tw.tween_callback(func() -> void:
		if is_instance_valid(p):
			p.queue_free()
	)
