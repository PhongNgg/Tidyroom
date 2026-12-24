class_name BasketSlotUI
extends Control
## Giao diện 1 giỏ chứa chủ đạo màu vàng cam chuẩn ảnh tham chiếu:
## - Nút Fill nhỏ gọn nằm lọt gọn vào tai trên của giỏ mở (dùng lượt Free hoặc Coins, không Ads).
## - Tên danh mục chữ trắng viền nâu đậm nổi bật ở mặt trước + bộ đếm "0/5" ở rãnh dưới.
## - Giỏ khóa thứ 3 hiển thị hộp đóng nắp có ổ khóa + nút Unlock vàng cam viền trắng.

signal fill_pressed(slot_index: int)
signal unlock_pressed()

var slot_index: int = 0

var _bin_container: Control
var _bin_tex_rect: TextureRect
var _fill_btn: Button
var _fill_label: Label
var _cat_label: Label
var _count_label: Label
var _unlock_btn: Button


func _init(idx: int = 0) -> void:
	slot_index = idx


func _ready() -> void:
	custom_minimum_size = Vector2(304.0, 286.0)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_build_ui()


func _build_ui() -> void:
	_bin_container = Control.new()
	_bin_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_bin_container)

	_bin_tex_rect = TextureRect.new()
	_bin_tex_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bin_tex_rect.texture = UIThemeHelper.TEX_BIN_OPEN_ORANGE
	_bin_tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bin_tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_bin_container.add_child(_bin_tex_rect)

	# Nút Fill cỡ lớn dễ chạm ngón tay đặt gọn vào tai trên của giỏ mở
	_fill_btn = UIMotion.TouchButton.new()
	_fill_btn.anchor_left = 0.12
	_fill_btn.anchor_right = 0.88
	_fill_btn.anchor_top = 0.00
	_fill_btn.anchor_bottom = 0.33
	UIThemeHelper.style_rect_button(_fill_btn, UIThemeHelper.TEX_BTN_YELLOW_RECT, 24, Color("#6D3200"), 6, 8, 2, false)
	_fill_btn.pressed.connect(func() -> void: fill_pressed.emit(slot_index))
	_bin_container.add_child(_fill_btn)

	var fill_hb := HBoxContainer.new()
	fill_hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fill_hb.offset_bottom = -6.0
	fill_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	fill_hb.add_theme_constant_override("separation", 6)
	fill_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fill_btn.add_child(fill_hb)

	var fill_ic := TextureRect.new()
	fill_ic.material = UIThemeHelper.icon_filter
	fill_ic.texture = UIThemeHelper.TEX_ICON_FILL
	fill_ic.custom_minimum_size = Vector2(40.0, 40.0)
	fill_ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fill_ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fill_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	fill_ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fill_hb.add_child(fill_ic)

	_fill_label = Label.new()
	_fill_label.text = "Free"
	_fill_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fill_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UIThemeHelper.apply_game_label_style(_fill_label, 34, Color.WHITE, Color("#6D3200"), 6, true)
	_fill_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fill_hb.add_child(_fill_label)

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

	# Nút Unlock cỡ lớn dễ chạm nổi phía dưới ổ khóa khi giỏ bị khóa
	_unlock_btn = UIMotion.TouchButton.new()
	_unlock_btn.text = "Unlock %d" % EconomyManager.COST_UNLOCK_BASKET_3
	_unlock_btn.anchor_left = 0.08
	_unlock_btn.anchor_right = 0.92
	_unlock_btn.anchor_top = 0.51
	_unlock_btn.anchor_bottom = 0.89
	UIThemeHelper.style_rect_button(_unlock_btn, UIThemeHelper.TEX_BTN_YELLOW_RECT, 34, Color("#6D3200"), 6, 8, 2, false)
	_unlock_btn.visible = false
	_unlock_btn.pressed.connect(func() -> void: unlock_pressed.emit())
	_bin_container.add_child(_unlock_btn)


func update_view(state_dict: Dictionary, free_fills_left: int, can_unlock_more: bool = true) -> void:
	var unlocked: bool = bool(state_dict.get("unlocked", false))
	var has_order: bool = bool(state_dict.get("has_order", false))

	_bin_tex_rect.modulate = EconomyManager.get_selected_skin_tint()

	if not unlocked:
		_fill_btn.visible = false
		_cat_label.visible = false
		_count_label.visible = false
		_unlock_btn.visible = can_unlock_more
		_unlock_btn.disabled = not can_unlock_more
		_bin_tex_rect.texture = UIThemeHelper.TEX_BIN_LOCKED_ORANGE
		_bin_container.modulate = Color.WHITE if can_unlock_more else Color(0.75, 0.75, 0.80, 0.55)
		return

	_unlock_btn.visible = false
	_cat_label.visible = true
	_count_label.visible = true
	_bin_tex_rect.texture = UIThemeHelper.TEX_BIN_OPEN_ORANGE

	if not has_order:
		_fill_btn.visible = false
		_cat_label.text = "DONE!"
		_count_label.text = ""
		_bin_container.modulate = Color(0.95, 0.96, 0.90, 0.72)
		return

	_bin_container.modulate = Color.WHITE
	_fill_btn.visible = true
	if free_fills_left > 1:
		_fill_label.text = "Free x%d" % free_fills_left
	elif free_fills_left == 1:
		_fill_label.text = "Free"
	elif EconomyManager.fill_tickets > 0:
		_fill_label.text = "x%d" % EconomyManager.fill_tickets
	else:
		_fill_label.text = "%d" % EconomyManager.COST_FILL_BASKET
	var title := String(state_dict.get("display_name", ""))
	if title != _cat_label.text:
		_cat_label.text = title
		# Fit long single words without splitting them across two lines.
		var usable := maxf(custom_minimum_size.x, size.x) * 0.84 - 12.0
		var text_size := 40
		for word in title.split(" "):
			var width := UIThemeHelper.FONT_DISPLAY.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
			if width > usable:
				text_size = mini(text_size, floori(40.0 * usable / width))
		_cat_label.add_theme_font_size_override("font_size", maxi(30, text_size))
	_count_label.text = "%d/%d" % [int(state_dict.get("collected", 0)), int(state_dict.get("required", 0))]


func get_drop_target_screen_pos() -> Vector2:
	return _bin_container.global_position + Vector2(_bin_container.size.x * 0.5, _bin_container.size.y * 0.30)


func play_collect_bounce() -> void:
	_bin_container.pivot_offset = _bin_container.size * 0.5
	var tw := create_tween()
	tw.tween_property(_bin_container, "scale", Vector2(1.09, 0.92), 0.07).set_trans(Tween.TRANS_BACK)
	tw.tween_property(_bin_container, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func play_complete_swap_anim(on_mid_swap: Callable) -> void:
	_bin_container.pivot_offset = _bin_container.size * 0.5
	_spawn_complete_sparkles()
	var tw := create_tween()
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
