class_name TrayBarUI
extends HBoxContainer
## Khay chứa tạm 7 ô dùng texture thật holding_tray_7slot_orange.webp + hiển thị ảnh thật của vật phẩm
## trong từng ô + Hộp Vàng thật overflow_box_gold.webp khi có đồ cất tạm.

signal unlock_slot_pressed(slot_index: int)

const RaisedStyle := preload("res://scenes/ui/raised_style.gd")
const TEX_OVERFLOW_BOX := preload("res://assets/sprites/ui/overflow_box_gold.webp")
const TRAY_REF_SIZE := Vector2(920.0, 154.0)

var _tray_root: Control
var _tray_bg: TrayVectorBg
var _slot_containers: Array[Control] = []
var _slot_icons: Array[TextureRect] = []
var _slot_unlock_btns: Array[Button] = []
var _overflow_root: Control
var _overflow_label: Label
var _warning_pulse: bool = false
var _pulse_time: float = 0.0


class TrayVectorBg extends Control:
	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w <= 40.0 or h <= 20.0:
			return
		var ci := get_canvas_item()
		var sx := w / TRAY_REF_SIZE.x
		var sy := h / TRAY_REF_SIZE.y
		var s := minf(sx, sy)
		# Soft drop shadow
		RaisedStyle.draw_round_rect(ci, Rect2(2.0 * sx, 8.0 * sy, w - 4.0 * sx, h - 6.0 * sy), 42.0 * s, Color(0.24, 0.09, 0.02, 0.22), Color(0.24, 0.09, 0.02, 0.34))
		# Outer dark-brown border & golden-orange bevel frame
		var outer := Rect2(0.0, 2.0 * sy, w, h - 10.0 * sy)
		RaisedStyle.draw_round_rect(ci, outer, 42.0 * s, Color("#7A3306"), Color("#5C2202"))
		var frame := outer.grow(-5.5 * s)
		RaisedStyle.draw_round_rect(ci, frame, 36.0 * s, Color("#FFD460"), Color("#DA6C08"))
		# Top glossy rim highlight
		var gloss := Rect2(frame.position.x + 12.0 * sx, frame.position.y + 3.0 * sy, frame.size.x - 24.0 * sx, 16.0 * sy)
		RaisedStyle.draw_round_rect(ci, gloss, 12.0 * s, Color("#FFF4C2D8"), Color("#FFE08220"))
		# Inner recessed cream bed
		var bed_outer := Rect2(19.0 * sx, 19.0 * sy, w - 38.0 * sx, h - 46.0 * sy)
		RaisedStyle.draw_round_rect(ci, bed_outer, 28.0 * s, Color("#A45112"), Color("#FFE4AA"))
		var bed := bed_outer.grow(-3.5 * s)
		RaisedStyle.draw_round_rect(ci, bed, 24.0 * s, Color("#F6DFC2"), Color("#FFF7EB"))
		# 7 recessed rounded slot wells aligned to exact cell anchors
		for i in range(7):
			var left := (42.0 + 121.0 * i) * sx
			var well_outer := Rect2(left - 2.0 * sx, 31.0 * sy, 114.0 * sx, 81.0 * sy)
			RaisedStyle.draw_round_rect(ci, well_outer, 16.0 * s, Color("#C9A582"), Color("#FFF7EB"))
			var well := well_outer.grow(-3.0 * s)
			RaisedStyle.draw_round_rect(ci, well, 13.0 * s, Color("#E7CCB0"), Color("#F6E6D3"))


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

	_tray_bg = TrayVectorBg.new()
	_tray_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_tray_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tray_root.add_child(_tray_bg)

	# Slot bounds in the original 920 x 154 tray. Keep icons, touch targets
	# and flight destinations aligned even when the overflow box appears.
	var tray_size := TRAY_REF_SIZE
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

		var btn := UIThemeHelper.make_video_button("Watch a video to unlock tray slot %d" % (i + 1))
		btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		btn.visible = false
		btn.pressed.connect(unlock_slot_pressed.emit.bind(i))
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
	var open_slots: Array = snapshot["open_slots"]
	var entries: Array = snapshot.get("items", [])
	var overflow_cnt: int = int(snapshot.get("overflow_count", 0))
	var one_left: bool = bool(snapshot.get("is_one_slot_left", false))

	_warning_pulse = one_left or bool(snapshot.get("is_full", false))

	for i in range(7):
		var icon := _slot_icons[i]
		var btn := _slot_unlock_btns[i]
		var entry_index := open_slots.find(i)
		if entry_index == -1:
			icon.visible = false
			btn.visible = true
		else:
			btn.visible = false
			if entry_index < entries.size():
				var e: Dictionary = entries[entry_index]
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
