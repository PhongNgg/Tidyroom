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

const FONT_DISPLAY := preload("res://assets/fonts/display.tres")
const FONT_EN := preload("res://assets/fonts/LilitaOne-Regular.ttf")
const FONT_VI := preload("res://assets/fonts/TidyRound.ttf")

const TEX_FRAME_AVATAR_GOLD := preload("res://assets/sprites/ui/frame_avatar_gold.webp")
const TEX_FRAME_AVATAR_BLUE := preload("res://assets/sprites/ui/frame_avatar_blue.webp")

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

const TEX_ARROW_CURVED_GREEN := preload("res://assets/sprites/ui/icon_arrow_curved_green.webp")
const TEX_ICON_HAND := preload("res://assets/sprites/ui/icon_hand_pointer.webp")
const TEX_COIN := preload("res://assets/sprites/ui/icon_coin_gold.webp")
const TEX_REWARDED_VIDEO := preload("res://assets/sprites/ui/icon_rewarded_video.svg")
const VIDEO_ICON_WIDTH := 48
const VIDEO_ICON_SIZE := Vector2(48.0, 34.0)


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
	sb.corner_detail = 16
	sb.anti_aliasing = true
	sb.anti_aliasing_size = 1.5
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


static func make_video_button(description: String) -> Button:
	var btn := UIMotion.TouchButton.new()
	btn.accessibility_name = description
	btn.icon = TEX_REWARDED_VIDEO
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	btn.expand_icon = false
	btn.add_theme_constant_override("icon_max_width", VIDEO_ICON_WIDTH)
	style_rect_button(btn, AMBER, 28, 8, true)
	return btn


static func make_close_button(btn_size: float = 104.0) -> Button:
	return _make_circle_vector_button(btn_size, "close", "Close", DANGER)


class CircleVectorIcon extends Control:
	var kind: String = "settings"

	func _init(icon_kind: String) -> void:
		kind = icon_kind
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5
		match kind:
			"close":
				_draw_cross(c, r, r * 0.45, DANGER[0])
				_draw_cross(c, r, r * 0.27, Color.WHITE)
			"settings":
				_draw_gear(c, r)
			"shop":
				_draw_cart(c, r)

	func _draw_cross(c: Vector2, r: float, width: float, color: Color) -> void:
		for direction in [Vector2(1, 1), Vector2(1, -1)]:
			var arm: Vector2 = direction * (r * 0.32)
			draw_line(c - arm, c + arm, color, width, true)
			draw_circle(c - arm, width * 0.5, color, true, -1.0, true)
			draw_circle(c + arm, width * 0.5, color, true, -1.0, true)

	func _draw_gear(c: Vector2, r: float) -> void:
		var col := Color.WHITE
		var shade := Color("#A84B0645")
		for pass_idx in [0, 1]:
			var off := Vector2(0.0, r * 0.06) if pass_idx == 0 else Vector2.ZERO
			var fill := shade if pass_idx == 0 else col
			var center := c + off
			var teeth := 8
			var inner_r := r * 0.34
			var outer_r := r * 0.50
			var tooth_len := r * 0.14
			var tooth_hw := r * 0.095
			for i in range(teeth):
				var ang := float(i) * TAU / float(teeth)
				var dir := Vector2.from_angle(ang)
				var perp := Vector2(-dir.y, dir.x)
				var a := center + dir * (outer_r - r * 0.04)
				var b := center + dir * (outer_r + tooth_len)
				var quad := PackedVector2Array([
					a - perp * (tooth_hw * 1.15),
					a + perp * (tooth_hw * 1.15),
					b + perp * (tooth_hw * 0.85),
					b - perp * (tooth_hw * 0.85),
				])
				draw_colored_polygon(quad, fill)
			draw_circle(center, outer_r, fill, true, -1.0, true)
			if pass_idx == 1:
				draw_circle(center, inner_r * 0.64, Color("#EA7907"), true, -1.0, true)

	func _draw_cart(c: Vector2, r: float) -> void:
		var col := Color.WHITE
		var shade := Color("#A84B0645")
		for pass_idx in [0, 1]:
			var off := Vector2(0.0, r * 0.06) if pass_idx == 0 else Vector2.ZERO
			var fill := shade if pass_idx == 0 else col
			var o := c + off
			var w := r * 0.105
			# Handle bar
			var h0 := o + Vector2(-r * 0.42, -r * 0.28)
			var h1 := o + Vector2(-r * 0.26, -r * 0.28)
			var h2 := o + Vector2(-r * 0.16, r * 0.16)
			var h3 := o + Vector2(r * 0.34, r * 0.16)
			draw_line(h0, h1, fill, w, true)
			draw_line(h1, h2, fill, w, true)
			draw_line(h2, h3, fill, w, true)
			draw_circle(h0, w * 0.5, fill, true, -1.0, true)
			# Solid angled cart basket
			var basket := PackedVector2Array([
				o + Vector2(-r * 0.23, -r * 0.16),
				o + Vector2(r * 0.42, -r * 0.16),
				o + Vector2(r * 0.33, r * 0.14),
				o + Vector2(-r * 0.15, r * 0.14),
			])
			draw_colored_polygon(basket, fill)
			# Two round wheels
			draw_circle(o + Vector2(-r * 0.09, r * 0.31), r * 0.088, fill, true, -1.0, true)
			draw_circle(o + Vector2(r * 0.25, r * 0.31), r * 0.088, fill, true, -1.0, true)


static func _make_circle_vector_button(btn_size: float, icon_kind: String, a11y_name: String,
		palette: Array = AMBER) -> Button:
	var btn := UIMotion.TouchButton.new()
	btn.custom_minimum_size = Vector2(btn_size, btn_size)
	btn.accessibility_name = a11y_name
	var r := btn_size * 0.5
	var normal := RaisedStyle.new(palette, r, 5.0, 6.0, 5.0, 0.0, 0.0, true)
	var pressed := RaisedStyle.new(palette, r, 5.0, 6.0, 2.0, 0.0, 0.0, true)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", normal)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("disabled", RaisedStyle.new(OFF, r, 5.0, 6.0, 5.0, 0.0, 0.0, true))
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var icon := CircleVectorIcon.new(icon_kind)
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	icon.offset_bottom = -3.0
	btn.add_child(icon)
	return btn


static func make_settings_circle_button(btn_size: float = 84.0) -> Button:
	return _make_circle_vector_button(btn_size, "settings", "Settings")


static func make_shop_circle_button(btn_size: float = 104.0) -> Button:
	return _make_circle_vector_button(btn_size, "shop", "Shop")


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
	img.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	holder.add_child(img)

	var frame := TextureRect.new()
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.texture = TEX_FRAME_AVATAR_BLUE if use_blue_frame else TEX_FRAME_AVATAR_GOLD
	frame.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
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
	sb.corner_detail = 16
	sb.anti_aliasing = true
	sb.anti_aliasing_size = 1.5
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.22)
	sb.shadow_size = 5
	sb.shadow_offset = Vector2(0.0, 3.0)
	sb.content_margin_left = 44
	sb.content_margin_right = 18
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	p.add_theme_stylebox_override("panel", sb)
	return p


class GreenPlusBadge extends Control:
	func _init(sz: float = 36.0) -> void:
		custom_minimum_size = Vector2(sz, sz)
		size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := minf(size.x, size.y) * 0.5
		if r <= 2.0:
			return
		var c := size * 0.5
		var ci := get_canvas_item()
		RaisedStyle.draw_circle_aa(ci, c, r, Color.WHITE, Color("#E6F5E8"))
		var inner_r := maxf(2.0, r - maxf(2.5, r * 0.16))
		RaisedStyle.draw_circle_aa(ci, c, inner_r, Color("#46DE55"), Color("#1FA630"))
		var bar_len := inner_r * 1.18
		var bar_thick := maxf(3.6, inner_r * 0.34)
		var bar_r := bar_thick * 0.5
		RaisedStyle.draw_round_rect(ci, Rect2(c.x - bar_len * 0.5, c.y - bar_thick * 0.5, bar_len, bar_thick), bar_r, Color.WHITE, Color.WHITE)
		RaisedStyle.draw_round_rect(ci, Rect2(c.x - bar_thick * 0.5, c.y - bar_len * 0.5, bar_thick, bar_len), bar_r, Color.WHITE, Color.WHITE)


static func make_green_plus_badge(sz: float = 36.0) -> Control:
	return GreenPlusBadge.new(sz)
