@tool
class_name BasketController
extends RefCounted
## Quản lý 3 ô giỏ chứa (2 mở mặc định + 1 khóa Unlock), hàng đợi BasketQueue,
## Fill Booster và kiểm tra hoàn thành toàn bộ màn chơi.

class BasketSlotState:
	var slot_index: int = 0
	var unlocked: bool = false
	var order: BasketOrderData = null
	var collected: int = 0

	func is_active() -> bool:
		return unlocked and order != null

	func is_full() -> bool:
		return order != null and collected >= order.required_count

	func remaining() -> int:
		if order == null:
			return 0
		return maxi(0, order.required_count - collected)

	func to_dict() -> Dictionary:
		return {
			"slot_index": slot_index,
			"unlocked": unlocked,
			"has_order": order != null,
			"category_id": order.category_id if order != null else &"",
			"display_name": order.display_name if order != null else "",
			"collected": collected,
			"required": order.required_count if order != null else 0,
			"wave_index": order.wave_index if order != null else -1,
		}


var slots: Array[BasketSlotState] = []
var _queue: Array[BasketOrderData] = []
var _queue_cursor: int = 0
var free_fills_remaining: int = 1


func setup(level_data: LevelData, bonus_free_fills: int = 0) -> void:
	slots.clear()
	_queue.clear()
	_queue_cursor = 0
	free_fills_remaining = 1 + maxi(0, bonus_free_fills)

	for ord_data in level_data.basket_queue:
		_queue.append(ord_data)

	for i in range(level_data.max_baskets):
		var st := BasketSlotState.new()
		st.slot_index = i
		st.unlocked = (i < level_data.initial_open_baskets)
		slots.append(st)

	for st in slots:
		if st.unlocked:
			_assign_next_order(st)


func find_matching_slot(category_id: StringName) -> int:
	## Ưu tiên giỏ gần hoàn thành nhất nếu có cùng danh mục.
	var best_idx := -1
	var best_remaining := 999999
	for st in slots:
		if st.is_active() and not st.is_full() and st.order.category_id == category_id:
			var rem := st.remaining()
			if rem < best_remaining:
				best_remaining = rem
				best_idx = st.slot_index
	return best_idx


func collect_into_slot(slot_index: int) -> bool:
	if slot_index < 0 or slot_index >= slots.size():
		return false
	var st := slots[slot_index]
	if not st.is_active() or st.is_full():
		return false
	st.collected += 1
	return true


func is_slot_completed(slot_index: int) -> bool:
	if slot_index < 0 or slot_index >= slots.size():
		return false
	return slots[slot_index].is_full()


func advance_slot(slot_index: int) -> BasketOrderData:
	## Đẩy giỏ đã hoàn thành đi và nạp giỏ kế tiếp từ hàng đợi (trả về đơn mới hoặc null).
	if slot_index < 0 or slot_index >= slots.size():
		return null
	var st := slots[slot_index]
	st.order = null
	st.collected = 0
	return _assign_next_order(st)


func has_pending_orders() -> bool:
	return _queue_cursor < _queue.size()


func can_unlock_extra_basket() -> bool:
	if not has_pending_orders():
		return false
	for st in slots:
		if not st.unlocked:
			return true
	return false


func unlock_extra_basket() -> int:
	## Mở khóa giỏ thứ 3 và nạp ngay đơn hàng kế tiếp. Trả về slot_index vừa mở hoặc -1.
	if not has_pending_orders():
		return -1
	for st in slots:
		if not st.unlocked:
			st.unlocked = true
			_assign_next_order(st)
			return st.slot_index
	return -1


func get_slot_state(slot_index: int) -> BasketSlotState:
	if slot_index < 0 or slot_index >= slots.size():
		return null
	return slots[slot_index]


func get_open_categories() -> Array[StringName]:
	var cats: Array[StringName] = []
	for st in slots:
		if st.is_active() and not st.is_full():
			cats.append(st.order.category_id)
	return cats


func get_upcoming_category_rank(category_id: StringName) -> int:
	## Dùng cho Solver: trả về khoảng cách (0 = đang mở, 1 = sắp ra ngay, 999 = rất xa).
	for st in slots:
		if st.is_active() and st.order.category_id == category_id:
			return 0
	for i in range(_queue_cursor, _queue.size()):
		if _queue[i].category_id == category_id:
			return (i - _queue_cursor) + 1
	return 999


func get_completed_order_count() -> int:
	var active_count := 0
	for st in slots:
		if st.order != null:
			active_count += 1
	return _queue_cursor - active_count


func get_total_order_count() -> int:
	return _queue.size()


func is_all_completed() -> bool:
	if _queue_cursor < _queue.size():
		return false
	for st in slots:
		if st.order != null and not st.is_full():
			return false
	return true


func get_snapshot() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for st in slots:
		out.append(st.to_dict())
	return out


func serialize_state() -> Dictionary:
	var slot_arr: Array[Dictionary] = []
	for st in slots:
		var q_idx := -1
		if st.order != null:
			q_idx = _queue.find(st.order)
		slot_arr.append({
			"unlocked": st.unlocked,
			"order_idx": q_idx,
			"collected": st.collected,
		})
	return {
		"queue_cursor": _queue_cursor,
		"free_fills_remaining": free_fills_remaining,
		"slots": slot_arr,
	}


func restore_state(state: Dictionary) -> bool:
	var saved_slots: Variant = state.get("slots", [])
	if not (saved_slots is Array) or (saved_slots as Array).size() != slots.size():
		return false
	_queue_cursor = clampi(int(state.get("queue_cursor", 0)), 0, _queue.size())
	free_fills_remaining = maxi(0, int(state.get("free_fills_remaining", 1)))
	var arr := saved_slots as Array
	for i in range(slots.size()):
		if not (arr[i] is Dictionary):
			return false
		var d := arr[i] as Dictionary
		var st := slots[i]
		st.unlocked = bool(d.get("unlocked", i < 2))
		var q_idx := int(d.get("order_idx", -1))
		if q_idx >= 0 and q_idx < _queue.size():
			st.order = _queue[q_idx]
			st.collected = clampi(int(d.get("collected", 0)), 0, st.order.required_count)
		else:
			st.order = null
			st.collected = 0
	return true


func _assign_next_order(st: BasketSlotState) -> BasketOrderData:
	if _queue_cursor >= _queue.size():
		st.order = null
		st.collected = 0
		return null
	st.order = _queue[_queue_cursor]
	st.collected = 0
	_queue_cursor += 1
	return st.order
