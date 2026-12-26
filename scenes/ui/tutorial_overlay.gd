class_name TutorialOverlayUI
extends Control
## Lớp phủ hướng dẫn trực quan không chặn thao tác (Invisible FTUE Onboarding cho Lv 1 - Lv 5).
## Dùng banner gọn + bàn tay chỉ dẫn nhún nhẹ mà vẫn cho người chơi chạm trực tiếp vào vật phẩm.

const BANNER_INSET := 280.0
const TEX_LOGO := preload("res://assets/icons/android/ic_launcher_192.png")

var _banner_panel: PanelContainer
var _banner_label: Label
var _hand_icon: TextureRect
var _hand_base_pos: Vector2 = Vector2.ZERO
var _hand_anim_t: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_ui()


func _build_ui() -> void:
	_banner_panel = PanelContainer.new()
	_banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_banner_panel.offset_left = -465.0
	_banner_panel.offset_right = 465.0
	_banner_panel.offset_top = -BANNER_INSET
	_banner_panel.offset_bottom = -128.0
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#572509F0")
	sb.border_color = UIThemeHelper.PANEL[2]
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(22)
	sb.corner_detail = 16
	sb.anti_aliasing = true
	sb.anti_aliasing_size = 1.5
	sb.content_margin_left = 18
	sb.content_margin_right = 20
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	_banner_panel.add_theme_stylebox_override("panel", sb)
	_banner_panel.visible = false
	add_child(_banner_panel)

	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 14)
	_banner_panel.add_child(h)

	var logo := UIThemeHelper.make_framed_mascot(TEX_LOGO, 116.0, false)
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(logo)

	_banner_label = Label.new()
	_banner_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_banner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UIThemeHelper.apply_game_label_style(_banner_label, 34, Color.WHITE, UIThemeHelper.INK, 6, false)
	h.add_child(_banner_label)

	_hand_icon = TextureRect.new()
	_hand_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hand_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_hand_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_hand_icon.texture = UIThemeHelper.TEX_ICON_HAND
	_hand_icon.custom_minimum_size = Vector2(136.0, 136.0)
	_hand_icon.size = Vector2(136.0, 136.0)
	_hand_icon.pivot_offset = Vector2(20.0, 14.0)
	_hand_icon.visible = false
	add_child(_hand_icon)


func _process(delta: float) -> void:
	if _hand_icon.visible:
		_hand_anim_t += delta
		var wave := sin(_hand_anim_t * 6.0)
		_hand_icon.position = _hand_base_pos + Vector2(wave * 5.0, wave * 10.0)
		var sc := 1.0 - maxf(0.0, -wave) * 0.10
		_hand_icon.scale = Vector2(sc, sc)


func show_tip(message: String, duration_sec: float = 0.0) -> void:
	_banner_label.text = message
	UIMotion.toast(_banner_panel, duration_sec)


func point_hand_at(screen_pos: Vector2) -> void:
	_hand_base_pos = screen_pos + Vector2(-14.0, -6.0)
	_hand_icon.size = Vector2(136.0, 136.0)
	_hand_icon.position = _hand_base_pos
	_hand_icon.visible = true
	_hand_anim_t = 0.0


func update_hand_target(screen_pos: Vector2) -> void:
	if _hand_icon.visible:
		_hand_base_pos = screen_pos + Vector2(-14.0, -6.0)


func hide_hand() -> void:
	_hand_icon.visible = false


func hide_all() -> void:
	_banner_panel.visible = false
	_hand_icon.visible = false
	UIMotion.stop(_banner_panel)
