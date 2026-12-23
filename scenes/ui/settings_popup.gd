class_name SettingsPopupUI
extends Control
## Popup Cài đặt / Tạm dừng chuẩn ảnh mẫu (chủ đạo vàng cam):
## - Khung vàng cam viền trắng + thanh tiêu đề bo tròn nổi đỉnh + nút X đỏ góc trên phải.
## - 1 hàng 4 nút vuông viền trắng bật/tắt (Nhạc nền · Âm thanh · Rung · Tự động gợi ý).
## - 1 hàng 2 nút hành động ĐỒNG KÍCH THƯỚC: Resume (xanh lá) & Restart (đỏ).

signal resume_pressed()
signal restart_pressed()
signal home_pressed()

var _card_root: Control
var _bgm_toggle: Button
var _sfx_toggle: Button
var _haptic_toggle: Button
var _hints_toggle: Button
var _restart_btn: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	_build_ui()


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.06, 0.04, 0.02, 0.74)
	add_child(bg)

	# Khung tổng cỡ lớn tối ưu chạm ngón tay Mobile (960x740)
	_card_root = Control.new()
	_card_root.set_anchors_preset(Control.PRESET_CENTER)
	_card_root.offset_left = -480.0
	_card_root.offset_right = 480.0
	_card_root.offset_top = -370.0
	_card_root.offset_bottom = 370.0
	add_child(_card_root)

	# Thân popup vàng cam viền trắng 9-slice
	var card := PanelContainer.new()
	card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card.offset_top = 56.0
	card.add_theme_stylebox_override("panel", UIThemeHelper.make_popup_panel_style(52, 58))
	_card_root.add_child(card)

	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 38)
	card.add_child(v)

	# Khoảng đệm cho thanh tiêu đề nổi đỉnh
	var top_pad := Control.new()
	top_pad.custom_minimum_size = Vector2(0.0, 32.0)
	v.add_child(top_pad)

	# Khay kem sáng bo tròn chứa 4 nút icon vuông cỡ lớn (180x180) dễ bấm trên Mobile
	var tray := PanelContainer.new()
	tray.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tray.add_theme_stylebox_override("panel", UIThemeHelper.make_orange_inner_tray_style(36, 20, 24))
	v.add_child(tray)

	var icon_row := HBoxContainer.new()
	icon_row.alignment = BoxContainer.ALIGNMENT_CENTER
	icon_row.add_theme_constant_override("separation", 16)
	tray.add_child(icon_row)

	_bgm_toggle = _make_icon_toggle(UIThemeHelper.TEX_ICON_PAUSE_MUSIC, "bgm_enabled")
	icon_row.add_child(_bgm_toggle)

	_sfx_toggle = _make_icon_toggle(UIThemeHelper.TEX_ICON_PAUSE_SOUND, "sfx_enabled")
	icon_row.add_child(_sfx_toggle)

	_haptic_toggle = _make_icon_toggle(UIThemeHelper.TEX_ICON_PAUSE_VIBRATE, "haptics_enabled")
	icon_row.add_child(_haptic_toggle)

	_hints_toggle = _make_icon_toggle(UIThemeHelper.TEX_ICON_PAUSE_HINT, "hints_enabled")
	icon_row.add_child(_hints_toggle)

	# Hàng 2 nút hành động cỡ lớn ĐỒNG KÍCH THƯỚC (390x140), chỉ dùng viền trắng
	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 26)
	v.add_child(btn_row)

	var resume_btn := Button.new()
	resume_btn.text = "Resume"
	resume_btn.custom_minimum_size = Vector2(390.0, 140.0)
	resume_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIThemeHelper.style_rect_button(resume_btn, UIThemeHelper.TEX_BTN_GREEN_RECT, 42, Color("#155A20"), 8, 18, 4, true)
	resume_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx(&"click")
		visible = false
		resume_pressed.emit()
	)
	btn_row.add_child(resume_btn)

	_restart_btn = Button.new()
	_restart_btn.text = "Restart"
	_restart_btn.custom_minimum_size = Vector2(390.0, 140.0)
	_restart_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIThemeHelper.style_rect_button(_restart_btn, UIThemeHelper.TEX_BTN_RED_RECT, 42, Color("#7F1414"), 8, 18, 4, true)
	_restart_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx(&"click")
		visible = false
		restart_pressed.emit()
	)
	btn_row.add_child(_restart_btn)

	# Thanh tiêu đề "Paused" bo tròn viền trắng nổi trên đỉnh popup
	var header_pill := PanelContainer.new()
	header_pill.set_anchors_preset(Control.PRESET_CENTER_TOP)
	header_pill.offset_left = -290.0
	header_pill.offset_right = 290.0
	header_pill.offset_top = 0.0
	header_pill.offset_bottom = 132.0
	header_pill.add_theme_stylebox_override("panel", UIThemeHelper.make_orange_header_pill_style())
	_card_root.add_child(header_pill)

	var title := Label.new()
	title.text = "Paused"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UIThemeHelper.apply_game_label_style(title, 62, Color.WHITE, Color("#6D2E00"), 11, true)
	header_pill.add_child(title)

	# Nút X đỏ tròn cỡ lớn (114x114) chồng lên góc trên phải popup
	var close_x := UIThemeHelper.make_close_button(114.0)
	close_x.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	close_x.offset_left = -104.0
	close_x.offset_right = 10.0
	close_x.offset_top = -14.0
	close_x.offset_bottom = 100.0
	close_x.pressed.connect(func() -> void:
		AudioManager.play_sfx(&"click")
		visible = false
		resume_pressed.emit()
	)
	_card_root.add_child(close_x)


func open_popup(_in_gameplay: bool = true, _has_made_move: bool = false) -> void:
	_set_toggle_state(_bgm_toggle, bool(GameState.get_setting("bgm_enabled", true)))
	_set_toggle_state(_sfx_toggle, bool(GameState.get_setting("sfx_enabled", true)))
	_set_toggle_state(_haptic_toggle, bool(GameState.get_setting("haptics_enabled", true)))
	_set_toggle_state(_hints_toggle, bool(GameState.get_setting("hints_enabled", true)))
	visible = true
	_card_root.pivot_offset = _card_root.size * 0.5
	_card_root.scale = Vector2(0.84, 0.84)
	var tw := create_tween()
	tw.tween_property(_card_root, "scale", Vector2.ONE, 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _make_icon_toggle(icon_tex: Texture2D, setting_key: String) -> Button:
	var b := Button.new()
	b.toggle_mode = true
	b.custom_minimum_size = Vector2(180.0, 180.0)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

	var ic := TextureRect.new()
	ic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ic.offset_left = 30.0
	ic.offset_right = -30.0
	ic.offset_top = 24.0
	ic.offset_bottom = -36.0
	ic.texture = icon_tex
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(ic)

	b.toggled.connect(func(is_on: bool) -> void:
		_apply_toggle_visual(b, is_on)
		GameState.set_setting(setting_key, is_on)
		AudioManager.play_sfx(&"click")
	)
	_apply_toggle_visual(b, true)
	return b


func _set_toggle_state(b: Button, is_on: bool) -> void:
	b.set_pressed_no_signal(is_on)
	_apply_toggle_visual(b, is_on)


func _apply_toggle_visual(b: Button, is_on: bool) -> void:
	var tex := UIThemeHelper.TEX_BTN_SQ_GREEN_TIDY if is_on else UIThemeHelper.TEX_BTN_SQ_GRAY_TIDY
	UIThemeHelper.style_rect_button(b, tex, 20, Color("#145A1F"), 4, 4, 4, false)
	if b.get_child_count() > 0:
		var ic := b.get_child(0) as Control
		if ic != null:
			ic.modulate = Color.WHITE if is_on else Color(0.92, 0.94, 0.96, 0.65)
