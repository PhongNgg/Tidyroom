@tool
class_name LevelSolver
extends RefCounted
## Bộ giải tự động kiểm chứng 100% màn chơi có thể thắng trong giới hạn 5 ô Tray cơ bản
## (tối đa 4 vật cùng lúc — chạm 5/5 là thua ngay khớp 100% Runtime) và 2 giỏ mở (KHÔNG cần Booster).
## Chạy được an toàn trên WorkerThreadPool (thuần RefCounted, không chạm SceneTree).

class SolverResult:
	var solvable: bool = false
	var peak_tray_used: int = 0
	var total_moves: int = 0
	var stuck_category: StringName = &""
	var blocking_culprit_ids: Array[int] = []
	var peak_culprit_ids: Array[int] = []


static func solve(level_data: LevelData, item_defs: Dictionary, existing_graph: OcclusionGraph = null) -> SolverResult:
	var res := SolverResult.new()

	# Kiểm tra bất biến số lượng trước (Exact Conservation)
	if not verify_conservation(level_data):
		return res

	var graph := existing_graph.duplicate_graph() if existing_graph != null else OcclusionGraph.new()
	if existing_graph == null:
		graph.build(level_data.placed_items, item_defs)

	var item_by_id: Dictionary = {}
	for pi in level_data.placed_items:
		item_by_id[pi.instance_id] = pi

	var baskets := BasketController.new()
	baskets.setup(level_data)

	var tray := TrayController.new()
	tray.setup(level_data.base_tray_slots, level_data.base_tray_slots) # Chỉ dùng 5 ô cơ bản!
	# Runtime thua ngay khi tray đạt 5/5 (tray.is_full()), nên giới hạn sống tối đa là base_tray_slots - 1 (= 4)
	var max_live_tray := maxi(1, level_data.base_tray_slots - 1)

	var safety_limit := level_data.placed_items.size() * 3 + 20
	while not baskets.is_all_completed() and res.total_moves < safety_limit:
		# 1. Luôn tự động hút đồ khớp từ Tray lên Giỏ mở trước
		var transferred := _drain_tray_to_baskets(baskets, tray)
		if transferred:
			continue

		# 2. Tìm vật phẩm tự do khớp trực tiếp với giỏ đang mở
		var free_ids := graph.get_all_free_ids()
		var direct_pick := _pick_best_matching_free_item(free_ids, item_by_id, baskets, graph)
		if direct_pick != -1:
			var pi: PlacedItemData = item_by_id[direct_pick]
			var slot_idx := baskets.find_matching_slot(pi.category_id)
			baskets.collect_into_slot(slot_idx)
			graph.remove_item(direct_pick)
			res.total_moves += 1
			if baskets.is_slot_completed(slot_idx):
				baskets.advance_slot(slot_idx)
			continue

		# 3. Không có đồ khớp tự do -> phải nhấc 1 vật đè bỏ vào Holding Tray
		# Nếu đã có >= max_live_tray (4/5), thêm 1 vật không khớp sẽ làm khay đầy 5/5 -> THUA ngay tại runtime!
		if tray.items.size() >= max_live_tray:
			res.solvable = false
			var open_cats := baskets.get_open_categories()
			if not open_cats.is_empty():
				res.stuck_category = open_cats[0]
			res.blocking_culprit_ids = _find_blockers_of_needed_items(item_by_id, baskets, graph)
			return res

		var blocker_pick := _pick_best_blocker_for_tray(free_ids, item_by_id, baskets, graph)
		if blocker_pick == -1:
			res.solvable = false
			return res

		var bpi: PlacedItemData = item_by_id[blocker_pick]
		tray.add_item(bpi.instance_id, bpi.item_id, bpi.category_id)
		if tray.items.size() > res.peak_tray_used:
			res.peak_tray_used = tray.items.size()
			res.peak_culprit_ids = _find_blockers_of_needed_items(item_by_id, baskets, graph)
		graph.remove_item(blocker_pick)
		res.total_moves += 1

	res.solvable = baskets.is_all_completed()
	return res


static func verify_conservation(level_data: LevelData) -> bool:
	var required_counts: Dictionary = {}
	for ord_item in level_data.basket_queue:
		required_counts[ord_item.category_id] = int(required_counts.get(ord_item.category_id, 0)) + ord_item.required_count

	var spawned_counts: Dictionary = {}
	for pi in level_data.placed_items:
		spawned_counts[pi.category_id] = int(spawned_counts.get(pi.category_id, 0)) + 1

	if required_counts.size() != spawned_counts.size():
		return false
	for cid in required_counts.keys():
		if int(spawned_counts.get(cid, 0)) != int(required_counts[cid]):
			return false
	return true


static func _drain_tray_to_baskets(baskets: BasketController, tray: TrayController) -> bool:
	var any_moved := false
	var keep_checking := true
	while keep_checking:
		keep_checking = false
		for st in baskets.slots:
			if not st.is_active() or st.is_full():
				continue
			var pulled := tray.extract_matching_items(st.order.category_id, st.remaining())
			if not pulled.is_empty():
				any_moved = true
				keep_checking = true
				for _entry in pulled:
					baskets.collect_into_slot(st.slot_index)
				if baskets.is_slot_completed(st.slot_index):
					baskets.advance_slot(st.slot_index)
	return any_moved


static func _pick_best_matching_free_item(
	free_ids: Array[int],
	item_by_id: Dictionary,
	baskets: BasketController,
	graph: OcclusionGraph
) -> int:
	var best_id := -1
	var best_score := -999999.0
	for iid in free_ids:
		var pi: PlacedItemData = item_by_id[iid]
		var slot_idx := baskets.find_matching_slot(pi.category_id)
		if slot_idx == -1:
			continue
		var st := baskets.get_slot_state(slot_idx)
		# Ưu tiên: (1) giỏ sắp xong, (2) vật mở khóa được nhiều đồ bên dưới
		var score := float(10 - st.remaining()) * 20.0 + float(graph.get_blocking_children(iid).size()) * 5.0
		if score > best_score:
			best_score = score
			best_id = iid
	return best_id


static func _pick_best_blocker_for_tray(
	free_ids: Array[int],
	item_by_id: Dictionary,
	baskets: BasketController,
	graph: OcclusionGraph
) -> int:
	## Ưu tiên nhấc vật: (1) trực tiếp mở khóa đồ khớp giỏ đang mở,
	## (2) thuộc giỏ sắp xuất hiện ngay kế tiếp (rank nhỏ -> sớm Auto-Transfer),
	## (3) đang đè lên đường dẫn tới đồ cần thiết.
	var open_cats := baskets.get_open_categories()
	var needed_ancestors := _compute_ancestors_of_open_categories(open_cats, item_by_id, graph)

	var best_id := -1
	var best_score := -999999.0
	for iid in free_ids:
		var pi: PlacedItemData = item_by_id[iid]
		var score := 0.0

		# Đánh giá mức độ mở đường cho giỏ đang mở
		var children := graph.get_blocking_children(iid)
		var direct_unlock_needed := 0
		for cid in children:
			var cpi: PlacedItemData = item_by_id[cid]
			if open_cats.has(cpi.category_id):
				direct_unlock_needed += 1
				if graph.get_blockers(cid).size() == 1:
					score += 120.0 # Nhấc xong là lấy được ngay!
				else:
					score += 45.0

		if needed_ancestors.has(iid):
			var dist := int(needed_ancestors[iid])
			score += maxf(10.0, 80.0 - float(dist) * 18.0)

		# Thưởng lớn nếu vật này thuộc giỏ sắp xuất hiện kế tiếp
		var rank := baskets.get_upcoming_category_rank(pi.category_id)
		if rank <= 2:
			score += 35.0 / float(maxi(1, rank))
		elif rank <= 4:
			score += 12.0

		score += float(children.size()) * 3.0 + float(direct_unlock_needed) * 10.0

		if score > best_score:
			best_score = score
			best_id = iid
	return best_id


static func _compute_ancestors_of_open_categories(
	open_cats: Array[StringName],
	item_by_id: Dictionary,
	graph: OcclusionGraph
) -> Dictionary:
	## BFS ngược từ mọi vật đang active thuộc giỏ mở lên các vật đang đè phía trên.
	var distances: Dictionary = {} # iid -> min hops to a needed item
	var queue: Array[int] = []
	for iid in item_by_id.keys():
		if not graph.is_active(int(iid)):
			continue
		var pi: PlacedItemData = item_by_id[iid]
		if open_cats.has(pi.category_id):
			for blocker in graph.get_blockers(int(iid)):
				if not distances.has(blocker):
					distances[blocker] = 1
					queue.append(blocker)
	var head := 0
	while head < queue.size():
		var curr := queue[head]
		head += 1
		var d := int(distances[curr])
		if d >= 5:
			continue
		for upper in graph.get_blockers(curr):
			if not distances.has(upper):
				distances[upper] = d + 1
				queue.append(upper)
	return distances


static func _find_blockers_of_needed_items(
	item_by_id: Dictionary,
	baskets: BasketController,
	graph: OcclusionGraph
) -> Array[int]:
	var culprits: Array[int] = []
	var open_cats := baskets.get_open_categories()
	for iid in item_by_id.keys():
		if not graph.is_active(int(iid)):
			continue
		var pi: PlacedItemData = item_by_id[iid]
		if open_cats.has(pi.category_id) and not graph.is_free(int(iid)):
			culprits.append(int(iid))
	return culprits
