class_name RoomAlbumPopupUI
extends Control
## Album Kỷ Niệm Phòng Sạch ("Before -> After" Polaroid Gallery):
## Hiển thị trọn bộ 10 căn phòng chủ đề. Mỗi phòng dọn sạch mở khóa tấm ảnh Polaroid
## kèm huy chương (Bronze 1+, Silver 3+, Gold 5+), số lần dọn và thời gian kỷ lục.

const TEX_BTN_BLUE := preload("res://assets/sprites/ui/btn_blue_pill.webp")
const TEX_MASCOT := preload("res://assets/icons/android/ic_launcher_192.png")

var _card: PanelContainer
var _viewer_card: PanelContainer
var _summary_label: Label
var _grid: GridContainer
var _viewer_overlay: Control
var _viewer_photo: TextureRect
var _viewer_title: Label
var _viewer_meta: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	_build_ui()


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.05, 0.06, 0.12, 0.84)
	add_child(bg)

	var card := PanelContainer.new()
	_card = card
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_left = -480.0
	card.offset_right = 480.0
	card.offset_top = -840.0
	card.offset_bottom = 840.0
	card.add_theme_stylebox_override("panel", UIThemeHelper.make_popup_panel_style(76, 86))
	add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	card.add_child(v)

	# Header với Mascot Gấu Hồng đóng khung xanh + tiêu đề Album
	var hdr := HBoxContainer.new()
	hdr.alignment = BoxContainer.ALIGNMENT_CENTER
	hdr.add_theme_constant_override("separation", 14)
	v.add_child(hdr)

	var bear := UIThemeHelper.make_framed_mascot(TEX_MASCOT, 86.0)
	hdr.add_child(bear)

	var title_v := VBoxContainer.new()
	title_v.add_theme_constant_override("separation", 2)
	hdr.add_child(title_v)

	var title := Label.new()
	title.text = "Clean Room Album"
	UIThemeHelper.apply_game_label_style(title, 42, Color.WHITE, Color("#194B9A"), 8, true)
	title_v.add_child(title)

	_summary_label = Label.new()
	_summary_label.text = "0 / 10 Rooms Unlocked"
	_summary_label.add_theme_font_size_override("font_size", 30)
	_summary_label.add_theme_color_override("font_color", Color("#546E7A"))
	title_v.add_child(_summary_label)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.scroll_deadzone = 14
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)

	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 16)
	_grid.add_theme_constant_override("v_separation", 16)
	scroll.add_child(_grid)

	var close_btn := UIThemeHelper.make_popup_button("Close", UIThemeHelper.TEX_BTN_BLUE_RECT, Color("#0E3C75"), 32)
	close_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx(&"click")
		UIMotion.dismiss(self, _card)
	)
	v.add_child(close_btn)

	# Full-screen Polaroid viewer khi bấm vào 1 phòng đã mở khóa
	_viewer_overlay = Control.new()
	_viewer_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_viewer_overlay.visible = false
	add_child(_viewer_overlay)

	var vbg := ColorRect.new()
	vbg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vbg.color = Color(0.03, 0.04, 0.08, 0.90)
	_viewer_overlay.add_child(vbg)

	var pcard := PanelContainer.new()
	_viewer_card = pcard
	pcard.set_anchors_preset(Control.PRESET_CENTER)
	pcard.offset_left = -430.0
	pcard.offset_right = 430.0
	pcard.offset_top = -620.0
	pcard.offset_bottom = 620.0
	pcard.add_theme_stylebox_override("panel", UIThemeHelper.make_popup_panel_style(76, 84))
	_viewer_overlay.add_child(pcard)

	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 14)
	pcard.add_child(pv)

	_viewer_photo = TextureRect.new()
	_viewer_photo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_viewer_photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_viewer_photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pv.add_child(_viewer_photo)

	_viewer_title = Label.new()
	_viewer_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UIThemeHelper.apply_game_label_style(_viewer_title, 40, Color.WHITE, Color("#194B9A"), 8, true)
	pv.add_child(_viewer_title)

	_viewer_meta = Label.new()
	_viewer_meta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_viewer_meta.add_theme_font_size_override("font_size", 30)
	_viewer_meta.add_theme_color_override("font_color", Color("#455A64"))
	pv.add_child(_viewer_meta)

	var close_viewer := UIThemeHelper.make_popup_button("Back to Album", UIThemeHelper.TEX_BTN_BLUE_RECT, Color("#0E3C75"), 30)
	close_viewer.pressed.connect(func() -> void:
		AudioManager.play_sfx(&"click")
		UIMotion.dismiss(_viewer_overlay, _viewer_card)
	)
	pv.add_child(close_viewer)


func open_album() -> void:
	_viewer_overlay.visible = false
	_rebuild_grid()
	visible = true
	UIMotion.enter(_card)


func _rebuild_grid() -> void:
	for ch in _grid.get_children():
		ch.queue_free()

	var rooms := EndlessLevelProvider.catalog.room_blueprints
	var unlocked_cnt := 0
	for bp in rooms:
		var rec := GameState.get_room_album_entry(bp.id)
		var is_unlocked := not rec.is_empty() and int(rec.get("clears", 0)) > 0
		if is_unlocked:
			unlocked_cnt += 1
		_grid.add_child(_make_polaroid_card(bp, rec, is_unlocked))

	_summary_label.text = "%d / %d Clean Rooms Collected  •  Best Streak: %d" % [
		unlocked_cnt, rooms.size(), GameState.best_win_streak
	]


func _make_polaroid_card(bp: RoomBlueprint, rec: Dictionary, is_unlocked: bool) -> PanelContainer:
	var clears := int(rec.get("clears", 0))
	var medal_col := Color("#90A4AE")
	var medal_txt := "LOCKED"
	var medal_tex: Texture2D = null
	if clears >= 5:
		medal_col = Color("#FFB300")
		medal_txt = "GOLD"
		medal_tex = UIThemeHelper.TEX_MEDAL_GOLD
	elif clears >= 3:
		medal_col = Color("#78909C")
		medal_txt = "SILVER"
		# Ignore the disconnected white strip below the silver medal.
		var silver := AtlasTexture.new()
		silver.atlas = UIThemeHelper.TEX_MEDAL_SILVER
		silver.region = Rect2(0, 0, silver.atlas.get_width(), 235)
		medal_tex = silver
	elif clears >= 1:
		medal_col = Color("#CD7F32")
		medal_txt = "BRONZE"
		medal_tex = UIThemeHelper.TEX_MEDAL_BRONZE

	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(0.0, 390.0)
	var border := medal_col if is_unlocked else Color("#CFD8DC")
	card.add_theme_stylebox_override("panel", _make_style(Color("#FFFFFF"), border, 4, 20))

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	card.add_child(v)

	var frame := Control.new()
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.custom_minimum_size = Vector2(0.0, 260.0)
	frame.clip_contents = true
	v.add_child(frame)

	var tex := TextureRect.new()
	tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tex.texture = bp.background_texture
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tex.modulate = Color.WHITE if is_unlocked else Color(0.18, 0.20, 0.28, 0.92)
	frame.add_child(tex)

	if is_unlocked and medal_tex != null:
		var medal_ic := TextureRect.new()
		medal_ic.material = UIThemeHelper.icon_filter
		medal_ic.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		medal_ic.offset_left = -94.0
		medal_ic.offset_right = -6.0
		medal_ic.offset_top = 6.0
		medal_ic.offset_bottom = 94.0
		medal_ic.texture = medal_tex
		medal_ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		medal_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		frame.add_child(medal_ic)
	else:
		var lock_v := VBoxContainer.new()
		lock_v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		lock_v.alignment = BoxContainer.ALIGNMENT_CENTER
		lock_v.add_theme_constant_override("separation", 8)
		frame.add_child(lock_v)

		var lock_ic := TextureRect.new()
		lock_ic.texture = UIThemeHelper.TEX_ICON_LOCK
		lock_ic.custom_minimum_size = Vector2(82.0, 82.0)
		lock_ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		lock_ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		lock_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		lock_v.add_child(lock_ic)

		var lock_lbl := Label.new()
		lock_lbl.text = "Clear to Unlock!"
		lock_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lock_lbl.add_theme_font_size_override("font_size", 30)
		lock_lbl.add_theme_color_override("font_color", Color("#ECEFF1"))
		lock_lbl.add_theme_color_override("font_outline_color", Color("#111622"))
		lock_lbl.add_theme_constant_override("outline_size", 5)
		lock_v.add_child(lock_lbl)

	var name_lbl := Label.new()
	name_lbl.text = bp.display_name
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.add_theme_font_size_override("font_size", 30)
	name_lbl.add_theme_color_override("font_color", Color("#1D3557"))
	v.add_child(name_lbl)

	var meta_lbl := Label.new()
	if is_unlocked:
		var best_sec := int(round(float(rec.get("best_time_sec", 0.0))))
		meta_lbl.text = "Tidied %dx  •  Best %02d:%02d" % [clears, best_sec / 60, best_sec % 60]
	else:
		meta_lbl.text = "Not tidied yet"
	meta_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	meta_lbl.add_theme_font_size_override("font_size", 24)
	meta_lbl.add_theme_color_override("font_color", Color("#607D8B"))
	v.add_child(meta_lbl)

	if is_unlocked:
		var view_btn := UIMotion.TouchButton.new()
		view_btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		view_btn.flat = true
		view_btn.pressed.connect(func() -> void:
			AudioManager.play_sfx(&"click")
			_open_viewer(bp, rec, medal_txt)
		)
		frame.add_child(view_btn)

	return card


func _open_viewer(bp: RoomBlueprint, rec: Dictionary, medal_txt: String) -> void:
	_viewer_photo.texture = bp.background_texture
	_viewer_title.text = "%s (%s)" % [bp.display_name, medal_txt]
	var clears := int(rec.get("clears", 1))
	var best_sec := int(round(float(rec.get("best_time_sec", 0.0))))
	_viewer_meta.text = "Clean Room Memory  •  Tidied %d times  •  Best %02d:%02d" % [
		clears, best_sec / 60, best_sec % 60
	]
	_viewer_overlay.visible = true
	UIMotion.enter(_viewer_card)


static func _make_style(fill_col: Color, border_col: Color, bw: int, radius: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill_col
	sb.border_color = border_col
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb
