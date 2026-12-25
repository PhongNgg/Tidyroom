extends SceneTree
## godot --headless --script tools/check_drape.gd


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var catalog := ContentCatalog.new()
	catalog.build_default_catalog()
	var room := RoomBlueprint.new()
	room.spawn_zones = [PackedVector2Array(), PackedVector2Array([
		Vector2(-200, -200), Vector2(10, -200), Vector2(10, 200), Vector2(-200, 200)
	])]
	var samples := [&"tshirt_v1", &"towel_v2", &"headphones_v1"]
	for category in ["shirt", "pants", "dress", "skirt", "scarf"]:
		var first := 6 if category == "shirt" else 1
		for v in range(first, first + 5):
			var id := StringName("%s_v%d" % [category, v])
			var clothing := catalog.get_item(id)
			if clothing == null or clothing.texture == null or clothing.category_id != category \
					or ItemSilhouettes.get_local_hull(id).size() < 3:
				push_error("Invalid clothing item %s" % id)
				quit(1)
				return
			samples.append(id)
	for id in samples:
		var item := RoomItem.new()
		root.add_child(item)
		var data := PlacedItemData.new()
		data.item_id = id
		data.instance_id = 1
		data.rotation_deg = 22.0
		var def := catalog.get_item(id)
		var graph := OcclusionGraph.new()
		graph.build([data], catalog.items)
		item.setup(data, def)
		item.sync_graph(graph, false, room)
		var drape := item._drape
		var end := drape.polygon.size() - 1
		assert(drape.polygon[end].y > def.get_half_extents().y)
		var projected := drape.shadow.position + drape.shadow.polygon[end] - drape.polygon[end]
		assert(projected.dot(drape.shadow.position) > 0.0)
		assert(projected.length() < drape.shadow.position.length())
		assert(drape.to_rest(drape.polygon[end]).is_equal_approx(def.get_half_extents()))
		var center := drape.polygon[12].lerp(drape.polygon[13], 0.5)
		var bitmap := def.get_hit_bitmap()
		assert(item.contains_world_point(item.to_global(center)) == bitmap.get_bitv(bitmap.get_size() / 2))
		drape.bounce()
		for frame in range(120):
			drape._process(1.0 / 60.0)
		assert(not drape.is_processing())
		var icon := TextureRect.new()
		root.add_child(icon)
		icon.size = def.get_effective_size()
		item.queue_free()
		item.move_drape_to_icon(icon)
		await process_frame
		await process_frame
		assert(is_instance_valid(drape) and drape.get_parent() == icon)
		drape._process(0.05)
		if id == &"headphones_v1":
			assert(drape._cord_drop > 0.0)
			assert(drape.hits_cord(drape._cord.points[-1]))
		icon.free()
	print("Drape, shadow, hit testing, sleep and HUD transfer passed")
	quit()
