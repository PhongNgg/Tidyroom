class_name BasketSlotUI
extends Control
## Giao diện 1 giỏ chứa dùng sprite 3D bin_open_orange / bin_locked_orange:
## - Nút Fill đặt gọn trên tai cam phía trên của giỏ mở (giá xu hoặc quảng cáo).
## - Tên danh mục nằm trên bảng kem mặt trước + bộ đếm "0/5" ở rãnh đáy.
## - Giỏ thứ 3 hiển thị rương khóa với nút xem video mở khóa trên bảng mặt trước.

signal fill_pressed(slot_index: int)
signal unlock_pressed()

const RaisedStyle := preload("res://scenes/ui/raised_style.gd")
const AD_ICON_SIZE := UIThemeHelper.VIDEO_ICON_SIZE
const AD_ROW_SEPARATION := 5
const AD_LABEL_OUTLINE := 4

var slot_index: int = 0

var _bin_container: Control
var _bin_bg: TextureRect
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
	button.anchor_left = 0.242
	button.anchor_right = 0.758
	button.anchor_top = top
	button.anchor_bottom = top + 0.238
	_apply_basket_button_style(button)
	_bin_container.add_child(button)
	return button


static func _apply_basket_button_style(button: Button) -> void:
	var normal := RaisedStyle.new(UIThemeHelper.AMBER, 16.0, 3.0, 3.0, 5.0, 6.0, 2.0)
	var pressed := RaisedStyle.new(UIThemeHelper.AMBER, 16.0, 3.0, 3.0, 2.2, 6.0, 2.0)
	var disabled := RaisedStyle.new(UIThemeHelper.OFF, 16.0, 3.0, 3.0, 5.0, 6.0, 2.0)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", normal)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("disabled", disabled)
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


static func _make_counter_pill_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#A84305")
	sb.border_color = Color("#6D2A05")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(16)
	sb.corner_detail = 12
	sb.anti_aliasing = true
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 1
	sb.content_margin_bottom = 1
	return sb


func _build_ad_row(button: Button, text_key: String, top_inset: float = 0.0, bottom_inset: float = -5.0) -> Dictionary:
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 8.0
	row.offset_right = -8.0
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
	UIThemeHelper.apply_game_label_style(label, 24, Color.WHITE, Color("#6D3200"), AD_LABEL_OUTLINE, true)
	row.add_child(label)
	return {"row": row, "label": label}


func _fit_ad_label(button: Button, label: Label) -> void:
	if button == null or label == null:
		return
	var btn_w := maxf(button.size.x, custom_minimum_size.x * (button.anchor_right - button.anchor_left))
	var usable_text_w := maxf(44.0, btn_w - 26.0 - AD_ICON_SIZE.x - float(AD_ROW_SEPARATION) - float(AD_LABEL_OUTLINE * 2))
	var base_size := 22 if TranslationServer.get_locale() == "vi" else 24
	var display_text := tr(label.text)
	var text_w := UIThemeHelper.FONT_DISPLAY.get_string_size(display_text, HORIZONTAL_ALIGNMENT_LEFT, -1, base_size).x
	var fitted := base_size
	if text_w > usable_text_w and text_w > 0.0:
		fitted = maxi(15, floori(float(base_size) * usable_text_w / text_w))
	label.add_theme_font_size_override("font_size", fitted)


func _refresh_ad_labels() -> void:
	_fit_ad_label(_fill_btn, _fill_ad_label)
	_fit_ad_label(_unlock_btn, _unlock_ad_label)


func _build_ui() -> void:
	_bin_container = Control.new()
	_bin_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_bin_container)

	_bin_bg = TextureRect.new()
	_bin_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bin_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bin_bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_bin_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bin_bg.stretch_mode = TextureRect.STRETCH_SCALE
	_bin_bg.texture = UIThemeHelper.TEX_BIN_OPEN_ORANGE
	_bin_container.add_child(_bin_bg)

	# Nút Fill giữ style button nổi đặt gọn trên phần tai cam phía trên của bin_open_orange.webp
	_fill_btn = _make_basket_button("Watch a video to fill this basket", 0.015)
	_fill_btn.pressed.connect(func() -> void: fill_pressed.emit(slot_index))

	_fill_price = HBoxContainer.new()
	_fill_price.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fill_price.offset_left = 8.0
	_fill_price.offset_right = -8.0
	_fill_price.offset_top = 0.0
	_fill_price.offset_bottom = -5.0
	_fill_price.alignment = BoxContainer.ALIGNMENT_CENTER
	_fill_price.add_theme_constant_override("separation", 5)
	_fill_price.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	_fill_btn.add_child(_fill_price)

	var coin := TextureRect.new()
	coin.texture = UIThemeHelper.TEX_COIN
	coin.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	coin.custom_minimum_size = Vector2(32, 32)
	coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_fill_price.add_child(coin)

	_fill_label = Label.new()
	_fill_label.text = str(EconomyManager.COST_FILL_BASKET)
	_fill_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fill_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UIThemeHelper.apply_game_label_style(_fill_label, 30, Color.WHITE, Color("#6D3200"), 5, true)
	_fill_price.add_child(_fill_label)

	var fill_ad := _build_ad_row(_fill_btn, "Fill", 0.0, -5.0)
	_fill_ad_row = fill_ad["row"]
	_fill_ad_label = fill_ad["label"]
	refresh_fill_price()

	# Tên danh mục chữ nâu đậm sắc nét căn giữa bảng kem mặt trước giỏ
	_cat_label = Label.new()
	_cat_label.anchor_left = 0.185
	_cat_label.anchor_right = 0.815
	_cat_label.anchor_top = 0.625
	_cat_label.anchor_bottom = 0.835
	_cat_label.text = "Pillow"
	_cat_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cat_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_cat_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_cat_label.add_theme_font_override("font", UIThemeHelper.FONT_DISPLAY)
	_cat_label.add_theme_font_size_override("font_size", 28)
	_cat_label.add_theme_color_override("font_color", Color("#6D2E00"))
	_cat_label.add_theme_color_override("font_shadow_color", Color("#FFF8E0B0"))
	_cat_label.add_theme_constant_override("shadow_offset_x", 0)
	_cat_label.add_theme_constant_override("shadow_offset_y", 2)
	_cat_label.add_theme_constant_override("line_spacing", -2)
	_bin_container.add_child(_cat_label)

	# Bộ đếm "0/5" đặt gọn dạng pill nâu cam ở mép dưới bảng kem mặt trước
	_count_label = Label.new()
	_count_label.anchor_left = 0.29
	_count_label.anchor_right = 0.71
	_count_label.anchor_top = 0.835
	_count_label.anchor_bottom = 0.960
	_count_label.text = "0/5"
	_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_count_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_count_label.add_theme_stylebox_override("normal", _make_counter_pill_style())
	UIThemeHelper.apply_game_label_style(_count_label, 24, Color.WHITE, Color("#5A2200"), 4, false)
	_bin_container.add_child(_count_label)

	# Nút Unlock giữ style button nổi đặt chính giữa bảng kem mặt trước của bin_locked_orange.webp
	_unlock_btn = _make_basket_button("Watch a video to unlock the third basket", 0.638)
	_unlock_btn.visible = false
	_unlock_btn.pressed.connect(func() -> void: unlock_pressed.emit())
	var unlock_ad := _build_ad_row(_unlock_btn, "Unlock", 0.0, -5.0)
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
		_bin_bg.texture = UIThemeHelper.TEX_BIN_LOCKED_ORANGE
		_bin_container.modulate = Color.WHITE if can_unlock_more else Color(0.75, 0.75, 0.80, 0.55)
		return

	_unlock_btn.visible = false
	_cat_label.visible = true
	_count_label.visible = true
	_bin_bg.texture = UIThemeHelper.TEX_BIN_OPEN_ORANGE

	if not has_order:
		_fill_btn.visible = false
		_cat_label.text = "DONE!"
		_count_label.text = ""
		_count_label.visible = false
		_bin_container.modulate = Color(0.95, 0.96, 0.90, 0.72)
		return

	_bin_container.modulate = Color.WHITE
	_fill_btn.visible = true
	refresh_fill_price()
	var title := tr(String(state_dict.get("display_name", "")))
	if title != _cat_label.text:
		_cat_label.text = title
		# Fit category title cleanly within the front cream plaque (<= 2 lines).
		var usable := maxf(custom_minimum_size.x, size.x) * 0.61 - 8.0
		var base_size := 26 if TranslationServer.get_locale() == "vi" else 28
		var text_size := base_size
		var full_w := UIThemeHelper.FONT_DISPLAY.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, base_size).x
		if full_w > usable * 1.85 and full_w > 0.0:
			text_size = mini(text_size, floori(float(base_size) * (usable * 1.85) / full_w))
		for word in title.split(" "):
			var width := UIThemeHelper.FONT_DISPLAY.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, base_size).x
			if width > usable and width > 0.0:
				text_size = mini(text_size, floori(float(base_size) * usable / width))
		_cat_label.add_theme_font_size_override("font_size", maxi(18, text_size))
	_count_label.text = "%d/%d" % [int(state_dict.get("collected", 0)), int(state_dict.get("required", 0))]


func get_drop_target_screen_pos() -> Vector2:
	# Transfers start while the previous basket is scaled down to 5%.
	# Aim at the hollow opening of the replacement in its resting pose.
	return get_global_transform_with_canvas() * (size * Vector2(0.5, 0.36))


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
