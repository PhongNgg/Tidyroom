@tool
class_name DifficultyCalculator
extends RefCounted
## Hệ thống phân loại màn chơi & độ khó theo phương pháp Playliner / Playlinear Sawtooth.
## - Lv 1..5: Onboarding FTUE (micro-sawtooth, dạy từng cơ chế, Lv 1 không thể thua).
## - Lv 6..∞: Chu kỳ Sawtooth 10 màn lặp vô tận kết hợp trần tăng logarit nhẹ.

const SAWTOOTH_CYCLE: Array[LevelData.DifficultyTier] = [
	LevelData.DifficultyTier.NORMAL,     # +1 (Lv 6, 16, 26...)
	LevelData.DifficultyTier.NORMAL,     # +2
	LevelData.DifficultyTier.NORMAL,     # +3 (Normal+)
	LevelData.DifficultyTier.HARD,       # +4 (Đỉnh 1)
	LevelData.DifficultyTier.RELIEF,     # +5 (Xả hơi / Bonus)
	LevelData.DifficultyTier.NORMAL,     # +6
	LevelData.DifficultyTier.NORMAL,     # +7 (Normal+)
	LevelData.DifficultyTier.HARD,       # +8 (Đỉnh 2)
	LevelData.DifficultyTier.RELIEF,     # +9 (Đệm trước Boss)
	LevelData.DifficultyTier.SUPER_HARD, # +10 (Đỉnh chương)
]


# Deterministic Fisher-Yates, mirrored in tools/bake_starter_levels.py.
# Keep the five tutorial rooms fixed. No shared RNG or play history required.
static func _room_order(block: int) -> Array:
	var order := range(10)
	var start := 5 if block == 0 else 0
	var state := 20261222 + block % 1000000000
	for i in range(9, start, -1):
		state = (state * 48271) % 2147483647
		var j := start + state % (i - start + 1)
		var tmp: int = order[i]
		order[i] = order[j]
		order[j] = tmp
	return order


static func _room_index(lv: int) -> int:
	var block := (lv - 1) / 10
	var slot := (lv - 1) % 10
	var order := _room_order(block)
	# Swap the last two slots if the next block opens with the same room.
	if slot >= 8 and order[9] == _room_order(block + 1)[0]:
		slot = 17 - slot
	return order[slot]


static func get_playliner_profile(level_number: int) -> Dictionary:
	## Trả về bộ tham số sinh phòng chuẩn Playliner cho bất kỳ màn chơi nào (1 -> ∞).
	var lv := maxi(1, level_number)

	# --- PHA 1: ONBOARDING FTUE (Lv 1 - Lv 5, dày đặc ngay từ Màn 3) ---
	if lv <= 5:
		match lv:
			1:
				return {
					"level_number": 1,
					"tier": LevelData.DifficultyTier.ONBOARDING,
					"room_index": 0, # Study Desk
					"category_count": 8,
					"items_per_order_min": 4,
					"items_per_order_max": 5,
					"max_layers": 1,
					"choke_nodes": 0,
					"confusion_pairs": 0,
					"burial_ratio_target": 0.0,
					"max_allowed_peak_tray": 1,
					"tutorial_step_type": "tap_basic",
				}
			2:
				return {
					"level_number": 2,
					"tier": LevelData.DifficultyTier.ONBOARDING,
					"room_index": 1, # Cozy Kitchen
					"category_count": 12,
					"items_per_order_min": 5,
					"items_per_order_max": 5,
					"max_layers": 2,
					"choke_nodes": 1,
					"confusion_pairs": 0,
					"burial_ratio_target": 0.18,
					"max_allowed_peak_tray": 2,
					"tutorial_step_type": "occlusion_zoom",
				}
			3:
				return {
					"level_number": 3,
					"tier": LevelData.DifficultyTier.ONBOARDING,
					"room_index": 2, # Living Room (bắt đầu mật độ dày đặc!)
					"category_count": 22,
					"items_per_order_min": 6,
					"items_per_order_max": 6,
					"max_layers": 3,
					"choke_nodes": 1,
					"confusion_pairs": 1,
					"burial_ratio_target": 0.25,
					"max_allowed_peak_tray": 3,
					"tutorial_step_type": "tray_autotransfer",
				}
			4:
				return {
					"level_number": 4,
					"tier": LevelData.DifficultyTier.ONBOARDING,
					"room_index": 3, # Mini Cafe
					"category_count": 24,
					"items_per_order_min": 6,
					"items_per_order_max": 7,
					"max_layers": 3,
					"choke_nodes": 1,
					"confusion_pairs": 1,
					"burial_ratio_target": 0.24,
					"max_allowed_peak_tray": 3,
					"tutorial_step_type": "boosters_intro",
				}
			_:
				return {
					"level_number": 5,
					"tier": LevelData.DifficultyTier.ONBOARDING,
					"room_index": 4, # Bedroom Nook
					"category_count": 25,
					"items_per_order_min": 6,
					"items_per_order_max": 7,
					"max_layers": 3,
					"choke_nodes": 2,
					"confusion_pairs": 2,
					"burial_ratio_target": 0.30,
					"max_allowed_peak_tray": 3,
					"tutorial_step_type": "graduation",
				}

	# --- PHA 2: ENDLESS PLAYLINER SAWTOOTH (Lv 6 -> ∞) ---
	var offset := lv - 6
	var cycle_index := offset / 10 # 0, 1, 2...
	var pos_in_cycle := offset % 10
	var tier: LevelData.DifficultyTier = SAWTOOTH_CYCLE[pos_in_cycle]

	# Tăng trần nhẹ theo logarit để màn 50, 100, 500 khó dần nhưng không bao giờ quá tải mobile
	var progression_bonus := minf(1.0, log(float(cycle_index + 1)) / log(12.0))
	var room_idx := _room_index(lv)

	match tier:
		LevelData.DifficultyTier.NORMAL:
			var ramp := 1 if (pos_in_cycle == 2 or pos_in_cycle == 6) else 0
			return {
				"level_number": lv,
				"tier": tier,
				"room_index": room_idx,
				"category_count": 25 + ramp * 2 + int(round(progression_bonus * 4.0)),
				"items_per_order_min": 6,
				"items_per_order_max": 7,
				"max_layers": 3 + ramp,
				"choke_nodes": 2 + ramp,
				"confusion_pairs": 1 + ramp + int(round(progression_bonus * 2.0)),
				"burial_ratio_target": 0.30 + ramp * 0.08 + progression_bonus * 0.06,
				"max_allowed_peak_tray": 4,
				"tutorial_step_type": "",
			}
		LevelData.DifficultyTier.HARD:
			return {
				"level_number": lv,
				"tier": tier,
				"room_index": room_idx,
				"category_count": 30 + int(round(progression_bonus * 5.0)),
				"items_per_order_min": 6,
				"items_per_order_max": 8,
				"max_layers": 5,
				"choke_nodes": 4,
				"confusion_pairs": 3 + int(round(progression_bonus * 2.0)),
				"burial_ratio_target": 0.50 + progression_bonus * 0.08,
				"max_allowed_peak_tray": 4,
				"tutorial_step_type": "",
			}
		LevelData.DifficultyTier.SUPER_HARD:
			return {
				"level_number": lv,
				"tier": tier,
				"room_index": room_idx,
				"category_count": 34 + int(round(progression_bonus * 6.0)),
				"items_per_order_min": 7,
				"items_per_order_max": 8,
				"max_layers": 6,
				"choke_nodes": 5,
				"confusion_pairs": 5 + int(round(progression_bonus * 2.0)),
				"burial_ratio_target": 0.62 + progression_bonus * 0.08,
				"max_allowed_peak_tray": 4,
				"tutorial_step_type": "",
			}
		_: # RELIEF / BONUS
			return {
				"level_number": lv,
				"tier": LevelData.DifficultyTier.RELIEF,
				"room_index": room_idx,
				"category_count": 22 + int(round(progression_bonus * 3.0)),
				"items_per_order_min": 6,
				"items_per_order_max": 6,
				"max_layers": 2,
				"choke_nodes": 1,
				"confusion_pairs": 0,
				"burial_ratio_target": 0.16,
				"max_allowed_peak_tray": 2,
				"tutorial_step_type": "",
			}


static func compute_difficulty_index(
	level_data: LevelData,
	graph: OcclusionGraph,
	solver_peak_tray: int,
	categories: Dictionary
) -> float:
	## DI = 0.25 * N_items + 0.25 * D_burial + 0.20 * S_similarity + 0.30 * P_tray_peak (thang 0..100)
	var n_items_score := clampf(float(level_data.placed_items.size()) / 280.0, 0.0, 1.0) * 100.0
	var burial_score := clampf(graph.get_buried_ratio() / 0.75, 0.0, 1.0) * 100.0

	# Tính mật độ cặp tương đồng hình dáng cùng xuất hiện trong màn
	var present_cats: Dictionary = {}
	for ord_item in level_data.basket_queue:
		present_cats[ord_item.category_id] = true
	var pair_hits := 0
	for cid in present_cats.keys():
		var cdef: CategoryDef = categories.get(cid, null)
		if cdef == null:
			continue
		for partner in cdef.confusion_partner_ids:
			if present_cats.has(partner):
				pair_hits += 1
	var unique_pairs := float(pair_hits) * 0.5
	var similarity_score := clampf(unique_pairs / 6.0, 0.0, 1.0) * 100.0

	var peak_score := clampf(float(solver_peak_tray) / float(maxi(1, level_data.base_tray_slots)), 0.0, 1.0) * 100.0
	return snappedf(0.25 * n_items_score + 0.25 * burial_score + 0.20 * similarity_score + 0.30 * peak_score, 0.1)
