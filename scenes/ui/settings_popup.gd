class_name SettingsPopupUI
extends Control
## Popup Cài đặt / Tạm dừng chuẩn ảnh mẫu (chủ đạo vàng cam):
## - Khung vàng cam viền trắng + thanh tiêu đề bo tròn nổi đỉnh + nút X đỏ góc trên phải.
## - 1 hàng 4 nút vuông viền trắng bật/tắt (Nhạc nền · Âm thanh · Rung · Tự động gợi ý).
## - Chọn ngôn ngữ ngay trong màn chơi.
## - 1 hàng 2 nút hành động ĐỒNG KÍCH THƯỚC: Resume (xanh lá) & Restart (đỏ).

signal resume_pressed()
signal restart_pressed()

var _card_root: Control
var _bgm_toggle: Button
var _sfx_toggle: Button
var _haptic_toggle: Button
var _hints_toggle: Button
var _restart_btn: Button
var _language_buttons: Dictionary[String, Button] = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	_build_ui()


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = UIThemeHelper.DIM
	add_child(bg)

	# Khung tổng cỡ lớn tối ưu chạm ngón tay Mobile (960x940)
	_card_root = Control.new()
	_card_root.set_anchors_preset(Control.PRESET_CENTER)
	_card_root.offset_left = -480.0
	_card_root.offset_right = 480.0
	_card_root.offset_top = -470.0
	_card_root.offset_bottom = 470.0
	add_child(_card_root)

	# Thân popup vàng cam viền nổi
	var card := PanelContainer.new()
	card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card.offset_top = 56.0
	card.add_theme_stylebox_override("panel", UIThemeHelper.make_popup_panel_style(54, 54))
	_card_root.add_child(card)

	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 34)
	card.add_child(v)

	# Khoảng đệm cho thanh tiêu đề nổi đỉnh
	var top_pad := Control.new()
	top_pad.custom_minimum_size = Vector2(0.0, 44.0)
	v.add_child(top_pad)

	# Khay kem sáng bo tròn chứa 4 nút icon vuông cỡ lớn (180x180) dễ bấm trên Mobile
	var tray := PanelContainer.new()
	tray.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tray.add_theme_stylebox_override("panel", UIThemeHelper.make_orange_inner_tray_style(46, 28, 28))
	v.add_child(tray)

	var icon_row := HBoxContainer.new()
	icon_row.alignment = BoxContainer.ALIGNMENT_CENTER
	icon_row.add_theme_constant_override("separation", 16)
	tray.add_child(icon_row)

	_bgm_toggle = _make_icon_toggle(UIThemeHelper.TEX_ICON_PAUSE_MUSIC, "bgm_enabled")
	_add_setting(icon_row, _bgm_toggle, "Music")

	_sfx_toggle = _make_icon_toggle(UIThemeHelper.TEX_ICON_PAUSE_SOUND, "sfx_enabled")
	_add_setting(icon_row, _sfx_toggle, "Sound")

	_haptic_toggle = _make_icon_toggle(UIThemeHelper.TEX_ICON_PAUSE_VIBRATE, "haptics_enabled")
	_add_setting(icon_row, _haptic_toggle, "Vibrate")

	_hints_toggle = _make_icon_toggle(UIThemeHelper.TEX_ICON_PAUSE_HINT, "hints_enabled")
	_add_setting(icon_row, _hints_toggle, "Hints")

	var languages := HBoxContainer.new()
	languages.add_theme_constant_override("separation", 24)
	v.add_child(languages)
	var label := Label.new()
	label.text = "Language"
	label.custom_minimum_size.x = 200.0
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", UIThemeHelper.FONT_DISPLAY)
	label.add_theme_font_size_override("font_size", 38)
	label.add_theme_color_override("font_color", UIThemeHelper.INK)
	languages.add_child(label)
	var group := ButtonGroup.new()
	for code in ["en", "vi"]:
		var button := UIMotion.TouchButton.new()
		button.text = "English" if code == "en" else "Tiếng Việt"
		button.custom_minimum_size.y = UIMotion.MIN_TOUCH
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.toggle_mode = true
		button.button_group = group
		button.pressed.connect(_choose_language.bind(code))
		_language_buttons[code] = button
		languages.add_child(button)

	# Hai nút hành động có cùng kích thước và độ nổi.
	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 26)
	v.add_child(btn_row)

	var resume_btn := UIMotion.TouchButton.new()
	resume_btn.text = "Resume"
	resume_btn.custom_minimum_size = Vector2(390.0, 140.0)
	resume_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIThemeHelper.style_rect_button(resume_btn, UIThemeHelper.ACTION, 48, 18)
	resume_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx(&"click")
		UIMotion.dismiss(self, _card_root, resume_pressed.emit)
	)
	btn_row.add_child(resume_btn)

	_restart_btn = UIMotion.TouchButton.new()
	_restart_btn.text = "Restart"
	_restart_btn.custom_minimum_size = Vector2(390.0, 140.0)
	_restart_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIThemeHelper.style_rect_button(_restart_btn, UIThemeHelper.DANGER, 48, 18)
	_restart_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx(&"click")
		UIMotion.dismiss(self, _card_root, restart_pressed.emit)
	)
	btn_row.add_child(_restart_btn)

	UIThemeHelper.add_popup_header(_card_root, "Paused", func() -> void:
		AudioManager.play_sfx(&"click")
		UIMotion.dismiss(self, _card_root, resume_pressed.emit)
	)


func _add_setting(row: HBoxContainer, toggle: Button, caption: String) -> void:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 10)
	row.add_child(column)
	toggle.accessibility_name = caption
	column.add_child(toggle)
	var label := Label.new()
	label.text = caption
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", UIThemeHelper.FONT_DISPLAY)
	label.add_theme_font_size_override("font_size", 34)
	label.add_theme_color_override("font_color", UIThemeHelper.INK)
	column.add_child(label)


func _choose_language(code: String) -> void:
	AudioManager.play_sfx(&"click")
	GameState.set_language(code)
	_refresh_languages()


func _refresh_languages() -> void:
	for code in _language_buttons:
		var button := _language_buttons[code]
		var selected := code == TranslationServer.get_locale()
		button.button_pressed = selected
		UIThemeHelper.style_rect_button(button, UIThemeHelper.ACTION if selected else UIThemeHelper.AMBER, 38, 12)
		if code == "vi":
			button.add_theme_font_override("font", UIThemeHelper.FONT_VI)


func open_popup(_in_gameplay: bool = true, _has_made_move: bool = false) -> void:
	_refresh_languages()
	_set_toggle_state(_bgm_toggle, bool(GameState.get_setting("bgm_enabled", true)))
	_set_toggle_state(_sfx_toggle, bool(GameState.get_setting("sfx_enabled", true)))
	_set_toggle_state(_haptic_toggle, bool(GameState.get_setting("haptics_enabled", true)))
	_set_toggle_state(_hints_toggle, bool(GameState.get_setting("hints_enabled", true)))
	visible = true
	UIMotion.enter(_card_root)


func _make_icon_toggle(icon_tex: Texture2D, setting_key: String) -> Button:
	var b := UIMotion.TouchButton.new()
	b.toggle_mode = true
	b.custom_minimum_size = Vector2(180.0, 180.0)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

	var ic := TextureRect.new()
	ic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ic.offset_left = 34.0
	ic.offset_right = -34.0
	ic.offset_top = 24.0
	ic.offset_bottom = -42.0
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
	var palette := UIThemeHelper.AMBER if is_on else UIThemeHelper.OFF
	UIThemeHelper.style_rect_button(b, palette, 20, 4, false, 48)
	if b.get_child_count() > 0:
		var ic := b.get_child(0) as Control
		if ic != null:
			ic.modulate = Color.WHITE if is_on else Color(0.92, 0.94, 0.96, 0.65)
