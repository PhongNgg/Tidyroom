class_name UIThemeHelper
extends RefCounted
## Shared palette: outline, lower edge, top and bottom of each raised face.
const RaisedStyle := preload("res://scenes/ui/raised_style.gd")
const DIM := Color("#24100BD1")
const INK := Color("#6A2C10")
const PANEL := [INK, Color("#BC4B0C"), Color("#FFCD51"), Color("#FF9119")]
const AMBER := [Color("#733008"), Color("#C04A05"), Color("#FFBC26"), Color("#FF7807")]
const ACTION := [Color("#14521D"), Color("#13712A"), Color("#89E443"), Color("#36B427")]
const DANGER := [Color("#841D21"), Color("#BB1B24"), Color("#FF7660"), Color("#F32F39")]
const OFF := [Color("#564640"), Color("#796B66"), Color("#CFC4B6"), Color("#968B80")]
const CREAM := [Color("#AC570E"), Color("#E9A64C"), Color("#FFFEF4"), Color("#FFEABB")]
const HONEY := [Color("#B8400C"), Color("#F68218"), Color("#FFF8DC"), Color("#FFD46C")]

const FONT_DISPLAY := preload("res://assets/fonts/LilitaOne-Regular.ttf")
const FONT_BODY := preload("res://assets/fonts/Fredoka.ttf")

const TEX_PANEL_CREAM := preload("res://assets/sprites/ui/panel_popup_cream.webp")
const TEX_PANEL_HUD := preload("res://assets/sprites/ui/panel_hud_header.webp")
const TEX_FRAME_AVATAR_GOLD := preload("res://assets/sprites/ui/frame_avatar_gold.webp")
const TEX_FRAME_AVATAR_BLUE := preload("res://assets/sprites/ui/frame_avatar_blue.webp")
const TEX_LOGO := preload("res://assets/sprites/ui/logo_tidy_room_badge.webp")

# Bộ giỏ & khay chủ đạo màu vàng cam
const TEX_BIN_OPEN_ORANGE := preload("res://assets/sprites/ui/bin_open_orange.webp")
const TEX_BIN_LOCKED_ORANGE := preload("res://assets/sprites/ui/bin_locked_orange.webp")
const TEX_TRAY_ORANGE := preload("res://assets/sprites/ui/holding_tray_7slot_orange.webp")

const TEX_BTN_SETTINGS_CIRCLE := preload("res://assets/sprites/ui/btn_settings_circle_orange.webp")
const TEX_BTN_SHOP_CIRCLE := preload("res://assets/sprites/ui/btn_shop_circle_orange.webp")

# 4 icon trắng sắc nét cho hàng công tắc Settings / Pause
const TEX_ICON_PAUSE_MUSIC := preload("res://assets/sprites/ui/icon_pause_music_white.webp")
const TEX_ICON_PAUSE_SOUND := preload("res://assets/sprites/ui/icon_pause_sound_white.webp")
const TEX_ICON_PAUSE_VIBRATE := preload("res://assets/sprites/ui/icon_pause_vibrate_white.webp")
const TEX_ICON_PAUSE_HINT := preload("res://assets/sprites/ui/icon_pause_hint_white.webp")

# Kích thước chuẩn đồng nhất cỡ lớn tối ưu cho chạm cảm ứng Mobile trong toàn bộ Popup
const POPUP_BTN_SIZE := Vector2(620.0, 138.0)
const POPUP_BTN_FONT_SIZE := 46

# Nút bổ trợ (giữ tương thích ngược)
const TEX_BTN_GREEN := preload("res://assets/sprites/ui/btn_green_pill.webp")
const TEX_BTN_BLUE := preload("res://assets/sprites/ui/btn_blue_pill.webp")
const TEX_BTN_YELLOW := preload("res://assets/sprites/ui/btn_yellow_pill.webp")
const TEX_BTN_RED := preload("res://assets/sprites/ui/btn_red_pill.webp")
const TEX_BTN_PURPLE := preload("res://assets/sprites/ui/btn_purple_pill.webp")
const TEX_BTN_TEAL := preload("res://assets/sprites/ui/btn_teal_pill.webp")
const TEX_BTN_SQ_BLUE := preload("res://assets/sprites/ui/btn_square_blue.webp")
const TEX_BTN_SQ_ACTIVE := preload("res://assets/sprites/ui/btn_square_cyan_active.webp")

# Công tắc Settings chuẩn casual
const TEX_TOGGLE_ON := preload("res://assets/sprites/ui/toggle_on_green.webp")
const TEX_TOGGLE_OFF := preload("res://assets/sprites/ui/toggle_off_gray.webp")

# Icon chuẩn 100% Tidy Room
const TEX_ICON_SHOP_CART := preload("res://assets/sprites/ui/icon_shop_cart_tidy.webp")
const TEX_ICON_HOME_TIDY := preload("res://assets/sprites/ui/icon_home_house_tidy.webp")
const TEX_ICON_GEAR_WHITE := preload("res://assets/sprites/ui/icon_settings_gear_white.webp")
const TEX_ARROW_CURVED_GREEN := preload("res://assets/sprites/ui/icon_arrow_curved_green.webp")

# Icon mở rộng
const TEX_ICON_GEAR := preload("res://assets/sprites/ui/icon_settings_gear.webp")
const TEX_ICON_ALBUM := preload("res://assets/sprites/ui/icon_album_camera.webp")
const TEX_ICON_UNDO := preload("res://assets/sprites/ui/icon_undo_arrow.webp")
const TEX_ICON_HINT := preload("res://assets/sprites/ui/icon_hint_bulb.webp")
const TEX_ICON_FILL := preload("res://assets/sprites/ui/icon_fill_magnet.webp")
const TEX_ICON_STREAK := preload("res://assets/sprites/ui/icon_streak_flame.webp")
const TEX_ICON_LOCK := preload("res://assets/sprites/ui/icon_lock_gold.webp")
const TEX_ICON_SOUND := preload("res://assets/sprites/ui/icon_sound_on.webp")
const TEX_ICON_MUSIC := preload("res://assets/sprites/ui/icon_music_note.webp")
const TEX_ICON_HAND := preload("res://assets/sprites/ui/icon_hand_pointer.webp")
const TEX_HEART := preload("res://assets/sprites/ui/icon_heart_red.webp")
const TEX_COIN := preload("res://assets/sprites/ui/icon_coin_gold.webp")

const TEX_MEDAL_BRONZE := preload("res://assets/sprites/ui/medal_bronze.webp")
const TEX_MEDAL_SILVER := preload("res://assets/sprites/ui/medal_silver.webp")
const TEX_MEDAL_GOLD := preload("res://assets/sprites/ui/medal_gold.webp")


static var icon_filter := _make_icon_filter()


static func _make_icon_filter() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/icon_filter.gdshader")
	return mat


static func get_safe_margins(viewport: Viewport) -> Dictionary:
	## Quy đổi vùng an toàn màn hình (tai thỏ, Dynamic Island, thanh home gesture) sang tọa độ logic 1080x1920+.
	var res := {"top": 18.0, "bottom": 16.0, "left": 0.0, "right": 0.0}
	var safe := DisplayServer.get_display_safe_area()
	var win_sz := DisplayServer.window_get_size()
	if safe.size.x <= 0 or safe.size.y <= 0 or win_sz.x <= 0 or win_sz.y <= 0:
		return res
	var vp_sz := viewport.get_visible_rect().size if viewport != null else Vector2(1080.0, 1920.0)
	var sx := vp_sz.x / float(maxi(1, win_sz.x))
	var sy := vp_sz.y / float(maxi(1, win_sz.y))
	res["top"] = clampf(float(safe.position.y) * sy, 18.0, 120.0)
	var raw_bot := float(maxi(0, win_sz.y - (safe.position.y + safe.size.y))) * sy
	res["bottom"] = clampf(raw_bot, 16.0, 96.0)
	res["left"] = clampf(float(safe.position.x) * sx, 0.0, 80.0)
	var raw_right := float(maxi(0, win_sz.x - (safe.position.x + safe.size.x))) * sx
	res["right"] = clampf(raw_right, 0.0, 80.0)
	return res


static func make_popup_panel_style(pad_h: int = 64, pad_v: int = 64) -> StyleBox:
	return RaisedStyle.new(PANEL, 74, 10, 10, 22, pad_h, pad_v, false)


static func make_orange_inner_tray_style(radius: int = 32, pad_h: int = 24, pad_v: int = 22) -> StyleBox:
	return RaisedStyle.new(CREAM, radius, 6, 0, 9, pad_h, pad_v, false)


static func add_popup_header(card: Control, text: String, close_action: Callable = Callable()) -> void:
	var header := PanelContainer.new()
	header.set_anchors_preset(Control.PRESET_CENTER_TOP)
	header.offset_left = -303.0
	header.offset_right = 303.0
	header.offset_bottom = 152.0
	header.add_theme_stylebox_override("panel", RaisedStyle.new(AMBER, 68, 8, 8, 17, 28, 8))
	card.add_child(header)

	var title := Label.new()
	title.text = text
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	apply_game_label_style(title, 68, Color.WHITE, INK, 16)
	title.add_theme_constant_override("shadow_offset_y", 6)
	header.add_child(title)
	if close_action.is_valid():
		var close := make_close_button(120.0)
		close.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		close.offset_left = -118
		close.offset_right = 2
		close.offset_top = 12
		close.offset_bottom = 132
		close.pressed.connect(close_action)
		card.add_child(close)


static func make_popup_button(txt: String, palette: Array, font_size: int = POPUP_BTN_FONT_SIZE) -> Button:
	var b := UIMotion.TouchButton.new()
	b.text = txt
	b.custom_minimum_size = POPUP_BTN_SIZE
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	style_rect_button(b, palette, maxi(36, font_size + 4))
	return b


static func make_icon_badge_button(
	palette: Array,
	icon_tex: Texture2D,
	btn_size: float = 98.0,
	badge_text: String = "",
	badge_fill: Color = Color("#2ECC40"),
	badge_outline: Color = Color("#145A1F")
) -> Dictionary:
	## Tạo nút icon vuông bo tròn viền trắng chuẩn game casual (không chữ dài), kèm badge nhỏ ở góc trên phải.
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(btn_size, btn_size)
	holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	var btn := UIMotion.TouchButton.new()
	btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	style_rect_button(btn, palette, 20, 4, true)
	holder.add_child(btn)

	var ic := TextureRect.new()
	ic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var pad := btn_size * 0.21
	ic.offset_left = pad
	ic.offset_right = -pad
	ic.offset_top = pad * 0.78
	ic.offset_bottom = -pad * 1.25
	ic.material = icon_filter
	ic.texture = icon_tex
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(ic)

	var badge_panel := PanelContainer.new()
	badge_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	badge_panel.offset_left = -46.0
	badge_panel.offset_right = 8.0
	badge_panel.offset_top = -8.0
	badge_panel.offset_bottom = 28.0
	badge_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bsb := StyleBoxFlat.new()
	bsb.bg_color = badge_fill
	bsb.border_color = Color.WHITE
	bsb.set_border_width_all(3)
	bsb.set_corner_radius_all(16)
	bsb.shadow_color = Color(0.0, 0.0, 0.0, 0.25)
	bsb.shadow_size = 3
	bsb.shadow_offset = Vector2(0.0, 2.0)
	bsb.content_margin_left = 8
	bsb.content_margin_right = 8
	bsb.content_margin_top = 1
	bsb.content_margin_bottom = 2
	badge_panel.add_theme_stylebox_override("panel", bsb)
	badge_panel.visible = badge_text != ""
	holder.add_child(badge_panel)

	var badge_lbl := Label.new()
	badge_lbl.text = badge_text
	badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	apply_game_label_style(badge_lbl, 24, Color.WHITE, badge_outline, 5, false)
	badge_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge_panel.add_child(badge_lbl)

	return {
		"root": holder,
		"btn": btn,
		"badge_panel": badge_panel,
		"badge_label": badge_lbl,
		"badge_style": bsb,
	}


static func make_pill_style(tex: Texture2D, pad_h: int = 22, pad_v: int = 6, tint: Color = Color.WHITE) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v + 10
	sb.modulate_color = tint
	return sb


static func make_square_style(tex: Texture2D, pad: int = 10, tint: Color = Color.WHITE) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	sb.modulate_color = tint
	return sb


static func apply_game_label_style(
	lbl: Label,
	font_size: int,
	fill_col: Color = Color.WHITE,
	outline_col: Color = Color("#1B2A4A"),
	outline_size: int = 7,
	with_shadow: bool = true
) -> void:
	lbl.add_theme_font_override("font", FONT_DISPLAY)
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", fill_col)
	lbl.add_theme_color_override("font_outline_color", outline_col)
	lbl.add_theme_constant_override("outline_size", maxi(outline_size, roundi(font_size * 0.21)))
	if with_shadow:
		lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.32))
		lbl.add_theme_constant_override("shadow_offset_x", 0)
		lbl.add_theme_constant_override("shadow_offset_y", 3)
		lbl.add_theme_constant_override("shadow_outline_size", maxi(2, outline_size / 2))


static func make_game_banner_style(
	fill_col: Color,
	border_col: Color,
	radius: int = 22,
	pad_h: int = 18,
	pad_v: int = 10
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill_col
	sb.border_color = border_col
	sb.border_width_left = 4
	sb.border_width_right = 4
	sb.border_width_top = 4
	sb.border_width_bottom = 7
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.24)
	sb.shadow_size = 5
	sb.shadow_offset = Vector2(0.0, 3.0)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v + 2
	return sb


static func style_rect_button(btn: Button, palette: Array, font_size: int = 28,
		pad_h: int = 24, compact: bool = false, radius: float = 0.0) -> void:
	var r := radius if radius > 0 else (22.0 if compact else 42.0)
	var stroke := 4 if compact else 7
	var rim := 4 if compact else 6
	var depth := 8 if compact else 16
	var normal := RaisedStyle.new(palette, r, stroke, rim, depth, pad_h, 2)
	var pressed := RaisedStyle.new(palette, r, stroke, rim, depth * 0.45, pad_h, 2)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", normal)
	btn.add_theme_stylebox_override("pressed", normal if btn.toggle_mode else pressed)
	btn.add_theme_stylebox_override("disabled", RaisedStyle.new(OFF, r, stroke, rim, depth, pad_h, 2))
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.add_theme_font_override("font", FONT_DISPLAY)
	btn.add_theme_font_size_override("font_size", font_size)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color"]:
		btn.add_theme_color_override(key, Color.WHITE)
	btn.add_theme_color_override("font_outline_color", OFF[0] if btn.disabled else palette[0])
	btn.add_theme_constant_override("outline_size", maxi(6, roundi(font_size * 0.24)))


static func style_pill_button(
	btn: Button,
	tex: Texture2D,
	font_size: int = 26,
	outline_col: Color = Color("#1B1424"),
	outline_size: int = 6,
	pad_h: int = 22,
	pad_v: int = 6
) -> void:
	btn.add_theme_stylebox_override("normal", make_pill_style(tex, pad_h, pad_v, Color.WHITE))
	btn.add_theme_stylebox_override("hover", make_pill_style(tex, pad_h, pad_v, Color(1.06, 1.06, 1.06, 1.0)))
	btn.add_theme_stylebox_override("pressed", make_pill_style(tex, pad_h, pad_v, Color(0.88, 0.88, 0.88, 1.0)))
	btn.add_theme_stylebox_override("disabled", make_pill_style(tex, pad_h, pad_v, Color(0.75, 0.75, 0.75, 0.65)))
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.add_theme_font_override("font", FONT_DISPLAY)
	btn.add_theme_font_size_override("font_size", font_size)
	btn.add_theme_color_override("font_color", Color.WHITE)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", Color("#FFF8E1"))
	btn.add_theme_color_override("font_outline_color", outline_col)
	btn.add_theme_constant_override("outline_size", maxi(outline_size, roundi(font_size * 0.21)))
	btn.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.30))
	btn.add_theme_constant_override("shadow_offset_x", 0)
	btn.add_theme_constant_override("shadow_offset_y", 3)


static func make_close_button(btn_size: float = 104.0) -> Button:
	var btn := UIMotion.TouchButton.new()
	btn.custom_minimum_size = Vector2.ONE * btn_size
	btn.text = "X"
	btn.accessibility_name = "Close"
	style_rect_button(btn, DANGER, roundi(btn_size * 0.57), 0, false, btn_size * 0.5)
	return btn


static func make_settings_circle_button(btn_size: float = 84.0) -> TextureButton:
	var btn := UIMotion.TouchIcon.new()
	btn.texture_normal = TEX_BTN_SETTINGS_CIRCLE
	btn.ignore_texture_size = true
	btn.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	btn.custom_minimum_size = Vector2(btn_size, btn_size)
	return btn


static func make_shop_circle_button(btn_size: float = 104.0) -> TextureButton:
	var btn := UIMotion.TouchIcon.new()
	btn.texture_normal = TEX_BTN_SHOP_CIRCLE
	btn.ignore_texture_size = true
	btn.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	btn.custom_minimum_size = Vector2(btn_size, btn_size)
	return btn


static func make_framed_mascot(mascot_tex: Texture2D, box_size: float = 104.0, use_blue_frame: bool = true) -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(box_size, box_size)
	holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	var img := TextureRect.new()
	img.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var inset := box_size * 0.13
	img.offset_left = inset
	img.offset_right = -inset
	img.offset_top = inset
	img.offset_bottom = -inset
	img.texture = mascot_tex
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	holder.add_child(img)

	var frame := TextureRect.new()
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.texture = TEX_FRAME_AVATAR_BLUE if use_blue_frame else TEX_FRAME_AVATAR_GOLD
	frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frame.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(frame)
	return holder


static func make_tidy_white_pill(min_w: float = 152.0, min_h: float = 54.0) -> PanelContainer:
	## Pill nền trắng sạch viền xám nhạt chuẩn Top Bar của Circle Games - Tidy Room.
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(min_w, min_h)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#FFFFFF")
	sb.border_color = Color(0.75, 0.80, 0.88, 0.9)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(22)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.22)
	sb.shadow_size = 5
	sb.shadow_offset = Vector2(0.0, 3.0)
	sb.content_margin_left = 44
	sb.content_margin_right = 18
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	p.add_theme_stylebox_override("panel", sb)
	return p


static func make_green_plus_badge(sz: float = 34.0) -> PanelContainer:
	var badge := PanelContainer.new()
	badge.custom_minimum_size = Vector2(sz, sz)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#2ECC40")
	sb.border_color = Color.WHITE
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(int(sz * 0.5))
	badge.add_theme_stylebox_override("panel", sb)
	var l := Label.new()
	l.text = "+"
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 22)
	l.add_theme_color_override("font_color", Color.WHITE)
	badge.add_child(l)
	return badge
