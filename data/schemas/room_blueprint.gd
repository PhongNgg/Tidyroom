@tool
class_name RoomBlueprint
extends Resource
## Định nghĩa cấu trúc 1 phòng nền (Layer 0 + Layer 1) với các vùng Polygon2D
## hợp lệ cho phép thả đồ (SpawnZones), đảm bảo vật phẩm không rơi lên tường hay ngoài khung.

@export var id: StringName = &""
@export var display_name: String = ""
@export var theme_tag: String = "general"
@export var background_texture: Texture2D = null
@export var room_bounds: Rect2 = Rect2(Vector2(-520.0, -480.0), Vector2(1040.0, 1080.0))
@export var floor_color: Color = Color(0.82, 0.65, 0.48)
@export var wall_color: Color = Color(0.92, 0.80, 0.76)
@export var accent_color: Color = Color(0.45, 0.34, 0.30)
## Mỗi phần tử là PackedVector2Array mô tả 1 đa giác bề mặt thả đồ hợp lệ (sàn, bàn, thảm, quầy).
@export var spawn_zones: Array[PackedVector2Array] = []
## Trọng số mật độ tương ứng từng spawn_zone.
@export var spawn_zone_weights: PackedFloat32Array = PackedFloat32Array()
## Danh sách hình chữ nhật nội thất trang trí tĩnh cho chế độ placeholder.
@export var static_furniture_rects: Array[Rect2] = []
@export var preferred_categories: Array[StringName] = []


func is_point_inside_spawn_zones(point: Vector2) -> bool:
	if spawn_zones.is_empty():
		return room_bounds.grow(-48.0).has_point(point)
	for poly: PackedVector2Array in spawn_zones:
		if poly.size() >= 3 and Geometry2D.is_point_in_polygon(point, poly):
			return true
	return false


func is_item_inside_spawn_zones(center: Vector2, item_size: Vector2, rot_deg: float = 0.0, margin_ratio: float = 0.44) -> bool:
	if item_size.x <= 0.0 or item_size.y <= 0.0:
		return is_point_inside_spawn_zones(center)
	var hw := item_size.x * margin_ratio
	var hh := item_size.y * margin_ratio
	var rad := deg_to_rad(rot_deg)
	var ca := cos(rad)
	var sa := sin(rad)
	var corners: Array[Vector2] = [
		Vector2(-hw, -hh),
		Vector2(hw, -hh),
		Vector2(hw, hh),
		Vector2(-hw, hh),
	]
	if spawn_zones.is_empty():
		var safe := room_bounds.grow(-48.0)
		if not safe.has_point(center):
			return false
		for c in corners:
			var wp := center + Vector2(c.x * ca - c.y * sa, c.x * sa + c.y * ca)
			if not safe.has_point(wp):
				return false
		return true
	for poly: PackedVector2Array in spawn_zones:
		if poly.size() < 3 or not Geometry2D.is_point_in_polygon(center, poly):
			continue
		var all_in := true
		for c in corners:
			var wp := center + Vector2(c.x * ca - c.y * sa, c.x * sa + c.y * ca)
			if not Geometry2D.is_point_in_polygon(wp, poly):
				all_in = false
				break
		if all_in:
			return true
	return false


func sample_point_in_zones(rng: RandomNumberGenerator, item_size: Vector2 = Vector2.ZERO, rot_deg: float = 0.0) -> Vector2:
	var check_footprint := item_size.x > 0.0 and item_size.y > 0.0
	if spawn_zones.is_empty():
		var safe := room_bounds.grow(-64.0)
		return Vector2(
			rng.randf_range(safe.position.x, safe.end.x),
			rng.randf_range(safe.position.y, safe.end.y)
		)
	var zone_idx := _pick_weighted_zone(rng)
	var poly: PackedVector2Array = spawn_zones[zone_idx]
	var aabb := _compute_polygon_aabb(poly)
	var attempts := 48 if check_footprint else 32
	for _attempt in range(attempts):
		var candidate := Vector2(
			rng.randf_range(aabb.position.x, aabb.end.x),
			rng.randf_range(aabb.position.y, aabb.end.y)
		)
		if check_footprint:
			if is_item_inside_spawn_zones(candidate, item_size, rot_deg):
				return candidate
		elif Geometry2D.is_point_in_polygon(candidate, poly):
			return candidate
	return aabb.get_center()


func _pick_weighted_zone(rng: RandomNumberGenerator) -> int:
	if spawn_zone_weights.size() != spawn_zones.size():
		return rng.randi_range(0, spawn_zones.size() - 1)
	var total := 0.0
	for w in spawn_zone_weights:
		total += maxf(0.01, w)
	var pick := rng.randf_range(0.0, total)
	var accum := 0.0
	for i in range(spawn_zone_weights.size()):
		accum += maxf(0.01, spawn_zone_weights[i])
		if pick <= accum:
			return i
	return spawn_zones.size() - 1


static func _compute_polygon_aabb(poly: PackedVector2Array) -> Rect2:
	var min_pt := poly[0]
	var max_pt := poly[0]
	for pt in poly:
		min_pt.x = minf(min_pt.x, pt.x)
		min_pt.y = minf(min_pt.y, pt.y)
		max_pt.x = maxf(max_pt.x, pt.x)
		max_pt.y = maxf(max_pt.y, pt.y)
	return Rect2(min_pt, max_pt - min_pt)
