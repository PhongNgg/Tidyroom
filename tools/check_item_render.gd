extends SceneTree
## Run on the actual renderer: godot --script tools/check_item_render.gd
## Compare isolated item silhouettes against the base texture at phone resolution.

const COLUMNS := 16
const CELL := 192


func _initialize() -> void:
	_run.call_deferred()


func _render(view: SubViewport) -> Image:
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	return view.get_texture().get_image()


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("This test requires a rendering device.")
		quit(2)
		return
	var catalog := ContentCatalog.new()
	catalog.build_default_catalog()
	var view := SubViewport.new()
	view.world_2d = World2D.new()
	view.disable_3d = true
	view.transparent_bg = true
	view.size = Vector2i(COLUMNS, ceili(float(catalog.items.size()) / COLUMNS)) * CELL
	view.canvas_item_default_texture_filter = root.canvas_item_default_texture_filter
	root.add_child(view)
	var samples := Node2D.new()
	view.add_child(samples)
	var originals := Node2D.new()
	originals.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	view.add_child(originals)
	for def: ItemDef in catalog.items.values():
		var i := samples.get_child_count()
		var placed := PlacedItemData.new()
		placed.item_id = def.id
		placed.position = (Vector2(i % COLUMNS, floori(float(i) / COLUMNS)) + Vector2.ONE * 0.5) * CELL
		placed.rotation_deg = 5.0
		var item := RoomItem.new()
		samples.add_child(item)
		item.setup(placed, def)
		item._shadow_sprite.hide()
		var original := Sprite2D.new()
		original.texture = def.texture
		original.position = placed.position
		original.rotation_degrees = placed.rotation_deg
		originals.add_child(original)
	if samples.get_child_count() == 0:
		push_error("Empty item catalog")
		quit(1)
		return
	var failures := 0
	for zoom in [RoomCamera.MIN_ZOOM, 0.75, 1.0, RoomCamera.DEFAULT_ZOOM_MULTIPLIER]:
		for item: RoomItem in samples.get_children():
			item.scale = Vector2.ONE * (0.5 * zoom)
			var original := originals.get_child(item.get_index()) as Sprite2D
			original.scale = item.item_def.get_sprite_scale() * item.scale
		originals.hide()
		samples.show()
		var actual := await _render(view)
		samples.hide()
		originals.show()
		var reference := await _render(view)
		var failed := 0
		for item: RoomItem in samples.get_children():
			var center := Vector2i(item.position)
			var radius := ceili(item.item_def.get_effective_size().length() * item.scale.x * 0.5)
			var total := 0.0
			var missing := 0.0
			for y in range(center.y - radius, center.y + radius):
				for x in range(center.x - radius, center.x + radius):
					var alpha := reference.get_pixel(x, y).a
					total += alpha
					missing += maxf(0.0, alpha - actual.get_pixel(x, y).a)
			if total < 1.0 or missing > total * 0.12:
				print("Missing pixels: ", item.item_def.id, " at ", zoom, "x: ", snappedf(missing / maxf(total, 1.0), 0.01))
				failed += 1
		print("Zoom ", zoom, "x: ", samples.get_child_count() - failed, "/", samples.get_child_count())
		failures += failed
	quit(1 if failures else 0)
