class_name WinPopupUI
extends Control
## Màn hình chiến thắng chủ đạo vàng cam tối giản (luồng Gameplay + Cài đặt):
## - Khung vàng cam viền trắng + thanh tiêu đề "ALL CLEAR!" + Mascot Gấu Hồng + "PERFECT!" + xu thưởng.
## - Nút chính duy nhất "Next Level" viền trắng sắc nét.

signal next_level_pressed()
signal home_pressed()

const TEX_COIN := preload("res://assets/sprites/ui/icon_coin_gold.webp")
const TEX_MASCOT := preload("res://assets/icons/android/ic_launcher_192.png")

var _card_root: Control
var _title_label: Label
var _reward_label: Label
var _stats_label: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	_build_ui()


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.06, 0.04, 0.02, 0.74)
	add_child(bg)

	_card_root = Control.new()
	_card_root.set_anchors_preset(Control.PRESET_CENTER)
	_card_root.offset_left = -480.0
	_card_root.offset_right = 480.0
	_card_root.offset_top = -440.0
	_card_root.offset_bottom = 440.0
	add_child(_card_root)

	var card := PanelContainer.new()
	card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card.offset_top = 56.0
	card.add_theme_stylebox_override("panel", UIThemeHelper.make_popup_panel_style(52, 58))
	_card_root.add_child(card)

	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 26)
	card.add_child(v)

	var top_pad := Control.new()
	top_pad.custom_minimum_size = Vector2(0.0, 32.0)
	v.add_child(top_pad)

	var inner := PanelContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_theme_stylebox_override("panel", UIThemeHelper.make_orange_inner_tray_style(36, 28, 28))
	v.add_child(inner)

	var iv := VBoxContainer.new()
	iv.alignment = BoxContainer.ALIGNMENT_CENTER
	iv.add_theme_constant_override("separation", 16)
	inner.add_child(iv)

	var mascot_frame := UIThemeHelper.make_framed_mascot(TEX_MASCOT, 176.0, false)
	iv.add_child(mascot_frame)

	_title_label = Label.new()
	_title_label.text = "PERFECT!"
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UIThemeHelper.apply_game_label_style(_title_label, 66, Color("#49D453"), Color("#145A1F"), 11, true)
	iv.add_child(_title_label)

	var reward_row := HBoxContainer.new()
	reward_row.alignment = BoxContainer.ALIGNMENT_CENTER
	reward_row.add_theme_constant_override("separation", 14)
	iv.add_child(reward_row)

	var coin_ic := TextureRect.new()
	coin_ic.texture = TEX_COIN
	coin_ic.custom_minimum_size = Vector2(64.0, 64.0)
	coin_ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	coin_ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	reward_row.add_child(coin_ic)

	_reward_label = Label.new()
	_reward_label.text = "+25"
	_reward_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UIThemeHelper.apply_game_label_style(_reward_label, 58, Color("#FFD54F"), Color("#8D4400"), 10, true)
	reward_row.add_child(_reward_label)

	_stats_label = Label.new()
	_stats_label.text = ""
	_stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stats_label.add_theme_font_size_override("font_size", 28)
	_stats_label.add_theme_color_override("font_color", Color("#7A4A18"))
	iv.add_child(_stats_label)

	var next_btn := UIThemeHelper.make_popup_button("Next Level", UIThemeHelper.TEX_BTN_GREEN_RECT, Color("#155A20"), 42)
	next_btn.pressed.connect(func() -> void: next_level_pressed.emit())
	v.add_child(next_btn)

	# Thanh tiêu đề vàng cam nổi trên đỉnh popup
	var header_pill := PanelContainer.new()
	header_pill.set_anchors_preset(Control.PRESET_CENTER_TOP)
	header_pill.offset_left = -300.0
	header_pill.offset_right = 300.0
	header_pill.offset_top = 0.0
	header_pill.offset_bottom = 132.0
	header_pill.add_theme_stylebox_override("panel", UIThemeHelper.make_orange_header_pill_style())
	_card_root.add_child(header_pill)

	var hdr_lbl := Label.new()
	hdr_lbl.text = "ALL CLEAR!"
	hdr_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UIThemeHelper.apply_game_label_style(hdr_lbl, 56, Color.WHITE, Color("#6D2E00"), 10, true)
	header_pill.add_child(hdr_lbl)


func show_win(level_data: LevelData, reward_coins: int, elapsed_sec: float, _victory_meta: Dictionary = {}) -> void:
	visible = true
	_reward_label.text = "+%d" % reward_coins
	var mins := int(elapsed_sec) / 60
	var secs := int(elapsed_sec) % 60
	_stats_label.text = "Level %d  •  %02d:%02d  •  %d items" % [
		level_data.level_number,
		mins,
		secs,
		level_data.get_total_item_count(),
	]
	_card_root.pivot_offset = _card_root.size * 0.5
	_card_root.scale = Vector2(0.74, 0.74)
	var tw := create_tween()
	tw.tween_property(_card_root, "scale", Vector2.ONE, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func hide_popup() -> void:
	visible = false
