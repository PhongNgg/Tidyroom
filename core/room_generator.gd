@tool
class_name RoomGenerator
extends RefCounted
## Bộ sinh phòng chơi Reverse-Playliner 5 bước:
## 1. Lấy Blueprint + Ngân sách Playliner
## 2. Sinh BasketQueue & Exact ItemPool (Định luật bảo toàn 100%)
## 3. Phân bổ Wave -> Layer (Warm-up / Choke Node + Next-Wave Blocker / Buffer)
## 4. Rải tọa độ 2.5D từ đáy lên đỉnh với Controlled Overlap (25% - 60%)
## 5. Kiểm chứng LevelSolver + Auto-Repair cho tới khi 100% Solvable trong 5 ô Tray!
## Hoàn toàn thread-safe (không truy cập SceneTree) để chạy trên WorkerThreadPool.

const OVERLAP_MIN := 0.20
const OVERLAP_MAX := 0.48
const SAME_LAYER_MAX_OVERLAP := 0.11
const MAX_TOTAL_COVER_RATIO := 0.58
const MAX_REPAIR_PASSES := 48
const MAX_SEED_ATTEMPTS := 12
const MAX_SAME_ITEM_PER_LEVEL := 2
const MIN_SAME_NAME_DISTANCE := 220.0
const LARGE_ITEM_SURFACE_AREA := 55000.0
const FLOOR_TARGETS := preload("res://core/room_surfaces.gd").FLOOR_TARGETS

## Các danh mục đồ đứng có trọng lực -> chỉ xoay nhẹ ±8° để đứng tự nhiên trên sàn/đống đồ.
const UPRIGHT_CATEGORIES := {
	&"alarm_clock": true,
	&"mirror": true,
	&"night_lamp": true,
	&"tissue_box": true,
	&"bottled_drink": true,
	&"sauce_bottle": true,
	&"burger": true,
	&"fries": true,
	&"popcorn": true,
	&"coffee_cup": true,
	&"ceramic_mug": true,
	&"milkshake": true,
	&"paint_jar": true,
	&"clapperboard": true,
	&"speaker": true,
	&"plush_toy": true,
	&"dino_toy": true,
	&"bowling_ball": true,
	&"backpack": true,
	&"shampoo_bottle": true,
	&"rubber_duck": true,
	&"spray_can": true,
	&"toy_block": true,
}

## Các danh mục đồ mềm/vải ưu tiên vắt rủ trên cột, dây chắn, thành giường/sofa/bồn tắm.
## Đồng bộ 1-1 với SoftDrape.FLEX và DRAPE_CATEGORIES trong tools/bake_starter_levels.py.
const DRAPE_CATEGORIES := {
	&"tshirt": true,
	&"shirt": true,
	&"pants": true,
	&"dress": true,
	&"skirt": true,
	&"scarf": true,
	&"towel": true,
	&"pillow": true,
	&"plush_toy": true,
	&"backpack": true,
	&"headphones": true,
}


static func generate_verified_level(
	level_number: int,
	master_seed: int,
	categories: Dictionary,
	items: Dictionary,
	room_blueprints: Array[RoomBlueprint]
) -> LevelData:
	var profile := DifficultyCalculator.get_playliner_profile(level_number)
	var base_seed := _hash_seed(master_seed, level_number)

	for attempt in range(MAX_SEED_ATTEMPTS):
		var seed_val := _hash_seed(base_seed, attempt * 9973 + 17)
		var candidate := _generate_single_attempt(profile, seed_val, categories, items, room_blueprints)
		var repaired := _verify_and_repair(candidate, profile, items, categories)
		if repaired != null and repaired.solver_verified:
			return repaired

	# Fallback nấc 1: giảm max_layers xuống 2 & giảm choke để luôn giải được đẹp
	var safe_profile := profile.duplicate()
	safe_profile["max_layers"] = mini(2, int(profile["max_layers"]))
	safe_profile["choke_nodes"] = mini(1, int(profile["choke_nodes"]))
	for f_try in range(4):
		var fallback := _generate_single_attempt(safe_profile, _hash_seed(base_seed, 77777 + f_try * 131), categories, items, room_blueprints)
		var repaired_fb := _verify_and_repair(fallback, safe_profile, items, categories)
		if repaired_fb != null and repaired_fb.solver_verified:
			return repaired_fb

	# Fallback nấc 2 tuyệt đối: 1 lớp phẳng sắp xếp z_order ưu tiên wave sớm nằm trên (100% solver_verified == true)
	safe_profile["max_layers"] = 1
	safe_profile["choke_nodes"] = 0
	safe_profile["wave_priority_z"] = true
	var flat_fb := _generate_single_attempt(safe_profile, _hash_seed(base_seed, 99991), categories, items, room_blueprints)
	return _verify_and_repair(flat_fb, safe_profile, items, categories)


static func _generate_single_attempt(
	profile: Dictionary,
	seed_val: int,
	categories: Dictionary,
	items: Dictionary,
	room_blueprints: Array[RoomBlueprint]
) -> LevelData:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val

	var level_num := int(profile["level_number"])
	var room_idx := int(profile["room_index"]) % maxi(1, room_blueprints.size())
	var blueprint: RoomBlueprint = room_blueprints[room_idx]

	var level := LevelData.new()
	level.level_number = level_num
	level.difficulty_tier = profile["tier"] as LevelData.DifficultyTier
	level.room_blueprint_id = blueprint.id
	level.room_title = blueprint.display_name
	level.generation_seed = seed_val
	level.base_tray_slots = 5
	level.max_tray_slots = 7
	level.initial_open_baskets = 2
	level.max_baskets = 3
	level.tutorial_step_type = String(profile.get("tutorial_step_type", ""))

	# --- BƯỚC 2: CHỌN DANH MỤC & SINH BASKET QUEUE ---
	var selected_cats := _select_categories_for_room(blueprint, profile, categories, rng)
	var orders: Array[BasketOrderData] = []
	var choke_waves := _choose_choke_wave_indices(selected_cats.size(), int(profile["choke_nodes"]))

	var min_cnt := int(profile["items_per_order_min"])
	var max_cnt := int(profile["items_per_order_max"])
	for w in range(selected_cats.size()):
		var cdef: CategoryDef = categories[selected_cats[w]]
		var ord_data := BasketOrderData.new()
		ord_data.category_id = cdef.id
		ord_data.display_name = cdef.display_name
		ord_data.required_count = rng.randi_range(min_cnt, max_cnt)
		ord_data.wave_index = w
		ord_data.is_choke_order = choke_waves.has(w)
		orders.append(ord_data)

	level.basket_queue = orders

	# Gom biến thể ItemDef theo Category và sắp xếp deterministic theo id trước khi xáo trộn
	var variants_by_cat: Dictionary = {}
	for iid in items.keys():
		var idef: ItemDef = items[iid]
		if not variants_by_cat.has(idef.category_id):
			variants_by_cat[idef.category_id] = [] as Array[ItemDef]
		(variants_by_cat[idef.category_id] as Array[ItemDef]).append(idef)
	for cid in variants_by_cat.keys():
		var vlist: Array = variants_by_cat[cid]
		vlist.sort_custom(func(a: ItemDef, b: ItemDef) -> bool:
			return String(a.id) < String(b.id)
		)

	# --- BƯỚC 3: PHÂN BỔ WAVE -> LAYER (REVERSE-PLAYLINER) ---
	var max_layers := maxi(1, int(profile["max_layers"]))
	var max_layer_idx := max_layers - 1
	var raw_items: Array[PlacedItemData] = []
	var next_instance_id := 1

	# Lưu các món bị chôn sâu ở Choke Wave để đặt đồ của Wave kế tiếp đè lên!
	var buried_targets_by_next_wave: Dictionary = {} # wave_idx -> Array[PlacedItemData]

	# Ràng buộc trần toàn màn: mỗi biến thể item_id chỉ xuất hiện tối đa MAX_SAME_ITEM_PER_LEVEL lần
	var remaining_budget_by_cat: Dictionary = {}
	for cid in variants_by_cat.keys():
		remaining_budget_by_cat[cid] = (variants_by_cat[cid] as Array).size() * MAX_SAME_ITEM_PER_LEVEL
	for ord_d in orders:
		var cap := int(remaining_budget_by_cat.get(ord_d.category_id, 0))
		if ord_d.required_count > cap:
			ord_d.required_count = cap
		remaining_budget_by_cat[ord_d.category_id] = maxi(0, cap - ord_d.required_count)

	var total_planned_items := 0
	for ord_d in orders:
		total_planned_items += ord_d.required_count
	# Keep similar total sprite coverage as later levels add more items.
	var density_scale := 1.0 if level_num <= 2 else minf(1.30, 1.23 * sqrt(160.0 / maxi(1, total_planned_items)))

	var item_usage_counts: Dictionary = {} # StringName -> int (toàn màn, không vượt MAX_SAME_ITEM_PER_LEVEL)
	for ord_data in orders:
		var variants: Array = variants_by_cat.get(ord_data.category_id, [])
		if variants.is_empty():
			continue
		var w := ord_data.wave_index
		var is_warmup := (w <= 1)
		var is_choke := ord_data.is_choke_order

		var bag: Array = []
		var last_picked_id: StringName = &""
		var spawned_for_order := 0
		for k in range(ord_data.required_count):
			if bag.is_empty():
				var min_used := MAX_SAME_ITEM_PER_LEVEL
				for vdef: ItemDef in variants:
					var used := int(item_usage_counts.get(vdef.id, 0))
					if used < min_used:
						min_used = used
				if min_used >= MAX_SAME_ITEM_PER_LEVEL:
					break
				for vdef: ItemDef in variants:
					if int(item_usage_counts.get(vdef.id, 0)) == min_used:
						bag.append(vdef)
				_shuffle_array_with_rng(bag, rng)
				if bag.size() >= 2 and (bag[0] as ItemDef).id == last_picked_id:
					var tmp = bag[0]
					bag[0] = bag[bag.size() - 1]
					bag[bag.size() - 1] = tmp
			var chosen_def: ItemDef = bag.pop_front()
			last_picked_id = chosen_def.id
			item_usage_counts[chosen_def.id] = int(item_usage_counts.get(chosen_def.id, 0)) + 1
			spawned_for_order += 1
			var pi := PlacedItemData.new()
			pi.instance_id = next_instance_id
			next_instance_id += 1
			pi.item_id = chosen_def.id
			pi.category_id = chosen_def.category_id
			var max_rot := 8.0 if UPRIGHT_CATEGORIES.has(chosen_def.category_id) else 24.0
			pi.rotation_deg = rng.randf_range(-max_rot, max_rot)
			pi.scale = Vector2.ONE * (rng.randf_range(0.95, 1.05) * density_scale)
			pi.target_wave_index = w

			var is_choke_buried := false
			if max_layers == 1:
				pi.layer_index = 0
			elif is_warmup:
				# Giỏ 1-2: nằm tầng đỉnh để mở màn cực mượt
				pi.layer_index = max_layer_idx
			elif is_choke and k == ord_data.required_count - 1:
				# 1-2 món cuối của Choke Wave bị chôn sâu xuống đáy
				pi.layer_index = 0
				is_choke_buried = true
			elif is_choke and k == ord_data.required_count - 2 and max_layers >= 3:
				pi.layer_index = mini(1, max_layer_idx - 1)
				is_choke_buried = true
			else:
				# Phân tầng vật lý: đồ phẳng/to (gối, áo, hộp pizza, laptop) ưu tiên tầng nền làm đế
				var wave_progress := float(w) / float(maxi(1, orders.size() - 1))
				var desired_layer := int(round((1.0 - wave_progress * 0.72) * float(max_layer_idx)))
				var jitter := rng.randi_range(-1, 1)
				pi.layer_index = clampi(desired_layer + jitter, 0, max_layer_idx)
				if chosen_def.is_large_blocker:
					pi.layer_index = maxi(0, pi.layer_index - 1)

			if is_choke_buried and w + 1 < orders.size():
				var cover_wave := w + 1
				if not buried_targets_by_next_wave.has(cover_wave):
					buried_targets_by_next_wave[cover_wave] = [] as Array[PlacedItemData]
				(buried_targets_by_next_wave[cover_wave] as Array[PlacedItemData]).append(pi)

			raw_items.append(pi)
		ord_data.required_count = spawned_for_order

	# --- BƯỚC 4: BÀY ĐỒ ĐA BỀ MẶT (SÀN + KỆ/BÀN/GHẾ/GIƯỜNG/QUẦY) + CHỐNG CHỒNG CÙNG TẦNG + Y-SORT 2.5D ---
	var zone_count := maxi(1, blueprint.spawn_zones.size())
	var edge_gaps: Array[Vector3] = []
	if not blueprint.spawn_zones.is_empty():
		edge_gaps = _build_edge_gaps(blueprint.spawn_zones[0], rng)
	var pile_centers_by_zone: Dictionary = {} # zone_idx -> Array[Vector2]
	for zi in range(zone_count):
		pile_centers_by_zone[zi] = _build_pile_centers_for_zone(blueprint, zi, total_planned_items, rng)

	# Chia đều đồ theo tỷ trọng spawn_zone_weights (đồ quá khổ ưu tiên sàn/giường, đồ nhỏ & vừa phủ đều bàn/kệ/quầy)
	var item_zone_map: Dictionary = {} # instance_id -> zone_idx
	var item_pile_map: Dictionary = {} # instance_id -> pile_idx
	var zone_counts: Array[int] = []
	zone_counts.resize(zone_count)
	for zi in range(zone_count):
		zone_counts[zi] = 0
	var zone_areas: Array[float] = []
	for zi in range(zone_count):
		zone_areas.append(OcclusionGraph.compute_polygon_area(blueprint.spawn_zones[zi]) if zi < blueprint.spawn_zones.size() else 500000.0)
	var fallback_zones := range(zone_count)
	fallback_zones.sort_custom(func(a: int, b: int) -> bool: return zone_areas[a] > zone_areas[b])

	# Assign by weighted usage so small shelves are never left to a lucky roll.
	# Phân bố đồ thường trước, đồ mềm sau để vùng drape_* (cột/dây/thành) luôn nhận đồ vắt rủ.
	var drape_zone_count := 0
	for zi in range(zone_count):
		if blueprint.is_drape_zone(zi):
			drape_zone_count += 1
	var non_drape_items: Array = []
	var drape_items: Array = []
	for it: PlacedItemData in raw_items:
		if DRAPE_CATEGORIES.has(it.category_id):
			drape_items.append(it)
		else:
			non_drape_items.append(it)
	_shuffle_array_with_rng(non_drape_items, rng)
	_shuffle_array_with_rng(drape_items, rng)
	var strict_drape := drape_zone_count > 0 and drape_items.size() >= drape_zone_count * 2
	var assignment: Array = []
	assignment.append_array(non_drape_items)
	assignment.append_array(drape_items)
	for it: PlacedItemData in assignment:
		var idef_z: ItemDef = items[it.item_id]
		var is_drape_item := DRAPE_CATEGORIES.has(it.category_id)
		var chosen_z := 0
		var best_usage := INF
		for zi in range(zone_count):
			var is_drape_z := blueprint.is_drape_zone(zi)
			if is_drape_z:
				if strict_drape and not is_drape_item:
					continue
			elif zi > 0 and idef_z.is_large_blocker and zone_areas[zi] < LARGE_ITEM_SURFACE_AREA:
				continue
			var weight := blueprint.spawn_zone_weights[zi] if zi < blueprint.spawn_zone_weights.size() else 1.0 / zone_count
			var usage := (zone_counts[zi] + 0.5) / maxf(0.001, weight)
			if usage < best_usage:
				best_usage = usage
				chosen_z = zi
		if blueprint.is_drape_zone(chosen_z):
			it.rotation_deg = clampf(it.rotation_deg, -14.0, 14.0)
		item_zone_map[it.instance_id] = chosen_z
		var z_piles: Array = pile_centers_by_zone[chosen_z]
		item_pile_map[it.instance_id] = zone_counts[chosen_z] % maxi(1, z_piles.size())
		zone_counts[chosen_z] += 1

	var placed_by_layer: Dictionary = {} # layer_idx -> Array[PlacedItemData]
	for l in range(max_layers):
		placed_by_layer[l] = [] as Array[PlacedItemData]

	# Sắp xếp từ tầng đáy lên tầng đỉnh; ưu tiên đặt vật lớn/nền trước trong mỗi tầng
	var wave_priority_z := bool(profile.get("wave_priority_z", false))
	raw_items.sort_custom(func(a: PlacedItemData, b: PlacedItemData) -> bool:
		if a.layer_index != b.layer_index:
			return a.layer_index < b.layer_index
		var a_large := (items[a.item_id] as ItemDef).is_large_blocker
		var b_large := (items[b.item_id] as ItemDef).is_large_blocker
		if a_large != b_large:
			return a_large
		if wave_priority_z:
			return a.target_wave_index > b.target_wave_index
		return a.target_wave_index < b.target_wave_index
	)

	var placed_polys: Dictionary = {}   # instance_id -> PackedVector2Array
	var placed_areas: Dictionary = {}   # instance_id -> float
	var placed_aabbs: Dictionary = {}   # instance_id -> Rect2
	var covered_ratio: Dictionary = {}  # instance_id -> float (tổng che phủ tích lũy từ tầng trên)

	var positions_by_name: Dictionary = {}
	var all_lower_items: Array = []
	for pi in raw_items:
		var idef: ItemDef = items[pi.item_id]
		var base_scale := pi.scale
		var same_layer_list: Array = placed_by_layer[pi.layer_index]
		var lower_layer_list: Array = placed_by_layer[pi.layer_index - 1] if pi.layer_index > 0 else []
		all_lower_items.clear()
		for prev_l in range(pi.layer_index):
			all_lower_items.append_array(placed_by_layer[prev_l])
		var target_zone := int(item_zone_map.get(pi.instance_id, 0))
		var same_name: Array = positions_by_name.get_or_add(idef.display_label, [])

		# Nếu món này thuộc wave kế tiếp của 1 món bị chôn ở tầng thấp hơn -> cố tình đặt đè rõ ràng (22% - 50%)!
		var anchor_target: PlacedItemData = null
		if pi.layer_index > 0 and buried_targets_by_next_wave.has(pi.target_wave_index):
			var targets: Array = buried_targets_by_next_wave[pi.target_wave_index]
			for t_idx in range(targets.size()):
				var cand_t: PlacedItemData = targets[t_idx]
				if cand_t.layer_index < pi.layer_index and placed_polys.has(cand_t.instance_id) and item_zone_map[cand_t.instance_id] == target_zone:
					anchor_target = cand_t
					targets.remove_at(t_idx)
					break

		# Nếu hết chỗ, thử lại từ bề mặt rộng nhất, kể cả quầy bếp.
		for zone: int in [target_zone] + fallback_zones:
			var is_drape_z := blueprint.is_drape_zone(zone)
			if is_drape_z and strict_drape and not DRAPE_CATEGORIES.has(pi.category_id):
				continue
			var small_surface := zone > 0 and not is_drape_z and zone_areas[zone] < LARGE_ITEM_SURFACE_AREA
			var surface_scale := 0.94 if is_drape_z else (0.90 if small_surface and level_num >= 3 else 1.0)
			if small_surface and idef.is_large_blocker and zone_areas[zone] < LARGE_ITEM_SURFACE_AREA * surface_scale * surface_scale:
				continue
			pi.scale = base_scale * surface_scale
			var item_size := idef.get_occlusion_size() * pi.scale
			var z_piles: Array = pile_centers_by_zone[zone]
			var pile_center: Vector2 = z_piles[int(item_pile_map[pi.instance_id]) % z_piles.size()]
			pi.position = _find_best_position(
				blueprint, zone, pi.item_id, idef.get_occlusion_size(), pi.scale,
				item_size, pi.rotation_deg, pile_center, same_name, same_layer_list,
				lower_layer_list, all_lower_items, anchor_target, item_zone_map,
				placed_polys, placed_areas, placed_aabbs, covered_ratio, items, edge_gaps, rng
			)
			if pi.position.is_finite():
				item_zone_map[pi.instance_id] = zone
				break
			anchor_target = null
		if not pi.position.is_finite():
			return null
		same_name.append(pi.position)
		var my_poly := OcclusionGraph.compute_item_polygon_for_id(
			pi.item_id, pi.position, idef.get_occlusion_size(), pi.scale, pi.rotation_deg
		)
		var my_aabb := OcclusionGraph.compute_polygon_aabb(my_poly)
		placed_polys[pi.instance_id] = my_poly
		placed_areas[pi.instance_id] = maxf(1.0, OcclusionGraph.compute_polygon_area(my_poly))
		placed_aabbs[pi.instance_id] = my_aabb
		covered_ratio[pi.instance_id] = 0.0

		# Cộng dồn độ che phủ cho MỌI vật ở các tầng dưới để không bao giờ chôn kín vật nào
		for low: PlacedItemData in all_lower_items:
			if not my_aabb.intersects(placed_aabbs[low.instance_id]):
				continue
			var low_poly: PackedVector2Array = placed_polys[low.instance_id]
			var low_area: float = placed_areas[low.instance_id]
			var ov := OcclusionGraph.compute_overlap_area(low_poly, my_poly) / low_area
			if ov > 0.02:
				covered_ratio[low.instance_id] = float(covered_ratio.get(low.instance_id, 0.0)) + ov

		same_layer_list.append(pi)

	# Gán z_order theo Painter's Algorithm chuẩn 2.5D Isometric: trong mỗi tầng sắp xếp theo Y tăng dần!
	for l in range(max_layers):
		var layer_items: Array = placed_by_layer[l]
		if wave_priority_z:
			layer_items.sort_custom(func(a: PlacedItemData, b: PlacedItemData) -> bool:
				if a.target_wave_index != b.target_wave_index:
					return a.target_wave_index > b.target_wave_index
				return a.position.y < b.position.y
			)
		else:
			layer_items.sort_custom(func(a: PlacedItemData, b: PlacedItemData) -> bool:
				if not is_equal_approx(a.position.y, b.position.y):
					return a.position.y < b.position.y
				return a.position.x < b.position.x
			)
		for idx_l in range(layer_items.size()):
			(layer_items[idx_l] as PlacedItemData).z_order = l * 1000 + 10 + idx_l

	level.placed_items = raw_items
	level.max_layer_depth = max_layers
	return level


static func _shuffle_array_with_rng(arr: Array, rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


## Small clearings along long edges keep successive layers from forming a row.
## Each circle stores its center (x, y) and radius (z). Keep corners available.
static func _build_edge_gaps(floor_poly: PackedVector2Array, rng: RandomNumberGenerator) -> Array[Vector3]:
	var gaps: Array[Vector3] = []
	for i in range(floor_poly.size()):
		var start := floor_poly[i - 1]
		var end := floor_poly[i]
		var length := start.distance_to(end)
		var offset := rng.randf_range(265.0, 385.0)
		while offset < length - 250.0:
			var center := start.lerp(end, offset / length)
			gaps.append(Vector3(center.x, center.y, rng.randf_range(100.0, 130.0)))
			offset += rng.randf_range(340.0, 530.0)
	return gaps


static func _in_edge_gap(pos: Vector2, gaps: Array[Vector3]) -> bool:
	for gap in gaps:
		if pos.distance_squared_to(Vector2(gap.x, gap.y)) < gap.z * gap.z:
			return true
	return false


static func _build_pile_centers_for_zone(blueprint: RoomBlueprint, zone_idx: int, total_items: int, rng: RandomNumberGenerator) -> Array[Vector2]:
	var poly := PackedVector2Array()
	if zone_idx >= 0 and zone_idx < blueprint.spawn_zones.size() and blueprint.spawn_zones[zone_idx].size() >= 3:
		poly = blueprint.spawn_zones[zone_idx]
	var aabb := RoomBlueprint._compute_polygon_aabb(poly) if poly.size() >= 3 else Rect2(Vector2(-520.0, -100.0), Vector2(1040.0, 900.0))
	var center := aabb.get_center()
	var out: Array[Vector2] = []

	if zone_idx == 0 and FLOOR_TARGETS.has(String(blueprint.id)):
		for pt: Array in FLOOR_TARGETS[String(blueprint.id)]:
			var target := Vector2(pt[0], pt[1])
			var shift := Vector2(rng.randf_range(-42.0, 42.0), rng.randf_range(-32.0, 32.0))
			out.append(target + shift if Geometry2D.is_point_in_polygon(target + shift, poly) else target)
		return out

	# Use the entire perimeter, including the front corners of irregular floors.
	if zone_idx == 0 and poly.size() >= 6:
		var count := 9 if total_items > 75 else 5
		for i in range(count):
			var v_idx := floori(float(i * poly.size()) / count)
			var pt := center.lerp(poly[v_idx], 0.78) + Vector2(rng.randf_range(-28.0, 28.0), rng.randf_range(-24.0, 24.0))
			if not blueprint.is_item_inside_zone(0, pt, Vector2.ZERO):
				pt = center.lerp(poly[v_idx], 0.52)
			out.append(pt)
		if blueprint.is_item_inside_zone(0, center, Vector2.ZERO):
			out.append(center)
		return out

	# Zone nội thất (bàn, ghế, giường, kệ, quầy): trải 3 điểm dọc trục dài của bề mặt (trái, giữa, phải)
	if poly.size() == 4:
		var len_01 := poly[0].distance_to(poly[1])
		var len_12 := poly[1].distance_to(poly[2])
		var end_a: Vector2
		var end_b: Vector2
		if len_01 >= len_12:
			end_a = (poly[0] + poly[3]) * 0.5
			end_b = (poly[1] + poly[2]) * 0.5
		else:
			end_a = (poly[0] + poly[1]) * 0.5
			end_b = (poly[2] + poly[3]) * 0.5
		for t in [0.22, 0.50, 0.78]:
			var pt := end_a.lerp(end_b, t)
			if blueprint.is_item_inside_zone(zone_idx, pt, Vector2.ZERO):
				out.append(pt)
		if not out.is_empty():
			return out

	out.append(center)
	return out


static func _has_name_spacing(pos: Vector2, same_name: Array) -> bool:
	for other: Vector2 in same_name:
		if pos.distance_squared_to(other) < MIN_SAME_NAME_DISTANCE * MIN_SAME_NAME_DISTANCE:
			return false
	return true


static func _find_best_position(
	blueprint: RoomBlueprint,
	target_zone: int,
	item_id: StringName,
	base_size: Vector2,
	scale_vec: Vector2,
	item_size: Vector2,
	rot_deg: float,
	pile_center: Vector2,
	same_name: Array,
	same_layer_items: Array,
	lower_layer_items: Array,
	all_lower_items: Array,
	anchor_target: PlacedItemData,
	item_zone_map: Dictionary,
	placed_polys: Dictionary,
	placed_areas: Dictionary,
	placed_aabbs: Dictionary,
	covered_ratio: Dictionary,
	items: Dictionary,
	edge_gaps: Array[Vector3],
	rng: RandomNumberGenerator
) -> Vector2:
	# 1. Nếu có mục tiêu Choke cần đè -> đặt đè rõ ràng (22%-50%) trong cùng bề mặt với anchor
	if anchor_target != null:
		var anchor_zone := int(item_zone_map.get(anchor_target.instance_id, 0))
		var anchor_margin := 0.42 if anchor_zone == 0 else (0.0 if blueprint.is_drape_zone(anchor_zone) else 0.10)
		var target_poly: PackedVector2Array = placed_polys.get(anchor_target.instance_id, PackedVector2Array())
		var target_area: float = maxf(1.0, float(placed_areas.get(anchor_target.instance_id, 1.0)))
		var target_def: ItemDef = items[anchor_target.item_id]
		var target_size := target_def.get_occlusion_size() * anchor_target.scale
		var radius := (item_size.length() + target_size.length()) * 0.24
		var best_choke := anchor_target.position
		var best_choke_pen := 999999.0
		for _try in range(24):
			var angle := rng.randf_range(0.0, TAU)
			var dist := rng.randf_range(radius * 0.35, radius * 0.85)
			var cand := anchor_target.position + Vector2(cos(angle), sin(angle)) * dist
			if not _has_name_spacing(cand, same_name) or (anchor_zone == 0 and _in_edge_gap(cand, edge_gaps)):
				continue
			if not blueprint.is_item_inside_zone(anchor_zone, cand, item_size, rot_deg, anchor_margin):
				continue
			var cand_poly := OcclusionGraph.compute_item_polygon_for_id(item_id, cand, base_size, scale_vec, rot_deg)
			var ratio := OcclusionGraph.compute_overlap_area(target_poly, cand_poly) / target_area
			if ratio < 0.22 or ratio > 0.50 or ratio + float(covered_ratio.get(anchor_target.instance_id, 0.0)) > MAX_TOTAL_COVER_RATIO:
				continue
			var cand_area := maxf(1.0, OcclusionGraph.compute_polygon_area(cand_poly))
			var cand_aabb := OcclusionGraph.compute_polygon_aabb(cand_poly)
			var pen := absf(ratio - 0.34) * 80.0
			for other: PlacedItemData in same_layer_items:
				if not cand_aabb.intersects(placed_aabbs[other.instance_id]):
					continue
				var ov_s := OcclusionGraph.compute_overlap_area(cand_poly, placed_polys[other.instance_id])
				var r_s := maxf(ov_s / cand_area, ov_s / float(placed_areas[other.instance_id]))
				if r_s > SAME_LAYER_MAX_OVERLAP:
					pen += (r_s - SAME_LAYER_MAX_OVERLAP) * 1200.0
			for low: PlacedItemData in all_lower_items:
				if low == anchor_target or not cand_aabb.intersects(placed_aabbs[low.instance_id]):
					continue
				var added := OcclusionGraph.compute_overlap_area(placed_polys[low.instance_id], cand_poly) / float(placed_areas[low.instance_id])
				if added > 0.01 and float(covered_ratio[low.instance_id]) + added > MAX_TOTAL_COVER_RATIO:
					pen += 180.0
					break
			if pen < best_choke_pen:
				best_choke_pen = pen
				best_choke = cand
				if pen < 12.0:
					return cand
		if best_choke_pen < 100.0:
			return best_choke

	# 2. Lập danh sách ứng viên trên đúng bề mặt mục tiêu (sàn hoặc bàn/kệ/ghế/giường/quầy/cột vắt rủ)
	var zone_margin := 0.42 if target_zone == 0 else (0.0 if blueprint.is_drape_zone(target_zone) else 0.10)
	var best_pos := Vector2.INF
	var best_penalty := INF
	var is_ground_layer := lower_layer_items.is_empty()
	var min_same_dist := maxf(item_size.x, item_size.y) * (0.94 if is_ground_layer else 0.78)
	var pile_rad := 205.0 if target_zone == 0 else 95.0
	var use_floor_targets := target_zone == 0 and FLOOR_TARGETS.has(String(blueprint.id))

	# Chọn sẵn các vật tầng dưới còn thoáng cùng bề mặt để tạo xếp chồng tự nhiên
	var stack_anchors: Array[PlacedItemData] = []
	for low: PlacedItemData in lower_layer_items:
		if int(item_zone_map.get(low.instance_id, 0)) == target_zone and float(covered_ratio.get(low.instance_id, 0.0)) < 0.36:
			stack_anchors.append(low)

	for attempt in range(18):
		var cand := Vector2.ZERO
		var valid := false
		if not stack_anchors.is_empty() and attempt < 9:
			var low_pick: PlacedItemData = stack_anchors[rng.randi_range(0, stack_anchors.size() - 1)]
			var low_def: ItemDef = items[low_pick.item_id]
			var low_sz := low_def.get_occlusion_size() * low_pick.scale
			var rad := (item_size.length() + low_sz.length()) * 0.27
			var ang := rng.randf_range(0.0, TAU)
			var dist := rng.randf_range(rad * 0.38, rad * 0.94)
			cand = low_pick.position + Vector2(cos(ang), sin(ang)) * dist
			valid = blueprint.is_item_inside_zone(target_zone, cand, item_size, rot_deg, zone_margin)
		elif attempt < (10 if is_ground_layer else 14):
			var ang2 := rng.randf_range(0.0, TAU)
			var dist2 := rng.randf_range(0.0, pile_rad)
			cand = pile_center + Vector2(cos(ang2) * dist2, sin(ang2) * dist2 * 0.82)
			valid = blueprint.is_item_inside_zone(target_zone, cand, item_size, rot_deg, zone_margin)
		if not valid:
			cand = blueprint.sample_point_in_zone(target_zone, rng, item_size, rot_deg, zone_margin)
		if not _has_name_spacing(cand, same_name) or (target_zone == 0 and _in_edge_gap(cand, edge_gaps)):
			continue

		var cand_poly := OcclusionGraph.compute_item_polygon_for_id(item_id, cand, base_size, scale_vec, rot_deg)
		var cand_area := maxf(1.0, OcclusionGraph.compute_polygon_area(cand_poly))
		var cand_aabb := OcclusionGraph.compute_polygon_aabb(cand_poly)
		var penalty := cand.distance_to(pile_center) * (0.24 if use_floor_targets else 0.055)

		# Phạt cực nặng nếu chồng lấn với vật cùng tầng vượt SAME_LAYER_MAX_OVERLAP
		for other: PlacedItemData in same_layer_items:
			var d := cand.distance_to(other.position)
			if d < min_same_dist:
				penalty += (min_same_dist - d) * 2.5
			if cand_aabb.intersects(placed_aabbs[other.instance_id]):
				var ov_s := OcclusionGraph.compute_overlap_area(cand_poly, placed_polys[other.instance_id])
				if ov_s > 0.0:
					var r_s := maxf(ov_s / cand_area, ov_s / float(placed_areas[other.instance_id]))
					if r_s > SAME_LAYER_MAX_OVERLAP:
						penalty += (r_s - SAME_LAYER_MAX_OVERLAP) * 1500.0 + 180.0
					elif r_s > 0.06:
						penalty += r_s * 120.0

		# Kiểm soát chồng lớp với MỌI tầng dưới
		if not all_lower_items.is_empty():
			var has_clean_stack := false
			for low: PlacedItemData in all_lower_items:
				if not cand_aabb.intersects(placed_aabbs[low.instance_id]):
					continue
				var low_area: float = float(placed_areas[low.instance_id])
				var ratio := OcclusionGraph.compute_overlap_area(placed_polys[low.instance_id], cand_poly) / low_area
				if ratio <= 0.01:
					continue
				var total_cov := float(covered_ratio.get(low.instance_id, 0.0)) + ratio
				if total_cov > MAX_TOTAL_COVER_RATIO:
					penalty += (total_cov - MAX_TOTAL_COVER_RATIO) * 1100.0 + 180.0
				if ratio > OVERLAP_MAX:
					penalty += (ratio - OVERLAP_MAX) * 650.0
				elif ratio >= OVERLAP_MIN:
					has_clean_stack = true
				elif ratio > 0.07:
					penalty += 75.0
			if has_clean_stack:
				penalty -= 36.0

		if penalty < best_penalty:
			best_penalty = penalty
			best_pos = cand
			if penalty <= -25.0:
				break

	return best_pos


static func _verify_and_repair(
	level: LevelData,
	profile: Dictionary,
	items: Dictionary,
	categories: Dictionary
) -> LevelData:
	## Bước 5: Chạy LevelSolver; nếu chưa giải được hoặc Peak Tray vượt trần -> Auto-Repair nâng tầng vật bị kẹt.
	if level == null:
		return null
	var max_allowed_peak := mini(level.base_tray_slots - 1, int(profile.get("max_allowed_peak_tray", 4)))
	var max_z := 0
	for pi in level.placed_items:
		max_z = maxi(max_z, pi.z_order)

	var graph := OcclusionGraph.new()
	for _pass in range(MAX_REPAIR_PASSES):
		# Dense piles can block many early orders at once. Keep the relative depth
		# within each group, but bring earlier groups forward before retrying.
		if _pass == 4 or _pass == 8:
			var group_size := 5 if _pass == 4 else 2
			var ordered := level.placed_items.duplicate()
			ordered.sort_custom(func(a: PlacedItemData, b: PlacedItemData) -> bool:
				var a_group := floori(float(a.target_wave_index) / group_size)
				var b_group := floori(float(b.target_wave_index) / group_size)
				return a_group > b_group if a_group != b_group else a.z_order < b.z_order
			)
			max_z = 0
			for pi: PlacedItemData in ordered:
				max_z += 1
				pi.z_order = max_z
		graph.build(level.placed_items, items)
		var result := LevelSolver.solve(level, items, graph)
		if result.solvable and result.peak_tray_used <= max_allowed_peak:
			level.solver_verified = true
			level.solver_peak_tray = result.peak_tray_used
			level.burial_ratio = snappedf(graph.get_buried_ratio(), 0.01)
			level.difficulty_index = DifficultyCalculator.compute_difficulty_index(
				level, graph, result.peak_tray_used, categories
			)
			return level

		# Auto-Repair: ưu tiên vật gây kẹt trực tiếp, sau đó vật gây đỉnh khay vượt trần (peak_culprit_ids)
		var target_culprits: Array[int] = result.blocking_culprit_ids
		if target_culprits.is_empty():
			target_culprits = result.peak_culprit_ids

		var promoted_any := false
		if not target_culprits.is_empty():
			var count_to_lift := mini(2, target_culprits.size())
			for i in range(count_to_lift):
				var cid := target_culprits[i]
				for pi in level.placed_items:
					if pi.instance_id == cid:
						max_z += 15
						pi.z_order = max_z
						pi.layer_index = maxi(0, level.max_layer_depth - 1)
						promoted_any = true
						break
		if not promoted_any:
			# Nếu không xác định được culprit cụ thể -> nâng 2 vật thuộc nửa đầu BasketQueue đang bị chôn sâu nhất
			var buried_early: Array[PlacedItemData] = []
			for pi in level.placed_items:
				if not graph.is_free(pi.instance_id):
					buried_early.append(pi)
			buried_early.sort_custom(func(a: PlacedItemData, b: PlacedItemData) -> bool:
				return a.target_wave_index < b.target_wave_index
			)
			for i in range(mini(2, buried_early.size())):
				max_z += 15
				buried_early[i].z_order = max_z
				buried_early[i].layer_index = maxi(0, level.max_layer_depth - 1)

	level.solver_verified = false
	return level


static func _select_categories_for_room(
	blueprint: RoomBlueprint,
	profile: Dictionary,
	categories: Dictionary,
	rng: RandomNumberGenerator
) -> Array[StringName]:
	var target_count := mini(int(profile["category_count"]), categories.size())
	var confusion_pairs_wanted := int(profile.get("confusion_pairs", 0))
	var chosen: Array[StringName] = []
	var chosen_set: Dictionary = {}

	# 1. Ưu tiên danh mục khớp chủ đề phòng
	var preferred: Array[StringName] = blueprint.preferred_categories.duplicate()
	_shuffle_string_names(preferred, rng)
	for cid in preferred:
		if chosen.size() >= target_count:
			break
		if categories.has(cid) and not chosen_set.has(cid):
			chosen.append(cid)
			chosen_set[cid] = true

	# 2. Chèn các cặp Look-alike (Confusion Pairs) nếu Hard / Super Hard
	var pairs_added := 0
	var all_ids: Array[StringName] = []
	for cid in categories.keys():
		all_ids.append(cid)
	_shuffle_string_names(all_ids, rng)

	for cid in chosen.duplicate():
		if pairs_added >= confusion_pairs_wanted or chosen.size() >= target_count:
			break
		var cdef: CategoryDef = categories[cid]
		for partner in cdef.confusion_partner_ids:
			if categories.has(partner) and not chosen_set.has(partner) and chosen.size() < target_count:
				chosen.append(partner)
				chosen_set[partner] = true
				pairs_added += 1
				break

	# 3. Bổ sung cho đủ target_count
	for cid in all_ids:
		if chosen.size() >= target_count:
			break
		if not chosen_set.has(cid):
			chosen.append(cid)
			chosen_set[cid] = true

	_shuffle_string_names(chosen, rng)
	return chosen


static func _choose_choke_wave_indices(total_waves: int, choke_count: int) -> Dictionary:
	var result: Dictionary = {}
	if choke_count <= 0 or total_waves <= 3:
		return result
	# Không bao giờ đặt choke ở 2 giỏ đầu (Warm-up) hoặc giỏ cuối cùng (Về đích thoáng)
	var usable_start := 2
	var usable_end := total_waves - 2
	var span := maxi(1, usable_end - usable_start + 1)
	var step := maxf(2.0, float(span) / float(choke_count))
	var cursor := float(usable_start)
	for _i in range(choke_count):
		var idx := clampi(int(round(cursor)), usable_start, usable_end)
		result[idx] = true
		cursor += step
	return result


static func _shuffle_string_names(arr: Array[StringName], rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


static func _hash_seed(a: int, b: int) -> int:
	var h: int = (a * 1664525 + b * 1013904223 + 374761393) & 0x7FFFFFFF
	h = ((h ^ (h >> 15)) * 2246822519) & 0x7FFFFFFF
	return maxi(1, h)
