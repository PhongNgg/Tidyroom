extends Control
## Startup only. Load the selected artwork on demand and release it with this overlay.

const LOGO_EN := "res://assets/branding/tidy_pile.png"
const LOGO_VI := "res://assets/branding/don_phong.png"
const CENTER := Vector2(0.5, 0.425)

var logo := TextureRect.new()
var bar := ProgressBar.new()
var status := Label.new()
var _sky := GradientTexture2D.new()


func _ready() -> void:
	name = "LoadingScreen"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_sky.gradient = Gradient.new()
	_sky.gradient.colors = PackedColorArray([Color("#FFF9CF"), Color("#8CEBF5"), Color("#23A7DB")])
	_sky.gradient.offsets = PackedFloat32Array([0.0, 0.49, 1.0])
	_sky.width = 512
	_sky.height = 512
	_sky.fill = GradientTexture2D.FILL_RADIAL
	_sky.fill_from = CENTER
	_sky.fill_to = CENTER + Vector2(0.58, 0)
	_sky.use_hdr = false

	logo.texture = load(LOGO_VI if TranslationServer.get_locale() == "vi" else LOGO_EN)
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(logo)

	var frame := PanelContainer.new()
	var rim := StyleBoxFlat.new()
	rim.bg_color = Color("#FFFAE6")
	rim.border_color = Color("#125B91")
	rim.set_border_width_all(6)
	rim.set_corner_radius_all(44)
	rim.set_content_margin_all(13)
	rim.corner_detail = 18
	rim.shadow_color = Color("#14578655")
	rim.shadow_offset = Vector2(0, 8)
	rim.shadow_size = 4
	frame.add_theme_stylebox_override("panel", rim)
	add_child(frame)
	bar.show_percentage = false
	bar.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.max_value = 1.0
	bar.step = 0.001
	bar.add_theme_stylebox_override("background", UIThemeHelper.RaisedStyle.new(
		[Color("#134579"), Color("#134579"), Color("#176298"), Color("#389CCA")],
		30, 4, 0, 0, 0, 0, false))
	bar.add_theme_stylebox_override("fill", UIThemeHelper.RaisedStyle.new(
		UIThemeHelper.AMBER, 30, 3, 0, 5, 0, 0))
	frame.add_child(bar)

	status.text = "Loading..."
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UIThemeHelper.apply_game_label_style(status, 48, Color.WHITE, Color("#125B91"), 10)
	add_child(status)
	for child: Control in [logo, frame, status]:
		child.set_anchors_preset(Control.PRESET_CENTER)
		child.anchor_top = CENTER.y
		child.anchor_bottom = CENTER.y
	logo.offset_left = -475.0
	logo.offset_right = 475.0
	logo.offset_top = -317.0
	logo.offset_bottom = 317.0
	frame.offset_left = -352.0
	frame.offset_right = 352.0
	frame.offset_top = 432.0
	frame.offset_bottom = 518.0
	status.offset_left = -352.0
	status.offset_right = 352.0
	status.offset_top = 548.0
	status.offset_bottom = 626.0
	resized.connect(queue_redraw)


func _draw() -> void:
	draw_texture_rect(_sky, Rect2(Vector2.ZERO, size), false)
	var center := size * CENTER
	var length := size.length()
	for i in 18:
		var angle := TAU * i / 18.0
		var left := center + Vector2.from_angle(angle - 0.078) * length
		var right := center + Vector2.from_angle(angle + 0.078) * length
		draw_polygon(PackedVector2Array([center, left, right]),
			PackedColorArray([Color("#FFFFFF42"), Color("#FFFFFF00"), Color("#FFFFFF00")]))
	for point: Vector3 in [Vector3(0.18, 0.18, 18), Vector3(0.76, 0.12, 10), Vector3(0.87, 0.78, 22),
			Vector3(0.1, 0.69, 11), Vector3(0.28, 0.88, 16), Vector3(0.8, 0.87, 7)]:
		var p := size * Vector2(point.x, point.y)
		var arm := point.z
		var glint := PackedVector2Array()
		for i in 8:
			glint.append(p + Vector2.from_angle(i * PI / 4.0) * (arm if i % 2 == 0 else arm * 0.33))
		draw_colored_polygon(glint, Color("#FFFFFFB0"))
