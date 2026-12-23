class_name ConfirmDialogUI
extends Control
## Hộp thoại xác nhận dùng chung cho:
## 1. Confirm Lose 1 Life (khi Give Up, Restart hoặc Quit về Home sau khi đã đi nước).
## 2. Out of Lives (khi hết tim: hiển thị đếm ngược hồi tim + mua hồi 5 tim bằng Coins).

const TEX_HEART := preload("res://assets/sprites/ui/icon_heart_red.webp")
const TEX_COIN := preload("res://assets/sprites/ui/icon_coin_gold.webp")
const TEX_BTN_GREEN := preload("res://assets/sprites/ui/btn_green_rect_tidy.webp")
const TEX_BTN_BLUE := preload("res://assets/sprites/ui/btn_blue_rect_tidy.webp")

var _card: PanelContainer
var _heart_badge_label: Label
var _title_label: Label
var _body_label: Label
var _hint_label: Label
var _primary_btn: Button
var _secondary_btn: Button
var _blue_close_btn: Button

var _mode: String = "" # "lose_life" | "out_of_lives"
var _on_confirm: Callable = Callable()
var _on_cancel: Callable = Callable()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	_build_ui()


func _process(_delta: float) -> void:
	if not visible or _mode != "out_of_lives":
		return
	EconomyManager.refresh_life_regeneration()
	if EconomyManager.lives > 0:
		_heart_badge_label.text = "%d/%d" % [EconomyManager.lives, EconomyManager.MAX_LIVES]
		_body_label.text = "A life has regenerated! You're ready to play."
		_primary_btn.text = "Play Now!"
		_hint_label.visible = false
	else:
		var sec := EconomyManager.get_seconds_to_next_life()
		_heart_badge_label.text = "0/%d" % EconomyManager.MAX_LIVES
		_body_label.text = "Next free life in %02d:%02d\nRefill all 5 lives to keep tidying!" % [sec / 60, sec % 60]


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.04, 0.04, 0.09, 0.80)
	add_child(bg)

	_card = PanelContainer.new()
	_card.set_anchors_preset(Control.PRESET_CENTER)
	_card.offset_left = -480.0
	_card.offset_right = 480.0
	_card.offset_top = -460.0
	_card.offset_bottom = 460.0
	_card.add_theme_stylebox_override("panel", UIThemeHelper.make_popup_panel_style(56, 58))
	add_child(_card)

	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 24)
	_card.add_child(v)

	# Khay kem sáng bên trong giúp chữ tối & trái tim tương phản sắc nét trên nền popup vàng cam
	var inner_tray := PanelContainer.new()
	inner_tray.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner_tray.add_theme_stylebox_override("panel", UIThemeHelper.make_orange_inner_tray_style(32, 28, 26))
	v.add_child(inner_tray)

	var iv := VBoxContainer.new()
	iv.alignment = BoxContainer.ALIGNMENT_CENTER
	iv.add_theme_constant_override("separation", 14)
	inner_tray.add_child(iv)

	# Icon trái tim + huy hiệu trạng thái (-1 hoặc 0/5)
	var heart_holder := Control.new()
	heart_holder.custom_minimum_size = Vector2(146.0, 134.0)
	heart_holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	iv.add_child(heart_holder)

	var heart_tex := TextureRect.new()
	heart_tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	heart_tex.texture = TEX_HEART
	heart_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	heart_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	heart_holder.add_child(heart_tex)

	_heart_badge_label = Label.new()
	_heart_badge_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_heart_badge_label.text = "-1"
	_heart_badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_heart_badge_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UIThemeHelper.apply_game_label_style(_heart_badge_label, 44, Color.WHITE, Color("#7F0000"), 10, true)
	heart_holder.add_child(_heart_badge_label)

	_title_label = Label.new()
	_title_label.text = "Lose a Life?"
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UIThemeHelper.apply_game_label_style(_title_label, 54, Color("#FF5252"), Color("#7F0000"), 9, true)
	iv.add_child(_title_label)

	_body_label = Label.new()
	_body_label.text = ""
	_body_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_label.add_theme_font_size_override("font_size", 30)
	_body_label.add_theme_color_override("font_color", Color("#5C2D0C"))
	iv.add_child(_body_label)

	_hint_label = Label.new()
	_hint_label.text = ""
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.add_theme_font_size_override("font_size", 26)
	_hint_label.add_theme_color_override("font_color", Color("#D84315"))
	_hint_label.visible = false
	iv.add_child(_hint_label)

	# 3 nút chuẩn cỡ lớn POPUP_BTN_SIZE (620x138), viền trắng 3-slice sắc nét
	_primary_btn = UIThemeHelper.make_popup_button("Keep Playing", UIThemeHelper.TEX_BTN_GREEN_RECT, Color("#155A20"), 40)
	_primary_btn.pressed.connect(_on_primary_pressed)
	v.add_child(_primary_btn)

	_secondary_btn = UIThemeHelper.make_popup_button("Leave (-1 Life)", UIThemeHelper.TEX_BTN_RED_RECT, Color("#7F1414"), 40)
	_secondary_btn.pressed.connect(_on_secondary_pressed)
	v.add_child(_secondary_btn)

	_blue_close_btn = UIThemeHelper.make_popup_button("Close", UIThemeHelper.TEX_BTN_BLUE_RECT, Color("#0E3C75"), 40)
	_blue_close_btn.pressed.connect(_on_close_pressed)
	v.add_child(_blue_close_btn)


func show_lose_life_confirm(
	title_txt: String,
	body_txt: String,
	confirm_txt: String,
	cancel_txt: String,
	on_confirm: Callable,
	on_cancel: Callable = Callable()
) -> void:
	_mode = "lose_life"
	_on_confirm = on_confirm
	_on_cancel = on_cancel
	_heart_badge_label.text = "-1"
	_title_label.text = title_txt
	_body_label.text = body_txt
	_hint_label.visible = false
	_primary_btn.modulate = Color.WHITE
	_primary_btn.text = cancel_txt
	_secondary_btn.text = confirm_txt
	_secondary_btn.visible = true
	_blue_close_btn.visible = false
	_open_animated()


func show_out_of_lives(on_refilled: Callable = Callable(), on_closed: Callable = Callable()) -> void:
	_mode = "out_of_lives"
	_on_confirm = on_refilled
	_on_cancel = on_closed
	EconomyManager.refresh_life_regeneration()
	var sec := EconomyManager.get_seconds_to_next_life()
	_heart_badge_label.text = "%d/%d" % [EconomyManager.lives, EconomyManager.MAX_LIVES]
	_title_label.text = "Out of Lives!"
	_body_label.text = "Next free life in %02d:%02d\nRefill all 5 lives to keep tidying!" % [sec / 60, sec % 60]
	var can_buy := EconomyManager.can_afford(EconomyManager.COST_REFILL_LIVES)
	_primary_btn.text = "Refill 5 Lives (%d)" % EconomyManager.COST_REFILL_LIVES
	_primary_btn.modulate = Color.WHITE if can_buy else Color(0.72, 0.72, 0.72, 0.90)
	_hint_label.visible = not can_buy
	_hint_label.text = "Not enough Coins (%d / %d)" % [EconomyManager.coins, EconomyManager.COST_REFILL_LIVES]
	_secondary_btn.visible = false
	_blue_close_btn.visible = true
	_blue_close_btn.text = "Close"
	_open_animated()


func hide_dialog() -> void:
	visible = false
	_mode = ""


func _open_animated() -> void:
	visible = true
	_card.pivot_offset = _card.size * 0.5
	_card.scale = Vector2(0.82, 0.82)
	var tw := create_tween()
	tw.tween_property(_card, "scale", Vector2.ONE, 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _on_primary_pressed() -> void:
	AudioManager.play_sfx(&"click")
	if _mode == "lose_life":
		var cb := _on_cancel
		hide_dialog()
		if cb.is_valid():
			cb.call()
	elif _mode == "out_of_lives":
		EconomyManager.refresh_life_regeneration()
		if EconomyManager.lives > 0:
			var cb_ready := _on_confirm
			hide_dialog()
			if cb_ready.is_valid():
				cb_ready.call()
			return
		if EconomyManager.refill_all_lives_with_coins():
			AudioManager.play_sfx(&"basket_done")
			var cb := _on_confirm
			hide_dialog()
			if cb.is_valid():
				cb.call()
		else:
			AudioManager.play_sfx(&"blocked")
			_hint_label.visible = true
			_hint_label.text = "Need %d Coins! (You have %d)" % [EconomyManager.COST_REFILL_LIVES, EconomyManager.coins]
			_hint_label.modulate = Color(1.0, 0.3, 0.2)
			var tw := create_tween()
			tw.tween_property(_hint_label, "modulate", Color.WHITE, 0.25)


func _on_secondary_pressed() -> void:
	AudioManager.play_sfx(&"click")
	var cb := _on_confirm
	hide_dialog()
	if cb.is_valid():
		cb.call()


func _on_close_pressed() -> void:
	AudioManager.play_sfx(&"click")
	var cb := _on_cancel
	hide_dialog()
	if cb.is_valid():
		cb.call()


static func _make_style(fill_col: Color, border_col: Color, bw: int, radius: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill_col
	sb.border_color = border_col
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 28
	sb.content_margin_right = 28
	sb.content_margin_top = 24
	sb.content_margin_bottom = 24
	return sb
