class_name RoomWorld
extends Node2D
## Không gian căn phòng 45° oblique chứa nền phòng, nội thất tĩnh, toàn bộ RoomItem,
## RoomCamera (Pan/Zoom) và hiệu ứng quét sáng khi thắng (ALL CLEAR!).

signal item_picked(instance_id: int)

var camera: RoomCamera
var items_container: Node2D
var room_items: Dictionary = {} # instance_id -> RoomItem
var _blueprint: RoomBlueprint = null
var _backdrop_rect: ColorRect = null
var _bg_sprite: Sprite2D = null
var _pending_background := ""
var _sheen_rect: ColorRect = null
var _sheen_mat: ShaderMaterial = null
var _occlusion_ref: OcclusionGraph = null


func _ready() -> void:
	_backdrop_rect = ColorRect.new()
	_backdrop_rect.size = Vector2(4400.0, 4400.0)
	_backdrop_rect.position = Vector2(-2200.0, -2200.0)
	_backdrop_rect.color = Color("#FCEEE2")
	_backdrop_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop_rect.z_index = -200
	add_child(_backdrop_rect)

	camera = RoomCamera.new()
	camera.name = "RoomCamera"
	camera.enabled = true
	add_child(camera)
	camera.tap_detected.connect(_on_camera_tap)

	items_container = Node2D.new()
	items_container.name = "ItemsContainer"
	add_child(items_container)

	# Lớp quét ánh sáng chiến thắng (Room Sheen Shader) phủ trọn không gian phòng rộng 2000x2140
	_sheen_rect = ColorRect.new()
	_sheen_rect.size = Vector2(2300.0, 2450.0)
	_sheen_rect.position = Vector2(-1150.0, -880.0)
	_sheen_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheen_rect.z_index = 3900
	_sheen_rect.visible = false
	var shader := load("res://shaders/room_sheen.gdshader") as Shader
	if shader != null:
		_sheen_mat = ShaderMaterial.new()
		_sheen_mat.shader = shader
		_sheen_rect.material = _sheen_mat
	add_child(_sheen_rect)


# Overlap decoding with level generation or the victory animation. Only one
# request is kept, and the sprite owns the texture once the room is visible.
func prepare_background(room: RoomBlueprint) -> void:
	if room.background_path.is_empty() or not _pending_background.is_empty():
		return
	if ResourceLoader.load_threaded_request(room.background_path) == OK:
		_pending_background = room.background_path


func _take_background(room: RoomBlueprint) -> Texture2D:
	if not _pending_background.is_empty():
		var path := _pending_background
		_pending_background = ""
		var image := ResourceLoader.load_threaded_get(path) as Texture2D
		if path == room.background_path and image != null:
			return image
	return room.load_background()


func _exit_tree() -> void:
	if not _pending_background.is_empty():
		ResourceLoader.load_threaded_get(_pending_background)
		_pending_background = ""


func load_room(
	level_data: LevelData,
	blueprint: RoomBlueprint,
	catalog: ContentCatalog,
	graph: OcclusionGraph,
	active_filter: Dictionary = {}
) -> void:
	clear_room()
	_blueprint = blueprint
	_occlusion_ref = graph

	var bg_world_rect := Rect2()
	var background := _take_background(blueprint)
	_backdrop_rect.color = blueprint.wall_color
	if background != null:
		_bg_sprite = Sprite2D.new()
		_bg_sprite.texture = background
		_bg_sprite.position = Vector2(0.0, 63.4)
		var tex_sz := background.get_size()
		var tex_w := maxf(1.0, tex_sz.x)
		var bg_scale := 2000.0 / tex_w
		_bg_sprite.scale = Vector2(bg_scale, bg_scale)
		_bg_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		var bg_shader := load("res://shaders/room_backdrop_sharp.gdshader") as Shader
		if bg_shader != null:
			var bg_mat := ShaderMaterial.new()
			bg_mat.shader = bg_shader
			_bg_sprite.material = bg_mat
		_bg_sprite.z_index = -100
		add_child(_bg_sprite)
		var scaled_sz := tex_sz * bg_scale
		bg_world_rect = Rect2(_bg_sprite.position - scaled_sz * 0.5, scaled_sz)

	var play_area := Rect2()

	# Sắp xếp toàn bộ vật phẩm theo z_order tăng dần để gán draw_rank nén (0..N-1 << 4096)
	var ordered_items: Array[PlacedItemData] = level_data.placed_items.duplicate()
	ordered_items.sort_custom(func(a: PlacedItemData, b: PlacedItemData) -> bool:
		if a.z_order != b.z_order:
			return a.z_order < b.z_order
		return a.instance_id < b.instance_id
	)

	var use_filter := not active_filter.is_empty()
	var draw_rank := 0
	for pi in ordered_items:
		if use_filter and not active_filter.has(pi.instance_id):
			continue
		var idef := catalog.get_item(pi.item_id)
		if idef == null:
			continue
		var pose := Transform2D(deg_to_rad(pi.rotation_deg), pi.scale, 0.0, pi.position)
		var bounds := pose * Rect2(-idef.get_half_extents(), idef.get_effective_size())
		play_area = play_area.merge(bounds) if play_area.has_area() else bounds
		var node := RoomItem.new()
		node.name = "Item_%d" % pi.instance_id
		items_container.add_child(node)
		node.setup(pi, idef, draw_rank)
		draw_rank += 1
		node.sync_graph(graph, false, blueprint)
		room_items[pi.instance_id] = node

		# Pop-in nhẹ theo tầng tạo cảm giác sống động khi vào màn
		var target_scale := node.scale
		node.scale = target_scale * 0.72
		var delay := float(pi.layer_index) * 0.035
		var tw := node.create_tween()
		tw.tween_interval(delay)
		tw.tween_property(node, "scale", target_scale, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	var banner := TutorialOverlayUI.BANNER_INSET if level_data.level_number <= 4 else 0.0
	camera.setup_bounds(blueprint.room_bounds, bg_world_rect, play_area.grow(20.0), banner)
	queue_redraw()


func respawn_item_from_undo(pi: PlacedItemData, idef: ItemDef, from_world_pos: Vector2, graph: OcclusionGraph) -> RoomItem:
	## Trả vật phẩm từ Holding Tray bay mượt trở lại đúng vị trí cũ trong phòng!
	if idef == null:
		return null
	var node := RoomItem.new()
	node.name = "Item_%d" % pi.instance_id
	items_container.add_child(node)
	node.setup(pi, idef, 0)
	room_items[pi.instance_id] = node
	_recompute_draw_ranks()
	sync_occlusion_visuals(graph)

	var dest_pos := pi.position
	var dest_scale := pi.scale
	node.position = from_world_pos
	node.scale = dest_scale * 0.48
	node.z_index = 3500
	var tw := node.create_tween().set_parallel(true)
	tw.tween_property(node, "position", dest_pos, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(node, "scale", dest_scale, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.chain().tween_callback(func() -> void:
		if is_instance_valid(node):
			_recompute_draw_ranks()
	)
	return node


func _recompute_draw_ranks() -> void:
	var active_nodes: Array[RoomItem] = []
	for iid in room_items.keys():
		var n: RoomItem = room_items[iid]
		if is_instance_valid(n) and not n.is_collected:
			active_nodes.append(n)
	active_nodes.sort_custom(func(a: RoomItem, b: RoomItem) -> bool:
		if a.placed_data.z_order != b.placed_data.z_order:
			return a.placed_data.z_order < b.placed_data.z_order
		return a.placed_data.instance_id < b.placed_data.instance_id
	)
	for i in range(active_nodes.size()):
		active_nodes[i].z_index = clampi(i, 0, 3400)


func sync_occlusion_visuals(graph: OcclusionGraph) -> void:
	for iid in room_items.keys():
		var n: RoomItem = room_items[iid]
		if is_instance_valid(n) and not n.is_collected:
			n.sync_graph(graph, true, _blueprint)


func focus_camera_on_world_pos(world_pos: Vector2) -> void:
	if camera != null and is_inside_tree():
		camera.reveal_hint(world_pos)


func clear_room() -> void:
	for iid in room_items.keys():
		var n: Node = room_items[iid]
		if is_instance_valid(n):
			n.queue_free()
	room_items.clear()
	if _bg_sprite != null and is_instance_valid(_bg_sprite):
		_bg_sprite.queue_free()
		_bg_sprite = null
	_sheen_rect.visible = false


func screen_to_world(screen_pos: Vector2) -> Vector2:
	return get_canvas_transform().affine_inverse() * screen_pos


func world_to_screen(world_pos: Vector2) -> Vector2:
	return get_canvas_transform() * world_pos


func get_room_item(instance_id: int) -> RoomItem:
	return room_items.get(instance_id, null)


func remove_room_item_ref(instance_id: int) -> void:
	room_items.erase(instance_id)


func clear_all_hints() -> void:
	for iid in room_items.keys():
		var item: RoomItem = room_items[iid]
		if is_instance_valid(item):
			item.set_hint_active(false)


func play_victory_sheen() -> void:
	if _sheen_mat == null:
		return
	_sheen_rect.visible = true
	_sheen_mat.set_shader_parameter("progress", -0.35)
	var tw := create_tween()
	tw.tween_method(
		func(v: float) -> void: _sheen_mat.set_shader_parameter("progress", v),
		-0.35,
		1.35,
		0.85
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func() -> void: _sheen_rect.visible = false)


func _on_camera_tap(world_pos: Vector2) -> void:
	# Resolve taps without sorting the full room on every touch.
	var hit: RoomItem = null
	for iid in room_items:
		var node: RoomItem = room_items[iid]
		if not is_instance_valid(node) or node.is_collected:
			continue
		if hit != null:
			if node.placed_data.z_order < hit.placed_data.z_order:
				continue
			if node.placed_data.z_order == hit.placed_data.z_order and iid < hit.placed_data.instance_id:
				continue
		if node.contains_world_point(world_pos):
			hit = node
	if hit != null:
		item_picked.emit(hit.placed_data.instance_id)


func _draw() -> void:
	if _blueprint == null or _bg_sprite != null:
		return
	var b := _blueprint.room_bounds

	# Tường phía trên góc nhìn 45° cutaway
	draw_rect(Rect2(b.position - Vector2(200, 260), b.size + Vector2(400, 420)), _blueprint.wall_color.darkened(0.25), true)

	# 2 mảng tường chéo tạo góc phòng isometric 45°
	var left_wall := PackedVector2Array([
		Vector2(-520, -240),
		Vector2(0, -470),
		Vector2(0, -370),
		Vector2(-460, -170),
	])
	var right_wall := PackedVector2Array([
		Vector2(0, -470),
		Vector2(520, -240),
		Vector2(460, -170),
		Vector2(0, -370),
	])
	draw_colored_polygon(left_wall, _blueprint.wall_color)
	draw_colored_polygon(right_wall, _blueprint.wall_color.darkened(0.10))

	# Sàn phòng chính (Spawn Zone 0)
	if not _blueprint.spawn_zones.is_empty():
		var floor_poly: PackedVector2Array = _blueprint.spawn_zones[0]
		draw_colored_polygon(floor_poly, _blueprint.floor_color)
		# Đường kẻ gạch/gỗ chéo nhẹ tạo cảm giác 45° oblique
		for k in range(-6, 7):
			var p1 := Vector2(-420.0, float(k) * 75.0)
			var p2 := Vector2(420.0, float(k) * 75.0 - 180.0)
			draw_line(p1, p2, _blueprint.floor_color.darkened(0.12), 2.0)
		var border := PackedVector2Array(floor_poly)
		border.append(floor_poly[0])
		draw_polyline(border, _blueprint.accent_color, 8.0)

	# Quầy / Bàn góc phải (Spawn Zone 1)
	if _blueprint.spawn_zones.size() > 1:
		var counter_poly: PackedVector2Array = _blueprint.spawn_zones[1]
		draw_colored_polygon(counter_poly, _blueprint.accent_color.lightened(0.25))
		var cb := PackedVector2Array(counter_poly)
		cb.append(counter_poly[0])
		draw_polyline(cb, _blueprint.accent_color.darkened(0.25), 5.0)

	# Đồ nội thất tĩnh trang trí ở góc tường
	for r in _blueprint.static_furniture_rects:
		draw_rect(r, _blueprint.accent_color, true)
		draw_rect(r.grow(-8.0), _blueprint.accent_color.lightened(0.18), true)
