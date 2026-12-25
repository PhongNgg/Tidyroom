class_name RoomItem
extends Node2D
## Đại diện trực quan cho 1 vật phẩm trong phòng chơi.
## - Khi ItemDef.texture != null: tự động hiển thị Sprite2D + pixel-accurate BitMap hit-test.
## - Khi chưa có PNG thật: tự vẽ hình 2.5D stylized rõ hình dáng để test trọn vẹn gameplay ngay.

const HIGHLIGHT_SHADER := preload("res://shaders/outline_highlight.gdshader")

var placed_data: PlacedItemData
var item_def: ItemDef
var is_occluded: bool = false
var burial_depth: int = 0
var is_blocking_lower: bool = false
var is_collected: bool = false

const SoftDrape := preload("res://scenes/gameplay/soft_drape.gd")

static var _shared_depth_mats: Array[ShaderMaterial] = []

var _sprite: Node2D
var _shadow_sprite: Node2D
var _drape: SoftDrape
var _unique_mat: ShaderMaterial = null
var _blocked_badge: BlockedBadge
var _hint_active: bool = false
var _hint_time: float = 0.0
var _flash_amount: float = 0.0
var _cur_dim: float = 1.0
var _cur_desat: float = 0.0
var _base_pos: Vector2 = Vector2.ZERO
var _base_scale: Vector2 = Vector2.ONE
var _occ_tween: Tween = null


static func _get_shared_material(depth: int) -> ShaderMaterial:
	if HIGHLIGHT_SHADER == null:
		return null
	if _shared_depth_mats.is_empty():
		var presets := [
			[1.0, 0.0],
			[0.70, 0.26],
			[0.56, 0.38],
		]
		for preset in presets:
			var mat := ShaderMaterial.new()
			mat.shader = HIGHLIGHT_SHADER
			mat.set_shader_parameter("highlight_strength", 0.0)
			mat.set_shader_parameter("dim_factor", preset[0])
			mat.set_shader_parameter("desaturate", preset[1])
			_shared_depth_mats.append(mat)
	return _shared_depth_mats[clampi(depth, 0, _shared_depth_mats.size() - 1)]


func _ensure_unique_material() -> ShaderMaterial:
	if _sprite == null or HIGHLIGHT_SHADER == null:
		return null
	if _unique_mat == null:
		_unique_mat = ShaderMaterial.new()
		_unique_mat.shader = HIGHLIGHT_SHADER
	_unique_mat.set_shader_parameter("dim_factor", _cur_dim)
	_unique_mat.set_shader_parameter("desaturate", _cur_desat)
	if _sprite.material != _unique_mat:
		_sprite.material = _unique_mat
	return _unique_mat


func _maybe_restore_shared_material() -> void:
	if _sprite == null or HIGHLIGHT_SHADER == null:
		return
	var tween_running := _occ_tween != null and _occ_tween.is_valid() and _occ_tween.is_running()
	if _hint_active or _flash_amount > 0.0 or tween_running:
		if _unique_mat != null and not _hint_active and _flash_amount <= 0.0:
			_unique_mat.set_shader_parameter("highlight_strength", 0.0)
		return
	var shared := _get_shared_material(burial_depth)
	if shared != null:
		_sprite.material = shared


func _ready() -> void:
	set_process(false)


func setup(data: PlacedItemData, def: ItemDef, draw_rank: int = 0) -> void:
	placed_data = data
	item_def = def
	position = data.position
	_base_pos = data.position
	rotation_degrees = data.rotation_deg
	scale = data.scale
	_base_scale = data.scale
	# Dùng rank nén 0..N-1 thay cho z_order thô để tuyệt đối không vượt giới hạn ±4096 của Godot!
	z_index = clampi(draw_rank, 0, 3400)

	if item_def != null and item_def.texture != null:
		if SoftDrape.FLEX.has(item_def.category_id):
			_drape = SoftDrape.new()
			_drape.setup(item_def, rotation)
			_sprite = _drape
			_shadow_sprite = _drape.shadow
		else:
			var body := Sprite2D.new()
			body.texture = item_def.texture
			body.scale = item_def.get_sprite_scale()
			_sprite = body
			_shadow_sprite = body.duplicate() as Sprite2D
		_shadow_sprite.position = Vector2(5.0, 8.0).rotated(-rotation)
		_shadow_sprite.modulate = Color(0.05, 0.03, 0.08, 0.28)
		var shared_base := _get_shared_material(0)
		if shared_base != null:
			_shadow_sprite.material = shared_base
			_sprite.material = shared_base
		add_child(_shadow_sprite)
		add_child(_sprite)

	set_process(false)
	queue_redraw()


## Ổ khóa 64 px trên HUD, chỉ chiếu vị trí gốc của vật qua camera.
class BlockedBadge extends Node2D:
	const FACE := Color("#ED5056")
	const FADE_TIME := 0.14
	var target: RoomItem
	var remaining := 0.0

	func replay(item: RoomItem) -> void:
		target = item
		remaining = 0.42
		_process(0.0)

	func _process(delta: float) -> void:
		remaining -= delta
		if remaining <= 0.0 or not is_instance_valid(target) or not target.is_occluded or target.is_collected:
			queue_free()
			return
		position = target.get_parent().get_global_transform_with_canvas() * target._base_pos
		modulate.a = minf(1.0, remaining / FADE_TIME)

	func _draw() -> void:
		draw_circle(Vector2(0, 3), 33, Color("#4C182B66"), true, -1, true)
		draw_circle(Vector2.ZERO, 32, Color.WHITE, true, -1, true)
		draw_circle(Vector2.ZERO, 28, Color("#BE3546"), true, -1, true)
		draw_circle(Vector2(0, -1.5), 26.5, FACE, true, -1, true)
		draw_arc(Vector2(0, -7), 9, PI, TAU, 24, Color.WHITE, 5, true)
		for x in [-9, 9]:
			draw_line(Vector2(x, -7), Vector2(x, 0), Color.WHITE, 5, true)
		var body := StyleBoxFlat.new()
		body.bg_color = Color.WHITE
		body.set_corner_radius_all(4)
		draw_style_box(body, Rect2(-15, -4, 30, 20))
		draw_circle(Vector2(0, 4), 3.5, FACE, true, -1, true)
		draw_line(Vector2(0, 5), Vector2(0, 11), FACE, 4, true)


func _process(delta: float) -> void:
	var needs_redraw := false
	if _hint_active:
		_hint_time += delta
		var pulse := 1.0 + 0.08 * sin(_hint_time * 6.5)
		scale = _base_scale * pulse
		var mat := _ensure_unique_material()
		if mat != null:
			mat.set_shader_parameter("highlight_color", Color(1.0, 0.92, 0.35, 1.0))
			mat.set_shader_parameter("highlight_strength", 0.95)
		needs_redraw = true
	if _flash_amount > 0.0:
		_flash_amount = maxf(0.0, _flash_amount - delta * 2.1)
		if not _hint_active:
			var mat := _ensure_unique_material()
			if mat != null:
				mat.set_shader_parameter("highlight_color", Color(1.0, 0.90, 0.35, 1.0))
				mat.set_shader_parameter("highlight_strength", _flash_amount)
		needs_redraw = true
	if not _hint_active and _flash_amount <= 0.0:
		_maybe_restore_shared_material()
		set_process(false)
	if needs_redraw and _sprite == null:
		queue_redraw()


func sync_graph(graph: OcclusionGraph, animate: bool, room: RoomBlueprint) -> void:
	var id := placed_data.instance_id
	if not graph.is_active(id):
		return
	if _drape != null:
		_drape.update_supports(graph, placed_data, animate, room)
	var depth := graph.get_burial_depth(id)
	var blocking := graph.is_blocking_any(id)
	if animate and depth == burial_depth and blocking == is_blocking_lower:
		return
	set_occlusion_state(depth, blocking, animate)


func move_drape_to_icon(icon: TextureRect) -> void:
	if _drape == null:
		return
	icon.texture = null
	_drape.reparent(icon, false)
	_drape.position = icon.size * 0.5
	_drape.scale = icon.size / item_def.get_effective_size()
	_drape.material = null
	_drape.lift()


func set_occlusion_state(depth: int, blocking_lower: bool, animate: bool = false) -> void:
	## Thể hiện rõ rệt chiều sâu Trên / Dưới chuẩn Tidy Room!:
	## - Tự do (depth == 0): sáng rực 100%, màu gốc tươi; nếu đang đè vật khác thì đổ bóng sâu & đậm xuống vật dưới.
	## - Bị đè (depth >= 1): tối & giảm bão hòa rõ rệt theo độ sâu, bóng nằm sát mặt sàn.
	## - Khi vừa được mở khóa (từ bị đè -> tự do): sáng bừng + nảy nâng nhẹ (pop-lift).
	var was_occluded := is_occluded
	burial_depth = maxi(0, depth)
	is_occluded = burial_depth > 0
	is_blocking_lower = blocking_lower

	var target_dim := 1.0
	var target_desat := 0.0
	if burial_depth == 1:
		target_dim = 0.70
		target_desat = 0.26
	elif burial_depth >= 2:
		target_dim = 0.56
		target_desat = 0.38

	# Đổ bóng theo độ cao tầng (Elevation Contact Shadow)
	var shadow_pos := Vector2(5.0, 7.5)
	var shadow_alpha := 0.26
	if is_occluded:
		shadow_pos = Vector2(2.5, 4.0)
		shadow_alpha = 0.16
	elif is_blocking_lower:
		shadow_pos = Vector2(8.0, 12.0)
		shadow_alpha = 0.44
	shadow_pos = shadow_pos.rotated(-rotation)
	var shadow_col := Color(0.05, 0.03, 0.09, shadow_alpha)

	var use_shader := _sprite != null and HIGHLIGHT_SHADER != null
	var target_mod := Color.WHITE if use_shader else (Color(target_dim * 0.95, target_dim * 0.96, target_dim, 1.0) if is_occluded else Color.WHITE)

	if _occ_tween != null and _occ_tween.is_valid():
		_occ_tween.kill()
		_occ_tween = null

	if animate and is_inside_tree():
		_occ_tween = create_tween().set_parallel(true)
		if use_shader:
			var depth_changed := not is_equal_approx(_cur_dim, target_dim) or not is_equal_approx(_cur_desat, target_desat)
			if depth_changed:
				_ensure_unique_material()
				var from_dim := _cur_dim
				var from_desat := _cur_desat
				_occ_tween.tween_method(
					func(t: float) -> void:
						_apply_depth_shader(lerpf(from_dim, target_dim, t), lerpf(from_desat, target_desat, t)),
					0.0,
					1.0,
					0.20
				).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			else:
				_maybe_restore_shared_material()
		else:
			_occ_tween.tween_property(self, "modulate", target_mod, 0.20)
		if _shadow_sprite != null:
			_occ_tween.tween_method(_set_shadow_offset, _shadow_sprite.position, shadow_pos, 0.20)
			_occ_tween.tween_property(_shadow_sprite, "modulate", shadow_col, 0.20)
		if use_shader:
			_occ_tween.finished.connect(func() -> void:
				_occ_tween = null
				_cur_dim = target_dim
				_cur_desat = target_desat
				_maybe_restore_shared_material()
			)
		# Hiệu ứng Pop-Lift khi vật vừa được mở khóa!
		if was_occluded and not is_occluded and not is_collected:
			if _drape != null:
				_drape.bounce()
			var pop_tw := create_tween()
			pop_tw.tween_property(self, "scale", _base_scale * 1.07, 0.09).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			pop_tw.tween_property(self, "scale", _base_scale, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		_cur_dim = target_dim
		_cur_desat = target_desat
		if use_shader:
			if _hint_active or _flash_amount > 0.0:
				_apply_depth_shader(target_dim, target_desat)
			else:
				_sprite.material = _get_shared_material(burial_depth)
		modulate = target_mod
		if _shadow_sprite != null:
			_set_shadow_offset(shadow_pos)
			_shadow_sprite.modulate = shadow_col


func _set_shadow_offset(offset: Vector2) -> void:
	if _drape != null and not is_collected:
		_drape.set_projection(offset)
	else:
		_shadow_sprite.position = offset


func _apply_depth_shader(dim: float, desat: float) -> void:
	_cur_dim = dim
	_cur_desat = desat
	if _unique_mat != null:
		_unique_mat.set_shader_parameter("dim_factor", dim)
		_unique_mat.set_shader_parameter("desaturate", desat)


func contains_world_point(world_pos: Vector2) -> bool:
	if is_collected or item_def == null:
		return false
	var local_pos := to_local(world_pos)
	if _drape != null:
		if _drape.hits_cord(local_pos):
			return true
		local_pos = _drape.to_rest(local_pos)
	var half := item_def.get_half_extents()
	if absf(local_pos.x) > half.x or absf(local_pos.y) > half.y:
		return false

	# Hit-test chính xác từng pixel qua BitMap alpha (đã quy đổi ngược _sprite.scale)!
	var bm := item_def.get_hit_bitmap()
	if bm != null and item_def.texture != null:
		var sp_scale := item_def.get_sprite_scale()
		var unscaled_pos := Vector2(local_pos.x / sp_scale.x, local_pos.y / sp_scale.y)
		var tex_size := item_def.texture.get_size()
		var px := Vector2i(int(unscaled_pos.x + tex_size.x * 0.5), int(unscaled_pos.y + tex_size.y * 0.5))
		if px.x < 0 or px.y < 0 or px.x >= bm.get_size().x or px.y >= bm.get_size().y:
			return false
		return bm.get_bitv(px)
	return true


func play_blocked_feedback(fx_layer: Control) -> void:
	if not is_instance_valid(_blocked_badge) or _blocked_badge.is_queued_for_deletion():
		_blocked_badge = BlockedBadge.new()
		fx_layer.add_child(_blocked_badge)
	_blocked_badge.replay(self)

	var tw := create_tween()
	tw.tween_property(self, "position:x", _base_pos.x - 9.0, 0.045)
	tw.tween_property(self, "position:x", _base_pos.x + 9.0, 0.06)
	tw.tween_property(self, "position:x", _base_pos.x - 5.0, 0.05)
	tw.tween_property(self, "position:x", _base_pos.x, 0.05)


func play_blocker_flash() -> void:
	## Nháy viền vàng nổi bật + nảy nhẹ các vật đang đè lên trên để người chơi biết ngay phải nhấc vật nào trước.
	if _drape != null:
		_drape.bounce()
	_flash_amount = 1.0
	_ensure_unique_material()
	set_process(true)
	var tw := create_tween()
	tw.tween_property(self, "scale", _base_scale * 1.10, 0.10).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "scale", _base_scale, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func set_hint_active(active: bool) -> void:
	if active == _hint_active:
		return
	_hint_active = active
	_hint_time = 0.0
	if active:
		_ensure_unique_material()
		set_process(true)
	else:
		scale = _base_scale
		if _flash_amount <= 0.0:
			_maybe_restore_shared_material()
			set_process(false)
	queue_redraw()


func _draw() -> void:
	if item_def == null or _sprite != null:
		return
	var sz := item_def.size_px
	var half := sz * 0.5
	var base := item_def.base_color
	var detail := item_def.detail_color
	var outline := item_def.accent_color
	if _flash_amount > 0.01:
		base = base.lerp(Color(1.0, 0.96, 0.72), _flash_amount * 0.65)
	if _hint_active:
		var pulse := 0.5 + 0.5 * sin(_hint_time * 6.5)
		draw_circle(Vector2.ZERO, maxf(half.x, half.y) * 0.95, Color(1.0, 0.92, 0.30, 0.25 + 0.22 * pulse))

	# Đổ bóng mềm 2.5D xuống sàn/vật bên dưới
	draw_set_transform(Vector2(5.0, 8.0), 0.0, Vector2.ONE)
	_draw_shape_silhouette(sz, Color(0.05, 0.03, 0.08, 0.26), Color.TRANSPARENT, Color.TRANSPARENT, false)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Vẽ thân vật phẩm + viền crisp
	_draw_shape_silhouette(sz, base, detail, outline, true)

	# Nhãn ngắn tinh tế trên placeholder để người chơi phân biệt tức thì khi chưa có PNG thật
	var font := ThemeDB.fallback_font
	if font != null:
		var short_txt := item_def.display_label
		if short_txt.length() > 10:
			short_txt = short_txt.split(" ")[0]
		var font_sz := 14
		var text_size := font.get_string_size(short_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, font_sz)
		var text_pos := Vector2(-text_size.x * 0.5, text_size.y * 0.28)
		draw_string_outline(font, text_pos, short_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, font_sz, 4, Color(0.12, 0.08, 0.06, 0.85))
		draw_string(font, text_pos, short_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, font_sz, Color.WHITE)


func _draw_shape_silhouette(sz: Vector2, base: Color, detail: Color, outline: Color, with_details: bool) -> void:
	var half := sz * 0.5
	match item_def.shape_kind:
		ItemDef.PlaceholderShape.BOTTLE:
			var body := Rect2(Vector2(-half.x * 0.75, -half.y * 0.35), Vector2(sz.x * 0.75, sz.y * 0.82))
			var neck := Rect2(Vector2(-half.x * 0.32, -half.y * 0.92), Vector2(sz.x * 0.32, sz.y * 0.62))
			draw_rect(body, base, true)
			draw_rect(neck, base, true)
			if with_details:
				draw_rect(Rect2(Vector2(-half.x * 0.36, -half.y * 0.96), Vector2(sz.x * 0.36, sz.y * 0.14)), detail, true)
				draw_rect(Rect2(Vector2(-half.x * 0.68, -half.y * 0.05), Vector2(sz.x * 0.68, sz.y * 0.34)), detail, true)
				draw_rect(body, outline, false, 3.0)
				draw_rect(neck, outline, false, 2.5)
		ItemDef.PlaceholderShape.BURGER:
			draw_circle(Vector2(0, -half.y * 0.15), half.x * 0.88, base)
			draw_rect(Rect2(Vector2(-half.x * 0.88, -half.y * 0.10), Vector2(sz.x * 0.88, sz.y * 0.45)), base, true)
			if with_details:
				draw_rect(Rect2(Vector2(-half.x * 0.92, -half.y * 0.04), Vector2(sz.x * 0.92, sz.y * 0.14)), Color("#66BB6A"), true)
				draw_rect(Rect2(Vector2(-half.x * 0.90, half.y * 0.10), Vector2(sz.x * 0.90, sz.y * 0.14)), Color("#5D4037"), true)
				draw_arc(Vector2(0, -half.y * 0.15), half.x * 0.88, PI, TAU, 24, outline, 3.0)
		ItemDef.PlaceholderShape.RING_BASKET:
			draw_circle(Vector2.ZERO, minf(half.x, half.y) * 0.92, base)
			if with_details:
				draw_circle(Vector2.ZERO, minf(half.x, half.y) * 0.58, detail)
				draw_circle(Vector2.ZERO, minf(half.x, half.y) * 0.25, base)
				draw_arc(Vector2.ZERO, minf(half.x, half.y) * 0.92, 0.0, TAU, 28, outline, 3.5)
		ItemDef.PlaceholderShape.MUG_CUP:
			var cup := Rect2(Vector2(-half.x * 0.72, -half.y * 0.72), Vector2(sz.x * 0.72, sz.y * 0.78))
			draw_rect(cup, base, true)
			if with_details:
				draw_arc(Vector2(half.x * 0.42, 0.0), half.x * 0.34, -PI * 0.5, PI * 0.5, 16, base, 7.0)
				draw_rect(Rect2(Vector2(-half.x * 0.62, -half.y * 0.62), Vector2(sz.x * 0.62, sz.y * 0.16)), detail, true)
				draw_rect(cup, outline, false, 3.0)
		ItemDef.PlaceholderShape.LAPTOP_CANOPY, ItemDef.PlaceholderShape.BAG_PILLOW:
			var r := Rect2(-half * 0.92, sz * 0.92)
			draw_rect(r, base, true)
			if with_details:
				draw_rect(Rect2(-half * 0.76, sz * Vector2(0.76, 0.42)), detail, true)
				draw_rect(r, outline, false, 3.5)
		ItemDef.PlaceholderShape.PLUSH_ROUND:
			var rad := minf(half.x, half.y) * 0.78
			draw_circle(Vector2(-rad * 0.68, -rad * 0.72), rad * 0.36, base)
			draw_circle(Vector2(rad * 0.68, -rad * 0.72), rad * 0.36, base)
			draw_circle(Vector2.ZERO, rad, base)
			if with_details:
				draw_circle(Vector2(0, rad * 0.18), rad * 0.45, detail)
				draw_circle(Vector2(-rad * 0.3, -rad * 0.12), 4.5, Color(0.12, 0.1, 0.1))
				draw_circle(Vector2(rad * 0.3, -rad * 0.12), 4.5, Color(0.12, 0.1, 0.1))
				draw_arc(Vector2.ZERO, rad, 0.0, TAU, 28, outline, 3.0)
		ItemDef.PlaceholderShape.LONG_TOOL, ItemDef.PlaceholderShape.GLASSES:
			var bar := Rect2(Vector2(-half.x * 0.92, -half.y * 0.55), Vector2(sz.x * 0.92, sz.y * 0.55))
			draw_rect(bar, base, true)
			if with_details:
				draw_rect(Rect2(Vector2(-half.x * 0.92, -half.y * 0.55), Vector2(sz.x * 0.34, sz.y * 0.55)), detail, true)
				draw_rect(bar, outline, false, 3.0)
		ItemDef.PlaceholderShape.BALL_SPHERE:
			var br := minf(half.x, half.y) * 0.90
			draw_circle(Vector2.ZERO, br, base)
			if with_details:
				draw_circle(Vector2(-br * 0.28, -br * 0.32), br * 0.18, detail)
				draw_circle(Vector2(br * 0.15, -br * 0.20), br * 0.10, outline)
				draw_circle(Vector2(br * 0.32, 0.02), br * 0.10, outline)
				draw_arc(Vector2.ZERO, br, 0.0, TAU, 28, outline, 3.5)
		_: # BOX_CARTON, BOOK_FLAT
			var box := Rect2(-half * 0.88, sz * 0.88)
			draw_rect(box, base, true)
			if with_details:
				draw_rect(Rect2(Vector2(-half.x * 0.88, -half.y * 0.88), Vector2(sz.x * 0.88, sz.y * 0.24)), detail, true)
				draw_rect(box, outline, false, 3.0)
