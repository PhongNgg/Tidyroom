@tool
class_name TrayController
extends RefCounted
## Quản lý Khay chứa tạm (5 ô mở + 2 ô khóa Unlock) và Hộp Vàng Cất Tạm (Overflow Box).
## Khi Play On (Clear 1 hoặc 3 slots), đồ được chuyển sang Overflow Box thay vì xóa mất,
## đảm bảo 100% bất biến số lượng và vẫn tự động bay lên Giỏ khi Giỏ tương ứng xuất hiện!

class TrayEntry:
	var instance_id: int = 0
	var item_id: StringName = &""
	var category_id: StringName = &""

	func to_dict() -> Dictionary:
		return {
			"instance_id": instance_id,
			"item_id": item_id,
			"category_id": category_id,
		}


var unlocked_slots: int = 5
var max_slots: int = 7
var items: Array[TrayEntry] = []
var overflow_items: Array[TrayEntry] = []


func setup(base_slots: int = 5, total_max_slots: int = 7) -> void:
	unlocked_slots = base_slots
	max_slots = total_max_slots
	items.clear()
	overflow_items.clear()


func can_accept() -> bool:
	return items.size() < unlocked_slots


func is_full() -> bool:
	return items.size() >= unlocked_slots


func is_one_slot_left() -> bool:
	return items.size() == unlocked_slots - 1


func add_item(instance_id: int, item_id: StringName, category_id: StringName) -> int:
	if not can_accept():
		return -1
	var entry := TrayEntry.new()
	entry.instance_id = instance_id
	entry.item_id = item_id
	entry.category_id = category_id
	items.append(entry)
	return items.size() - 1


func unlock_extra_slot() -> bool:
	if unlocked_slots >= max_slots:
		return false
	unlocked_slots += 1
	return true


func can_unlock_more_slots() -> bool:
	return unlocked_slots < max_slots


func extract_matching_items(category_id: StringName, max_count: int) -> Array[Dictionary]:
	## Quét ưu tiên Overflow Box trước, rồi đến Holding Tray để Auto-Transfer lên Giỏ mới.
	var extracted: Array[Dictionary] = []
	if max_count <= 0:
		return extracted

	# 1. Rút từ Overflow Box (Hộp Vàng) trước
	var i := 0
	while i < overflow_items.size() and extracted.size() < max_count:
		if overflow_items[i].category_id == category_id:
			var e := overflow_items[i]
			overflow_items.remove_at(i)
			extracted.append({
				"source": "overflow",
				"source_index": 0,
				"instance_id": e.instance_id,
				"item_id": e.item_id,
				"category_id": e.category_id,
			})
		else:
			i += 1

	# 2. Rút từ Holding Tray
	var j := 0
	while j < items.size() and extracted.size() < max_count:
		if items[j].category_id == category_id:
			var e := items[j]
			items.remove_at(j)
			extracted.append({
				"source": "tray",
				"source_index": j,
				"instance_id": e.instance_id,
				"item_id": e.item_id,
				"category_id": e.category_id,
			})
		else:
			j += 1

	return extracted


func clear_slots_to_overflow(slot_count: int) -> Array[TrayEntry]:
	## Dùng cho Play On (Clear 3 slots hoặc Clear 1 slot): chuyển đồ từ Tray sang Hộp Vàng.
	var moved: Array[TrayEntry] = []
	var to_move := mini(slot_count, items.size())
	for _k in range(to_move):
		# Lấy từ đầu khay (FIFO - đồ đã chờ lâu nhất)
		var entry: TrayEntry = items.pop_front()
		overflow_items.append(entry)
		moved.append(entry)
	return moved


func has_item(instance_id: int) -> bool:
	for e in items:
		if e.instance_id == instance_id:
			return true
	return false


func remove_item_by_instance_id(instance_id: int) -> Dictionary:
	for i in range(items.size()):
		if items[i].instance_id == instance_id:
			var e := items[i]
			items.remove_at(i)
			return {
				"removed": true,
				"slot_index": i,
				"entry": e.to_dict(),
			}
	return {"removed": false}


func serialize_state() -> Dictionary:
	var item_arr: Array[Dictionary] = []
	for e in items:
		item_arr.append({
			"instance_id": e.instance_id,
			"item_id": String(e.item_id),
			"category_id": String(e.category_id),
		})
	var ov_arr: Array[Dictionary] = []
	for e in overflow_items:
		ov_arr.append({
			"instance_id": e.instance_id,
			"item_id": String(e.item_id),
			"category_id": String(e.category_id),
		})
	return {
		"unlocked_slots": unlocked_slots,
		"items": item_arr,
		"overflow_items": ov_arr,
	}


func restore_state(state: Dictionary) -> void:
	unlocked_slots = clampi(int(state.get("unlocked_slots", 5)), 1, max_slots)
	items.clear()
	overflow_items.clear()
	var saved_items: Variant = state.get("items", [])
	if saved_items is Array:
		for raw in (saved_items as Array):
			if raw is Dictionary:
				var d := raw as Dictionary
				var e := TrayEntry.new()
				e.instance_id = int(d.get("instance_id", 0))
				e.item_id = StringName(String(d.get("item_id", "")))
				e.category_id = StringName(String(d.get("category_id", "")))
				items.append(e)
	var saved_ov: Variant = state.get("overflow_items", [])
	if saved_ov is Array:
		for raw in (saved_ov as Array):
			if raw is Dictionary:
				var d := raw as Dictionary
				var e := TrayEntry.new()
				e.instance_id = int(d.get("instance_id", 0))
				e.item_id = StringName(String(d.get("item_id", "")))
				e.category_id = StringName(String(d.get("category_id", "")))
				overflow_items.append(e)


func get_total_held_count() -> int:
	return items.size() + overflow_items.size()


func get_snapshot() -> Dictionary:
	var item_dicts: Array[Dictionary] = []
	for e in items:
		item_dicts.append(e.to_dict())
	return {
		"unlocked_slots": unlocked_slots,
		"max_slots": max_slots,
		"items": item_dicts,
		"overflow_count": overflow_items.size(),
		"is_one_slot_left": is_one_slot_left(),
		"is_full": is_full(),
	}
