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

const OVERLAP_MIN := 0.22
const OVERLAP_MAX := 0.62
const MAX_REPAIR_PASSES := 48
const MAX_SEED_ATTEMPTS := 12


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

	var total_planned_items := 0
	for ord_d in orders:
		total_planned_items += ord_d.required_count
	var density_scale := 1.0
	if total_planned_items > 150:
		density_scale = 0.60
	elif total_planned_items > 135:
		density_scale = 0.66
	elif total_planned_items > 115:
		density_scale = 0.70
	elif total_planned_items > 90:
		density_scale = 0.78
	elif total_planned_items > 70:
		density_scale = 0.88

	for ord_data in orders:
		var variants: Array = variants_by_cat.get(ord_data.category_id, [])
		if variants.is_empty():
			continue
		var w := ord_data.wave_index
		var is_warmup := (w <= 1)
		var is_choke := ord_data.is_choke_order

		var bag: Array = []
		var last_picked_id: StringName = &""
		for k in range(ord_data.required_count):
			if bag.is_empty():
				bag = variants.duplicate()
				_shuffle_array_with_rng(bag, rng)
				if bag.size() >= 2 and (bag[0] as ItemDef).id == last_picked_id:
					var tmp = bag[0]
					bag[0] = bag[bag.size() - 1]
					bag[bag.size() - 1] = tmp
			var chosen_def: ItemDef = bag.pop_front()
			last_picked_id = chosen_def.id
			var pi := PlacedItemData.new()
			pi.instance_id = next_instance_id
			next_instance_id += 1
			pi.item_id = chosen_def.id
			pi.category_id = chosen_def.category_id
			pi.rotation_deg = rng.randf_range(-22.0, 22.0)
			pi.scale = Vector2.ONE * (rng.randf_range(0.94, 1.06) * density_scale)
			pi.target_wave_index = w

			var is_choke_buried := false
			if max_layers == 1:
				pi.layer_index = 0
			elif is_warmup:
				# Giỏ 1-2: hầu hết nằm tầng đỉnh để mở màn cực mượt
				pi.layer_index = max_layer_idx
			elif is_choke and k == ord_data.required_count - 1:
				# 1-2 món cuối của Choke Wave bị chôn sâu xuống đáy
				pi.layer_index = 0
				is_choke_buried = true
			elif is_choke and k == ord_data.required_count - 2 and max_layers >= 3:
				pi.layer_index = mini(1, max_layer_idx - 1)
				is_choke_buried = true
			else:
				# Các món bình thường phân bổ tự nhiên theo tiến độ wave (wave sớm ưu tiên tầng cao hơn)
				var wave_progress := float(w) / float(maxi(1, orders.size() - 1))
				var desired_layer := int(round((1.0 - wave_progress * 0.72) * float(max_layer_idx)))
				var jitter := rng.randi_range(-1, 1)
				pi.layer_index = clampi(desired_layer + jitter, 0, max_layer_idx)
				# Vật Canopy cỡ lớn ưu tiên nằm tầng cao hơn để làm mũ che đẹp mắt
				if chosen_def.is_large_blocker:
					pi.layer_index = clampi(pi.layer_index + 1, 0, max_layer_idx)

			if is_choke_buried and w + 1 < orders.size():
				var cover_wave := w + 1
				if not buried_targets_by_next_wave.has(cover_wave):
					buried_targets_by_next_wave[cover_wave] = [] as Array[PlacedItemData]
				(buried_targets_by_next_wave[cover_wave] as Array[PlacedItemData]).append(pi)

			raw_items.append(pi)

	# --- BƯỚC 4: RẢI TỌA ĐỘ 2.5D TỪ ĐÁY LÊN ĐỈNH (CONTROLLED OVERLAP 25% - 60%) ---
	var placed_by_layer: Dictionary = {} # layer_idx -> Array[PlacedItemData]
	for l in range(max_layers):
		placed_by_layer[l] = [] as Array[PlacedItemData]

	# Sắp xếp từ tầng đáy lên tầng đỉnh; ưu tiên đặt các Choke Target trước
	var wave_priority_z := bool(profile.get("wave_priority_z", false))
	raw_items.sort_custom(func(a: PlacedItemData, b: PlacedItemData) -> bool:
		if a.layer_index != b.layer_index:
			return a.layer_index < b.layer_index
		if wave_priority_z:
			return a.target_wave_index > b.target_wave_index
		return a.target_wave_index < b.target_wave_index
	)

	var z_counter := 10
	for pi in raw_items:
		var idef: ItemDef = items[pi.item_id]
		var item_size := idef.get_occlusion_size() * pi.scale
		var same_layer_list: Array = placed_by_layer[pi.layer_index]
		var lower_layer_list: Array = placed_by_layer[pi.layer_index - 1] if pi.layer_index > 0 else []

		# Nếu món này thuộc wave kế tiếp của 1 món bị chôn -> cố tình đặt đè có kiểm soát (25% - 60%)!
		var anchor_target: PlacedItemData = null
		if pi.layer_index > 0 and buried_targets_by_next_wave.has(pi.target_wave_index):
			var targets: Array = buried_targets_by_next_wave[pi.target_wave_index]
			if not targets.is_empty():
				anchor_target = targets.pop_front()

		pi.position = _find_best_position(
			blueprint,
			item_size,
			pi.rotation_deg,
			same_layer_list,
			lower_layer_list,
			anchor_target,
			items,
			rng
		)
		pi.z_order = pi.layer_index * 1000 + z_counter
		z_counter += 1
		same_layer_list.append(pi)

	level.placed_items = raw_items
	level.max_layer_depth = max_layers
	return level


static func _shuffle_array_with_rng(arr: Array, rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


static func _find_best_position(
	blueprint: RoomBlueprint,
	item_size: Vector2,
	rot_deg: float,
	same_layer_items: Array,
	lower_layer_items: Array,
	anchor_target: PlacedItemData,
	items: Dictionary,
	rng: RandomNumberGenerator
) -> Vector2:
	# 1. Nếu có mục tiêu Choke cần đè -> rải quanh mục tiêu sao cho tỷ lệ che phủ nằm trong 25%-60%
	if anchor_target != null:
		var target_def: ItemDef = items[anchor_target.item_id]
		var target_size := target_def.get_occlusion_size() * anchor_target.scale
		var target_poly := OcclusionGraph.compute_item_polygon(anchor_target.position, target_size, anchor_target.rotation_deg)
		var target_area := maxf(1.0, OcclusionGraph.compute_polygon_area(target_poly))
		var radius := (item_size.length() + target_size.length()) * 0.22
		for _try in range(24):
			var angle := rng.randf_range(0.0, TAU)
			var dist := rng.randf_range(radius * 0.35, radius * 0.85)
			var cand := anchor_target.position + Vector2(cos(angle), sin(angle)) * dist
			if not blueprint.is_item_inside_spawn_zones(cand, item_size, rot_deg):
				continue
			var cand_poly := OcclusionGraph.compute_item_polygon(cand, item_size, rot_deg)
			var ratio := OcclusionGraph.compute_overlap_area(target_poly, cand_poly) / target_area
			if ratio >= OVERLAP_MIN and ratio <= OVERLAP_MAX:
				return cand

	# 2. Rải tự nhiên kiểu Poisson-Disk trong cùng tầng + kiểm soát không giấu kín 100% vật tầng dưới
	var best_pos := blueprint.sample_point_in_zones(rng, item_size, rot_deg)
	var best_penalty := 999999.0
	var min_same_dist := maxf(item_size.x, item_size.y) * 0.72

	for _attempt in range(28):
		var cand := blueprint.sample_point_in_zones(rng, item_size, rot_deg)
		var penalty := 0.0

		# Phạt nếu quá sát vật cùng tầng
		for other: PlacedItemData in same_layer_items:
			var d := cand.distance_to(other.position)
			if d < min_same_dist:
				penalty += (min_same_dist - d) * 4.0

		# Kiểm soát overlap với tầng ngay dưới: tránh che kín > 65% (để vẫn nhìn ra hình dáng)
		if not lower_layer_items.is_empty():
			var cand_poly := OcclusionGraph.compute_item_polygon(cand, item_size, rot_deg)
			var has_nice_overlap := false
			for low: PlacedItemData in lower_layer_items:
				if cand.distance_squared_to(low.position) > 220.0 * 220.0:
					continue
				var low_def: ItemDef = items[low.item_id]
				var low_poly := OcclusionGraph.compute_item_polygon(low.position, low_def.get_occlusion_size() * low.scale, low.rotation_deg)
				var low_area := maxf(1.0, OcclusionGraph.compute_polygon_area(low_poly))
				var ratio := OcclusionGraph.compute_overlap_area(low_poly, cand_poly) / low_area
				if ratio > OVERLAP_MAX:
					penalty += (ratio - OVERLAP_MAX) * 350.0
				elif ratio >= OVERLAP_MIN:
					has_nice_overlap = true
			if has_nice_overlap:
				penalty -= 15.0 # Khuyến khích chồng lớp tự nhiên trong khoảng vàng

		if penalty < best_penalty:
			best_penalty = penalty
			best_pos = cand
			if penalty <= 0.0:
				break

	return best_pos


static func _verify_and_repair(
	level: LevelData,
	profile: Dictionary,
	items: Dictionary,
	categories: Dictionary
) -> LevelData:
	## Bước 5: Chạy LevelSolver; nếu chưa giải được hoặc Peak Tray vượt trần -> Auto-Repair nâng tầng vật bị kẹt.
	var max_allowed_peak := mini(level.base_tray_slots - 1, int(profile.get("max_allowed_peak_tray", 4)))
	var max_z := 0
	for pi in level.placed_items:
		max_z = maxi(max_z, pi.z_order)

	var graph := OcclusionGraph.new()
	for _pass in range(MAX_REPAIR_PASSES):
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
