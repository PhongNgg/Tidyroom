@tool
class_name OcclusionGraph
extends RefCounted
## Đồ thị che khuất (DAG) cho các vật thể xếp chồng 2.5D.
## - Tính trước 1 lần khi load màn bằng AABB broadphase + Geometry2D.intersect_polygons().
## - Cập nhật cực nhanh O(deg) mỗi khi người chơi nhặt 1 vật thể.

const DEFAULT_OCCLUSION_RATIO := 0.15

var _blocked_by: Dictionary = {}   # int -> Array[int]
var _blocking: Dictionary = {}     # int -> Array[int]
var _active_ids: Dictionary = {}   # int -> bool
var _item_polys: Dictionary = {}   # int -> PackedVector2Array
var _item_areas: Dictionary = {}   # int -> float
var _item_aabbs: Dictionary = {}   # int -> Rect2
var _item_z: Dictionary = {}       # int -> int


func build(placed_items: Array[PlacedItemData], item_defs: Dictionary, occlusion_ratio: float = DEFAULT_OCCLUSION_RATIO) -> void:
	_blocked_by.clear()
	_blocking.clear()
	_active_ids.clear()
	_item_polys.clear()
	_item_areas.clear()
	_item_aabbs.clear()
	_item_z.clear()

	# 1. Dựng đa giác hitbox xoay cho từng vật phẩm
	var sorted_items: Array[PlacedItemData] = placed_items.duplicate()
	sorted_items.sort_custom(func(a: PlacedItemData, b: PlacedItemData) -> bool:
		return a.z_order < b.z_order
	)

	for item: PlacedItemData in sorted_items:
		var iid := item.instance_id
		_active_ids[iid] = true
		_blocked_by[iid] = [] as Array[int]
		_blocking[iid] = [] as Array[int]
		_item_z[iid] = item.z_order

		var def: ItemDef = item_defs.get(item.item_id, null)
		var size := def.get_occlusion_size() if def != null else Vector2(92.0, 92.0)
		var poly := compute_item_polygon_for_id(item.item_id, item.position, size, item.scale, item.rotation_deg)
		_item_polys[iid] = poly
		_item_areas[iid] = maxf(1.0, compute_polygon_area(poly))
		_item_aabbs[iid] = compute_polygon_aabb(poly)

	# 2. Quét các cặp (lower, upper) theo z_order tăng dần
	var n := sorted_items.size()
	for i in range(n):
		var lower_id := sorted_items[i].instance_id
		var lower_aabb: Rect2 = _item_aabbs[lower_id]
		var lower_poly: PackedVector2Array = _item_polys[lower_id]
		var lower_area: float = _item_areas[lower_id]

		for j in range(i + 1, n):
			var upper_id := sorted_items[j].instance_id
			if _item_z[upper_id] <= _item_z[lower_id]:
				continue
			var upper_aabb: Rect2 = _item_aabbs[upper_id]
			if not lower_aabb.intersects(upper_aabb):
				continue

			var overlap := compute_overlap_area(lower_poly, _item_polys[upper_id])
			if overlap / lower_area >= occlusion_ratio:
				(_blocked_by[lower_id] as Array[int]).append(upper_id)
				(_blocking[upper_id] as Array[int]).append(lower_id)


func is_active(instance_id: int) -> bool:
	return _active_ids.get(instance_id, false)


func is_free(instance_id: int) -> bool:
	if not is_active(instance_id):
		return false
	var blockers: Array = _blocked_by.get(instance_id, [])
	return blockers.is_empty()


func is_blocking_any(instance_id: int) -> bool:
	if not is_active(instance_id):
		return false
	var children: Array = _blocking.get(instance_id, [])
	for cid in children:
		if is_active(int(cid)):
			return true
	return false


func get_blockers(instance_id: int) -> Array[int]:
	var out: Array[int] = []
	var raw: Array = _blocked_by.get(instance_id, [])
	for id_val in raw:
		out.append(int(id_val))
	return out


func get_blocking_children(instance_id: int) -> Array[int]:
	var out: Array[int] = []
	var raw: Array = _blocking.get(instance_id, [])
	for id_val in raw:
		out.append(int(id_val))
	return out


func get_item_polygon(instance_id: int) -> PackedVector2Array:
	return _item_polys.get(instance_id, PackedVector2Array())


func get_all_free_ids() -> Array[int]:
	var result: Array[int] = []
	for iid in _active_ids.keys():
		if _active_ids[iid] and (_blocked_by[iid] as Array).is_empty():
			result.append(int(iid))
	return result


func remove_item(instance_id: int) -> Array[int]:
	## Gỡ vật phẩm khỏi đồ thị và trả về danh sách các vật bên dưới vừa trở nên tự do.
	var newly_freed: Array[int] = []
	if not is_active(instance_id):
		return newly_freed
	_active_ids[instance_id] = false

	# Gỡ liên kết ở các vật nằm trên (nếu gọi Fill hút đồ đang chôn dưới sâu)
	var upper_list: Array = _blocked_by.get(instance_id, []).duplicate()
	for upper_id in upper_list:
		if _blocking.has(upper_id):
			(_blocking[upper_id] as Array).erase(instance_id)
	_blocked_by[instance_id] = [] as Array[int]

	# Gỡ liên kết ở các vật nằm dưới
	var children: Array = _blocking.get(instance_id, []).duplicate()
	for child_id in children:
		if not is_active(int(child_id)):
			continue
		var child_blockers: Array = _blocked_by[child_id]
		child_blockers.erase(instance_id)
		if child_blockers.is_empty():
			newly_freed.append(int(child_id))
	_blocking[instance_id] = [] as Array[int]
	return newly_freed


func get_burial_depth(instance_id: int) -> int:
	var memo: Dictionary = {}
	return _depth_dfs(instance_id, memo)


func _depth_dfs(iid: int, memo: Dictionary) -> int:
	if memo.has(iid):
		return int(memo[iid])
	var blockers: Array = _blocked_by.get(iid, [])
	if blockers.is_empty():
		memo[iid] = 0
		return 0
	var max_d := 0
	for b in blockers:
		if is_active(int(b)):
			max_d = maxi(max_d, 1 + _depth_dfs(int(b), memo))
	memo[iid] = max_d
	return max_d


func get_buried_ratio() -> float:
	var total := 0
	var buried := 0
	for iid in _active_ids.keys():
		if _active_ids[iid]:
			total += 1
			if not (_blocked_by[iid] as Array).is_empty():
				buried += 1
	return 0.0 if total == 0 else float(buried) / float(total)


func duplicate_graph() -> OcclusionGraph:
	var copy := OcclusionGraph.new()
	copy._active_ids = _active_ids.duplicate()
	copy._item_z = _item_z.duplicate()
	for k in _blocked_by.keys():
		copy._blocked_by[k] = (_blocked_by[k] as Array).duplicate()
	for k in _blocking.keys():
		copy._blocking[k] = (_blocking[k] as Array).duplicate()
	return copy


static func compute_item_polygon_for_id(
	item_id: StringName,
	center: Vector2,
	fallback_size: Vector2,
	scale_vec: Vector2,
	rot_deg: float
) -> PackedVector2Array:
	## Dùng đa giác lồi silhouette bám sát alpha thật từ ItemSilhouettes để xóa sạch lỗi "đè ma".
	var local_hull := ItemSilhouettes.get_local_hull(item_id)
	if local_hull.size() >= 3:
		var rad := deg_to_rad(rot_deg)
		var cos_a := cos(rad)
		var sin_a := sin(rad)
		var poly := PackedVector2Array()
		poly.resize(local_hull.size())
		for i in range(local_hull.size()):
			var v := local_hull[i] * scale_vec
			poly[i] = center + Vector2(v.x * cos_a - v.y * sin_a, v.x * sin_a + v.y * cos_a)
		return poly
	return compute_item_polygon(center, fallback_size * scale_vec, rot_deg)


static func compute_item_polygon(center: Vector2, size: Vector2, rot_deg: float) -> PackedVector2Array:
	## Thu gọn nhẹ 8% hitbox đa giác để khớp silhouette thực tế của hình vẽ bo tròn.
	var half := size * 0.46
	var rad := deg_to_rad(rot_deg)
	var cos_a := cos(rad)
	var sin_a := sin(rad)
	var corners := [
		Vector2(-half.x, -half.y),
		Vector2(half.x, -half.y),
		Vector2(half.x, half.y),
		Vector2(-half.x, half.y),
	]
	var poly := PackedVector2Array()
	poly.resize(4)
	for i in range(4):
		var c: Vector2 = corners[i]
		poly[i] = center + Vector2(c.x * cos_a - c.y * sin_a, c.x * sin_a + c.y * cos_a)
	return poly


static func compute_polygon_area(poly: PackedVector2Array) -> float:
	var n := poly.size()
	if n < 3:
		return 0.0
	var sum := 0.0
	for i in range(n):
		var p1 := poly[i]
		var p2 := poly[(i + 1) % n]
		sum += (p1.x * p2.y) - (p2.x * p1.y)
	return absf(sum) * 0.5


static func compute_polygon_aabb(poly: PackedVector2Array) -> Rect2:
	if poly.is_empty():
		return Rect2()
	var min_pt := poly[0]
	var max_pt := poly[0]
	for p in poly:
		min_pt.x = minf(min_pt.x, p.x)
		min_pt.y = minf(min_pt.y, p.y)
		max_pt.x = maxf(max_pt.x, p.x)
		max_pt.y = maxf(max_pt.y, p.y)
	return Rect2(min_pt, max_pt - min_pt)


static func compute_overlap_area(poly_a: PackedVector2Array, poly_b: PackedVector2Array) -> float:
	var clipped: Array[PackedVector2Array] = Geometry2D.intersect_polygons(poly_a, poly_b)
	var total := 0.0
	for part in clipped:
		total += compute_polygon_area(part)
	return total
