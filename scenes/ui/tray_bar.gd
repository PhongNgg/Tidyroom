class_name TrayBarUI
extends HBoxContainer
## Khay chứa tạm 7 ô dùng texture thật holding_tray_7slot.webp + hiển thị ảnh thật của vật phẩm
## trong từng ô + Hộp Vàng thật overflow_box_gold.webp khi có đồ cất tạm.

signal unlock_slot_pressed()

const TEX_OVERFLOW_BOX := preload("res://assets/sprites/ui/overflow_box_gold.webp")

var _tray_root: Control
var _tray_bg: TextureRect
var _slot_containers: Array[Control] = []
var _slot_icons: Array[TextureRect] = []
var _slot_unlock_btns: Array[Button] = []
var _overflow_root: Control
var _overflow_label: Label
var _warning_pulse: bool = false
var _pulse_time: float = 0.0


func _ready() -> void:
	custom_minimum_size = Vector2(960.0, 158.0)
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_theme_constant_override("separation", 12)
	_build_ui()


func _process(delta: float) -> void:
	var base_col := EconomyManager.get_selected_skin_tint()
	if not _warning_pulse:
		_tray_bg.modulate = base_col
		return
	_pulse_time += delta
	var a := 0.5 + 0.5 * sin(_pulse_time * 7.5)
	_tray_bg.modulate = base_col.lerp(Color(1.0, 0.55, 0.50), a * 0.55)


func _build_ui() -> void:
	_tray_root = Control.new()
	_tray_root.custom_minimum_size = Vector2(924.0, 158.0)
	add_child(_tray_root)

	_tray_bg = TextureRect.new()
	_tray_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_tray_bg.texture = UIThemeHelper.TEX_TRAY_ORANGE
	_tray_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_tray_bg.stretch_mode = TextureRect.STRETCH_SCALE
	_tray_root.add_child(_tray_bg)

	# Slot bounds in the original 920 x 154 tray. Keep icons, touch targets
	# and flight destinations aligned even when the overflow box appears.
	var tray_size := _tray_bg.texture.get_size()
	for i in range(7):
		var cell := Control.new()
		var left := 42.0 + 121.0 * i
		cell.anchor_left = left / tray_size.x
		cell.anchor_right = (left + 110.0) / tray_size.x
		cell.anchor_top = 34.0 / tray_size.y
		cell.anchor_bottom = 108.0 / tray_size.y
		_tray_root.add_child(cell)
		_slot_containers.append(cell)

		var icon := TextureRect.new()
		icon.material = UIThemeHelper.icon_filter
		icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		icon.offset_left = 6.0
		icon.offset_right = -6.0
		icon.offset_top = 6.0
		icon.offset_bottom = -6.0
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.visible = false
		cell.add_child(icon)
		_slot_icons.append(icon)

		var btn := UIMotion.TouchButton.new()
		btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		btn.text = str(EconomyManager.COST_UNLOCK_TRAY_SLOT)
		btn.icon = UIThemeHelper.TEX_COIN
		btn.add_theme_constant_override("icon_max_width", 32)
		btn.add_theme_constant_override("h_separation", 0)
		UIThemeHelper.style_rect_button(btn, UIThemeHelper.TEX_BTN_SQ_ORANGE_TIDY, 32, Color("#6D3200"), 6, 10, 2, false)
		# Ignore transparent padding around the orange button face.
		for state in ["normal", "hover", "pressed", "disabled"]:
			var style := btn.get_theme_stylebox(state) as StyleBoxTexture
			style.region_rect = Rect2(8, 6, 128, 124)
		btn.visible = false
		btn.pressed.connect(func() -> void: unlock_slot_pressed.emit())
		cell.add_child(btn)
		_slot_unlock_btns.append(btn)

	# Hộp Vàng Overflow Box thật (chỉ hiện khi người chơi dùng Play On)
	_overflow_root = Control.new()
	_overflow_root.custom_minimum_size = Vector2(106.0, 106.0)
	_overflow_root.visible = false
	add_child(_overflow_root)

	var box_tex := TextureRect.new()
	box_tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box_tex.texture = TEX_OVERFLOW_BOX
	box_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	box_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_overflow_root.add_child(box_tex)

	_overflow_label = Label.new()
	_overflow_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overflow_label.offset_top = 18.0
	_overflow_label.text = "0"
	_overflow_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_overflow_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_overflow_label.add_theme_font_size_override("font_size", 38)
	_overflow_label.add_theme_color_override("font_color", Color.WHITE)
	_overflow_label.add_theme_color_override("font_outline_color", Color("#6D3B00"))
	_overflow_label.add_theme_constant_override("outline_size", 7)
	_overflow_root.add_child(_overflow_label)


func update_view(snapshot: Dictionary, catalog: ContentCatalog) -> void:
	var unlocked: int = int(snapshot.get("unlocked_slots", 5))
	var entries: Array = snapshot.get("items", [])
	var overflow_cnt: int = int(snapshot.get("overflow_count", 0))
	var one_left: bool = bool(snapshot.get("is_one_slot_left", false))

	_warning_pulse = one_left or bool(snapshot.get("is_full", false))

	for i in range(7):
		var icon := _slot_icons[i]
		var btn := _slot_unlock_btns[i]
		if i >= unlocked:
			icon.visible = false
			btn.visible = true
		else:
			btn.visible = false
			if i < entries.size():
				var e: Dictionary = entries[i]
				var idef := catalog.get_item(e.get("item_id", &""))
				icon.texture = idef.texture if idef != null else null
				icon.visible = icon.texture != null
			else:
				icon.visible = false

	_overflow_root.visible = overflow_cnt > 0
	_overflow_label.text = "%d" % overflow_cnt


func get_slot_screen_pos(slot_index: int) -> Vector2:
	var idx := clampi(slot_index, 0, _slot_containers.size() - 1)
	var c := _slot_containers[idx]
	return c.global_position + c.size * 0.5


func get_overflow_screen_pos() -> Vector2:
	if _overflow_root != null and _overflow_root.visible:
		return _overflow_root.global_position + _overflow_root.size * 0.5
	return _tray_root.global_position + Vector2(_tray_root.size.x, _tray_root.size.y * 0.5)
