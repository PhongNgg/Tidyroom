class_name ConfirmDialogUI
extends Control
## Hộp thoại xác nhận dùng chung cho:
## 1. Confirm Lose 1 Life (khi Give Up, Restart hoặc Quit về Home sau khi đã đi nước).
## 2. Out of Lives / Lives Info (hiển thị đếm ngược hồi tim 30 phút/tim + mua hồi đầy 5 tim bằng Coins).

signal shop_requested()

const TEX_HEART := preload("res://assets/sprites/ui/icon_heart_red.webp")

var _card: PanelContainer
var _heart_badge_label: Label
var _title_label: Label
var _body_label: Label
var _hint_label: Label
var _primary_btn: Button
var _secondary_btn: Button
var _close_btn: Button

var _mode: String = "" # "lose_life" | "out_of_lives" | "lives_info"
var _on_confirm: Callable = Callable()
var _on_cancel: Callable = Callable()
var _last_rendered_sec: int = -1
var _last_rendered_lives: int = -1


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	_build_ui()


func _process(_delta: float) -> void:
	if not visible or (_mode != "out_of_lives" and _mode != "lives_info"):
		return
	EconomyManager.refresh_life_regeneration()
	var sec := EconomyManager.get_seconds_to_next_life()
	if sec != _last_rendered_sec or EconomyManager.lives != _last_rendered_lives:
		refresh_lives_view()


static func _format_duration(total_sec: int) -> String:
	var s := maxi(0, total_sec)
	var h := s / 3600
	var m := (s % 3600) / 60
	var rem := s % 60
	if h > 0:
		return "%dh %02dm" % [h, m]
	return "%02d:%02d" % [m, rem]


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = UIThemeHelper.DIM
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
	heart_tex.material = UIThemeHelper.icon_filter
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
	_body_label.add_theme_font_size_override("font_size", 38)
	_body_label.add_theme_color_override("font_color", Color("#5C2D0C"))
	iv.add_child(_body_label)

	_hint_label = Label.new()
	_hint_label.text = ""
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.add_theme_font_size_override("font_size", 32)
	_hint_label.add_theme_color_override("font_color", Color("#D84315"))
	_hint_label.visible = false
	iv.add_child(_hint_label)

	# 3 nút chuẩn cỡ lớn POPUP_BTN_SIZE (620x138), viền trắng nổi
	_primary_btn = UIThemeHelper.make_popup_button("Keep Playing", UIThemeHelper.ACTION, 40)
	_primary_btn.add_theme_constant_override("icon_max_width", 46)
	_primary_btn.pressed.connect(_on_primary_pressed)
	v.add_child(_primary_btn)

	_secondary_btn = UIThemeHelper.make_popup_button("Leave (-1 Life)", UIThemeHelper.DANGER, 40)
	_secondary_btn.pressed.connect(_on_secondary_pressed)
	v.add_child(_secondary_btn)

	_close_btn = UIThemeHelper.make_popup_button("Close", UIThemeHelper.AMBER, 40)
	_close_btn.pressed.connect(_on_close_pressed)
	v.add_child(_close_btn)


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
	UIThemeHelper.apply_game_label_style(_title_label, 54, Color("#FF5252"), Color("#7F0000"), 9, true)
	_body_label.text = body_txt
	_hint_label.visible = false
	_primary_btn.visible = true
	_primary_btn.icon = null
	_primary_btn.modulate = Color.WHITE
	_primary_btn.text = cancel_txt
	_secondary_btn.text = confirm_txt
	_secondary_btn.visible = true
	_close_btn.visible = false
	_open_animated()


func show_out_of_lives(on_refilled: Callable = Callable(), on_closed: Callable = Callable()) -> void:
	_mode = "out_of_lives"
	_on_confirm = on_refilled
	_on_cancel = on_closed
	refresh_lives_view()
	_open_animated()


func show_lives_info(on_closed: Callable = Callable()) -> void:
	_mode = "lives_info"
	_on_confirm = on_closed
	_on_cancel = on_closed
	refresh_lives_view()
	_open_animated()


func refresh_lives_view() -> void:
	if _mode != "out_of_lives" and _mode != "lives_info":
		return
	EconomyManager.refresh_life_regeneration()
	var lives := EconomyManager.lives
	var max_lives := EconomyManager.MAX_LIVES
	var sec := EconomyManager.get_seconds_to_next_life()
	_last_rendered_sec = sec
	_last_rendered_lives = lives
	_heart_badge_label.text = "%d/%d" % [lives, max_lives]
	_secondary_btn.visible = false
	_close_btn.visible = true

	if _mode == "out_of_lives" and lives > 0:
		_title_label.text = "Life Ready!"
		UIThemeHelper.apply_game_label_style(_title_label, 54, Color("#66E85A"), Color("#14521D"), 9, true)
		_body_label.text = "A life has regenerated! You're ready to play."
		_primary_btn.visible = true
		_primary_btn.icon = null
		_primary_btn.text = "Play Now!"
		_primary_btn.modulate = Color.WHITE
		_hint_label.visible = false
		_close_btn.text = "Close"
		return

	if lives >= max_lives:
		_title_label.text = "Lives Full!"
		UIThemeHelper.apply_game_label_style(_title_label, 54, Color("#66E85A"), Color("#14521D"), 9, true)
		_body_label.text = "You have all %d/%d lives ready.\n1 free life regenerates every 30 min." % [lives, max_lives]
		_primary_btn.visible = false
		_hint_label.visible = false
		_close_btn.text = "Awesome!"
		return

	var missing := max_lives - lives
	var total_sec := sec + (missing - 1) * EconomyManager.LIFE_REGEN_SECONDS
	if _mode == "out_of_lives":
		_title_label.text = "Out of Lives!"
		UIThemeHelper.apply_game_label_style(_title_label, 54, Color("#FF5252"), Color("#7F0000"), 9, true)
	else:
		_title_label.text = "Lives"
		UIThemeHelper.apply_game_label_style(_title_label, 54, Color("#FF7043"), Color("#7F1D00"), 9, true)

	if missing > 1:
		_body_label.text = "Next free life in %02d:%02d\nFull %d/%d in %s (1 life / 30 min)" % [
			sec / 60, sec % 60, max_lives, max_lives, _format_duration(total_sec)
		]
	else:
		_body_label.text = "Next free life in %02d:%02d\n(1 free life every 30 min)" % [sec / 60, sec % 60]

	var cost := EconomyManager.get_refill_lives_cost()
	var can_buy := EconomyManager.can_afford(cost)
	_primary_btn.visible = true
	_primary_btn.icon = UIThemeHelper.TEX_COIN
	if missing >= max_lives:
		_primary_btn.text = "Refill %d Lives  %d" % [max_lives, cost]
	elif missing == 1:
		_primary_btn.text = "Refill +1 Life  %d" % cost
	else:
		_primary_btn.text = "Refill +%d Lives  %d" % [missing, cost]
	_primary_btn.modulate = Color.WHITE if can_buy else Color(0.95, 0.88, 0.78, 0.95)
	_hint_label.visible = true
	if can_buy:
		_hint_label.text = "Your Coins: %d" % EconomyManager.coins
		_hint_label.add_theme_color_override("font_color", Color("#2E7D32"))
	else:
		_hint_label.text = "Not enough Coins (%d / %d) — Tap to visit Shop" % [EconomyManager.coins, cost]
		_hint_label.add_theme_color_override("font_color", Color("#D84315"))
	_close_btn.text = "Close"


func hide_dialog() -> void:
	UIMotion.stop(_card)
	visible = false
	_mode = ""


func _open_animated() -> void:
	visible = true
	UIMotion.enter(_card)


func _on_primary_pressed() -> void:
	AudioManager.play_sfx(&"click")
	if _mode == "lose_life":
		var cb := _on_cancel
		UIMotion.dismiss(self, _card, cb)
	elif _mode == "out_of_lives" or _mode == "lives_info":
		EconomyManager.refresh_life_regeneration()
		if _mode == "out_of_lives" and EconomyManager.lives > 0:
			var cb_ready := _on_confirm
			UIMotion.dismiss(self, _card, cb_ready)
			return
		if EconomyManager.refill_all_lives_with_coins():
			AudioManager.play_sfx(&"basket_done")
			var cb := _on_confirm
			UIMotion.dismiss(self, _card, cb)
		else:
			AudioManager.play_sfx(&"click")
			UIMotion.dismiss(self, _card, func() -> void:
				_mode = ""
				shop_requested.emit()
			)


func _on_secondary_pressed() -> void:
	AudioManager.play_sfx(&"click")
	var cb := _on_confirm
	UIMotion.dismiss(self, _card, cb)


func _on_close_pressed() -> void:
	AudioManager.play_sfx(&"click")
	var cb := _on_cancel
	UIMotion.dismiss(self, _card, cb)
