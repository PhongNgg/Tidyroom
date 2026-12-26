@tool
class_name HintSystem
extends RefCounted
## Hệ thống Auto-Hint thông minh: nếu người chơi đứng yên quá IDLE_SECONDS (8s)
## và bật Auto-Hint trong Cài đặt, tự động trỏ bàn tay + phát sáng gợi ý vào đồ vật tốt nhất.

const IDLE_SECONDS := 8.0

var idle_timer: float = 0.0
var hint_active_item_id: int = -1


func reset_idle() -> void:
	idle_timer = 0.0
	hint_active_item_id = -1


func tick(delta: float, hints_enabled: bool, can_hint: bool) -> bool:
	if not hints_enabled or not can_hint:
		return false
	if hint_active_item_id != -1:
		return false
	idle_timer += delta
	if idle_timer < IDLE_SECONDS:
		return false
	# A position with no safe suggestion should not be searched every frame.
	idle_timer = 0.0
	return true


func find_best_hint_item(
	item_by_id: Dictionary,
	baskets: BasketController,
	graph: OcclusionGraph,
	allow_tray_pick: bool = true
) -> int:
	var free_ids := graph.get_all_free_ids()
	if free_ids.is_empty():
		return -1
	# 1. Ưu tiên tuyệt đối: vật tự do khớp giỏ đang mở
	var direct := LevelSolver._pick_best_matching_free_item(free_ids, item_by_id, baskets, graph)
	if direct != -1:
		hint_active_item_id = direct
		return direct
	if not allow_tray_pick:
		return -1
	# 2. Nếu mọi đồ cần đều bị đè -> gợi ý vật đè tốt nhất cần nhấc vào Tray
	var blocker := LevelSolver._pick_best_blocker_for_tray(free_ids, item_by_id, baskets, graph)
	hint_active_item_id = blocker
	return blocker
