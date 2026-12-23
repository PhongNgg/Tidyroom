class_name UIThemeHelper
extends RefCounted
## Bộ helper quản lý toàn bộ asset UI chuẩn 100% Circle Games - Tidy Room:
## - Nút chữ nhật bo tròn viền trắng (Green / Blue / Yellow), nút tròn Settings, nút X đỏ.
## - Khung popup kem 9-slice, khung Avatar xanh dương / vàng, công tắc gạt xanh / xám, ribbon & huy chương.

const FONT_DISPLAY := preload("res://assets/fonts/LilitaOne-Regular.ttf")
const FONT_BODY := preload("res://assets/fonts/Fredoka.ttf")

const TEX_PANEL_CREAM := preload("res://assets/sprites/ui/panel_popup_cream.webp")
const TEX_PANEL_ORANGE := preload("res://assets/sprites/ui/panel_popup_orange.webp")
const TEX_PANEL_HUD := preload("res://assets/sprites/ui/panel_hud_header.webp")
const TEX_FRAME_AVATAR_GOLD := preload("res://assets/sprites/ui/frame_avatar_gold.webp")
const TEX_FRAME_AVATAR_BLUE := preload("res://assets/sprites/ui/frame_avatar_blue.webp")
const TEX_LOGO := preload("res://assets/sprites/ui/logo_tidy_room_badge.webp")

# Bộ giỏ & khay chủ đạo màu vàng cam
const TEX_BIN_OPEN_ORANGE := preload("res://assets/sprites/ui/bin_open_orange.webp")
const TEX_BIN_LOCKED_ORANGE := preload("res://assets/sprites/ui/bin_locked_orange.webp")
const TEX_TRAY_ORANGE := preload("res://assets/sprites/ui/holding_tray_7slot_orange.webp")

# Nút chuẩn 100% viền trắng đồng bộ 6 màu, khử răng cưa 4x, đổ bóng không cắt viền
const TEX_BTN_GREEN_RECT := preload("res://assets/sprites/ui/btn_green_rect_tidy.webp")
const TEX_BTN_BLUE_RECT := preload("res://assets/sprites/ui/btn_blue_rect_tidy.webp")
const TEX_BTN_YELLOW_RECT := preload("res://assets/sprites/ui/btn_yellow_rect_tidy.webp")
const TEX_BTN_RED_RECT := preload("res://assets/sprites/ui/btn_red_rect_tidy.webp")
const TEX_BTN_PURPLE_RECT := preload("res://assets/sprites/ui/btn_purple_rect_tidy.webp")
const TEX_BTN_TEAL_RECT := preload("res://assets/sprites/ui/btn_teal_rect_tidy.webp")
const TEX_BTN_SQ_BLUE_TIDY := preload("res://assets/sprites/ui/btn_sq_blue_tidy.webp")
const TEX_BTN_SQ_PURPLE_TIDY := preload("res://assets/sprites/ui/btn_sq_purple_tidy.webp")
const TEX_BTN_SQ_TEAL_TIDY := preload("res://assets/sprites/ui/btn_sq_teal_tidy.webp")
const TEX_BTN_SQ_GREEN_TIDY := preload("res://assets/sprites/ui/btn_sq_green_tidy.webp")
const TEX_BTN_SQ_GRAY_TIDY := preload("res://assets/sprites/ui/btn_sq_gray_tidy.webp")
const TEX_BTN_SQ_ORANGE_TIDY := preload("res://assets/sprites/ui/btn_sq_orange_tidy.webp")
const TEX_BTN_SETTINGS_CIRCLE := preload("res://assets/sprites/ui/btn_settings_circle_orange.webp")
const TEX_BTN_SHOP_CIRCLE := preload("res://assets/sprites/ui/btn_shop_circle_orange.webp")
const TEX_BTN_CLOSE_X := preload("res://assets/sprites/ui/btn_close_red_circle.webp")

# 4 icon trắng sắc nét cho hàng công tắc Settings / Pause
const TEX_ICON_PAUSE_MUSIC := preload("res://assets/sprites/ui/icon_pause_music_white.webp")
const TEX_ICON_PAUSE_SOUND := preload("res://assets/sprites/ui/icon_pause_sound_white.webp")
const TEX_ICON_PAUSE_VIBRATE := preload("res://assets/sprites/ui/icon_pause_vibrate_white.webp")
const TEX_ICON_PAUSE_HINT := preload("res://assets/sprites/ui/icon_pause_hint_white.webp")

# Kích thước chuẩn đồng nhất cỡ lớn tối ưu cho chạm cảm ứng Mobile trong toàn bộ Popup
const POPUP_BTN_SIZE := Vector2(620.0, 138.0)
const POPUP_BTN_FONT_SIZE := 40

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

# Ribbon banners
const TEX_RIBBON_GOLD := preload("res://assets/sprites/ui/banner_ribbon_gold.webp")
const TEX_RIBBON_BLUE := preload("res://assets/sprites/ui/banner_ribbon_blue.webp")
const TEX_RIBBON_RED := preload("res://assets/sprites/ui/banner_ribbon_red.webp")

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


static func make_popup_panel_style(pad_h: int = 64, pad_v: int = 64) -> StyleBoxTexture:
	## Khung popup chủ đạo màu vàng cam viền trắng 9-slice đồng bộ toàn bộ game.
	var sb := StyleBoxTexture.new()
	sb.texture = TEX_PANEL_ORANGE
	sb.texture_margin_left = 104
	sb.texture_margin_right = 104
	sb.texture_margin_top = 104
	sb.texture_margin_bottom = 112
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb


static func make_orange_header_pill_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#FF9800")
	sb.border_color = Color.WHITE
	sb.border_width_left = 7
	sb.border_width_right = 7
	sb.border_width_top = 7
	sb.border_width_bottom = 10
	sb.set_corner_radius_all(42)
	sb.shadow_color = Color(0.28, 0.11, 0.0, 0.34)
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(0.0, 4.0)
	sb.content_margin_left = 40
	sb.content_margin_right = 40
	sb.content_margin_top = 12
	sb.content_margin_bottom = 16
	return sb


static func make_orange_inner_tray_style(radius: int = 32, pad_h: int = 24, pad_v: int = 22) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#FFF4DE")
	sb.border_color = Color("#FFE0A3")
	sb.border_width_left = 5
	sb.border_width_right = 5
	sb.border_width_top = 5
	sb.border_width_bottom = 8
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb


static func make_rect_btn_style(
	tex: Texture2D,
	pad_h: int = 24,
	pad_v: int = 4,
	tint: Color = Color.WHITE,
	use_three_slice: bool = true
) -> StyleBoxTexture:
	## 3-slice ngang thuần (margin_top = margin_bottom = 0): đảm bảo tỷ lệ dọc đồng nhất 100%,
	## TUYỆT ĐỐI không sinh vệt cắt viền hay lệch mipmap ở hai cạnh trái/phải.
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	if use_three_slice:
		sb.texture_margin_left = 54
		sb.texture_margin_right = 54
		sb.texture_margin_top = 0
		sb.texture_margin_bottom = 0
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	# Bù khoảng đệm bóng đổ đáy của sprite (pad_bot 17px vs pad_top 8.5px) để chữ nằm đúng giữa mặt nút màu
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v + (12 if use_three_slice else 5)
	sb.modulate_color = tint
	return sb


static func make_popup_button(
	txt: String,
	tex: Texture2D,
	outline_col: Color,
	font_size: int = POPUP_BTN_FONT_SIZE
) -> Button:
	## Tạo nút popup chuẩn đồng kích thước POPUP_BTN_SIZE (480x108), viền trắng, căn giữa tuyệt đối.
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = POPUP_BTN_SIZE
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	style_rect_button(b, tex, font_size, outline_col, 7, 24, 4, true)
	return b


static func make_icon_badge_button(
	bg_tex: Texture2D,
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

	var btn := Button.new()
	btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	style_rect_button(btn, bg_tex, 20, Color("#1B1424"), 5, 4, 4, false)
	holder.add_child(btn)

	var ic := TextureRect.new()
	ic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var pad := btn_size * 0.21
	ic.offset_left = pad
	ic.offset_right = -pad
	ic.offset_top = pad * 0.78
	ic.offset_bottom = -pad * 1.25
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
	apply_game_label_style(badge_lbl, 19, Color.WHITE, badge_outline, 5, false)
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


static func make_ribbon_style(tex: Texture2D, pad_h: int = 72, pad_top: int = 6, pad_bottom: int = 38) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	# Phần dải ruy-băng chính nằm ở nửa trên texture, đuôi ruy-băng buông xuống dưới
	sb.content_margin_top = pad_top
	sb.content_margin_bottom = pad_bottom
	return sb


static func apply_game_label_style(
	lbl: Label,
	font_size: int,
	fill_col: Color = Color.WHITE,
	outline_col: Color = Color("#1B2A4A"),
	outline_size: int = 7,
	with_shadow: bool = true
) -> void:
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", fill_col)
	lbl.add_theme_color_override("font_outline_color", outline_col)
	lbl.add_theme_constant_override("outline_size", outline_size)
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


static func style_rect_button(
	btn: Button,
	tex: Texture2D,
	font_size: int = 28,
	outline_col: Color = Color("#1B1424"),
	outline_size: int = 7,
	pad_h: int = 24,
	pad_v: int = 4,
	use_three_slice: bool = true
) -> void:
	btn.add_theme_stylebox_override("normal", make_rect_btn_style(tex, pad_h, pad_v, Color.WHITE, use_three_slice))
	btn.add_theme_stylebox_override("hover", make_rect_btn_style(tex, pad_h, pad_v, Color(1.05, 1.05, 1.05, 1.0), use_three_slice))
	btn.add_theme_stylebox_override("pressed", make_rect_btn_style(tex, pad_h, pad_v, Color(0.90, 0.90, 0.90, 1.0), use_three_slice))
	btn.add_theme_stylebox_override("disabled", make_rect_btn_style(tex, pad_h, pad_v, Color(0.75, 0.75, 0.75, 0.65), use_three_slice))
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.add_theme_font_size_override("font_size", font_size)
	btn.add_theme_color_override("font_color", Color.WHITE)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", Color("#FFF8E1"))
	btn.add_theme_color_override("font_outline_color", outline_col)
	btn.add_theme_constant_override("outline_size", outline_size)
	btn.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.30))
	btn.add_theme_constant_override("shadow_offset_x", 0)
	btn.add_theme_constant_override("shadow_offset_y", 3)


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
	btn.add_theme_font_size_override("font_size", font_size)
	btn.add_theme_color_override("font_color", Color.WHITE)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", Color("#FFF8E1"))
	btn.add_theme_color_override("font_outline_color", outline_col)
	btn.add_theme_constant_override("outline_size", outline_size)
	btn.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.30))
	btn.add_theme_constant_override("shadow_offset_x", 0)
	btn.add_theme_constant_override("shadow_offset_y", 3)


static func make_close_button(btn_size: float = 82.0) -> TextureButton:
	var btn := TextureButton.new()
	btn.texture_normal = TEX_BTN_CLOSE_X
	btn.ignore_texture_size = true
	btn.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	btn.custom_minimum_size = Vector2(btn_size, btn_size)
	return btn


static func make_settings_circle_button(btn_size: float = 84.0) -> TextureButton:
	var btn := TextureButton.new()
	btn.texture_normal = TEX_BTN_SETTINGS_CIRCLE
	btn.ignore_texture_size = true
	btn.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	btn.custom_minimum_size = Vector2(btn_size, btn_size)
	return btn


static func make_shop_circle_button(btn_size: float = 104.0) -> TextureButton:
	var btn := TextureButton.new()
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
