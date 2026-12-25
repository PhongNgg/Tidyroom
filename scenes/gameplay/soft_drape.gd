extends Polygon2D
## Cross-sections of a flexible sprite. Each spring moves vertically in room
## space. The original UVs and the gameplay occlusion hull stay immutable.

const SEGMENTS := 12
const FLEX := {
	&"tshirt": 1.0, &"shirt": 1.0, &"pants": 0.76, &"dress": 1.0, &"skirt": 0.9, &"scarf": 1.15,
	&"towel": 0.72, &"pillow": 0.48, &"plush_toy": 0.35,
	&"backpack": 0.24, &"headphones": 0.32,
	&"rope": 1.35, &"cable": 1.35, &"cord": 1.35,
}

var shadow := Polygon2D.new()
var _size: Vector2
var _down: Vector2
var _amplitude: float
var _rest := PackedVector2Array()
var _offset := PackedFloat32Array()
var _speed := PackedFloat32Array()
var _target := PackedFloat32Array()
var _supports: Array[int] = []
var _initialized := false
var _cord: Line2D
var _cord_shadow: Line2D
var _cord_drop := 0.0
var _cord_speed := 0.0
var _in_flight := false
var _projection := Vector2.ZERO


func setup(def: ItemDef, angle: float) -> void:
	texture = def.texture
	shadow.texture = texture
	_size = def.get_effective_size()
	_down = Vector2.DOWN.rotated(-angle)
	_amplitude = minf(_size.x, _size.y) * 0.12 * float(FLEX[def.category_id])
	var coords := PackedVector2Array()
	var strips: Array[PackedInt32Array] = []
	for i in range(SEGMENTS + 1):
		var u := float(i) / SEGMENTS
		for v in [0.0, 1.0]:
			var st := Vector2(u, v)
			_rest.append((st - Vector2(0.5, 0.5)) * _size)
			coords.append(st * texture.get_size())
		if i < SEGMENTS:
			var k := i * 2
			strips.append(PackedInt32Array([k, k + 2, k + 3, k + 1]))
		_offset.append(0.0)
		_speed.append(0.0)
		_target.append(0.0)
	for mesh: Polygon2D in [self, shadow]:
		mesh.polygon = _rest
		mesh.uv = coords
		mesh.polygons = strips
	if def.id in [&"headphones_v1", &"headphones_v2"]:
		_cord = Line2D.new()
		_cord.width = 3.2
		_cord.default_color = Color("#754346") if def.id == &"headphones_v1" else Color("#655475")
		_cord.begin_cap_mode = Line2D.LINE_CAP_ROUND
		_cord.end_cap_mode = Line2D.LINE_CAP_ROUND
		_cord.show_behind_parent = true
		_cord_shadow = _cord.duplicate() as Line2D
		_cord_shadow.default_color = Color.WHITE
		add_child(_cord)
		shadow.add_child(_cord_shadow)
		_redraw_mesh()
	set_process(false)


func update_supports(graph: OcclusionGraph, data: PlacedItemData, animate: bool, room: RoomBlueprint) -> void:
	var ids := graph.get_blocking_children(data.instance_id)
	if _initialized and ids == _supports:
		return
	_initialized = true
	_supports = ids
	var hulls: Array[PackedVector2Array] = []
	for id in ids:
		hulls.append(graph.get_item_polygon(id))
	var drape_boost := 1.0
	# Zone zero is the floor. Only furniture can have a hanging edge.
	if room != null:
		for zone in range(1, room.spawn_zones.size()):
			if Geometry2D.is_point_in_polygon(data.position, room.spawn_zones[zone]):
				if room.is_drape_zone(zone):
					drape_boost = 1.9 if ids.is_empty() else 1.4
				if ids.is_empty():
					hulls.append(room.spawn_zones[zone])
				break
	if hulls.is_empty() and not animate:
		return
	var pose := Transform2D(deg_to_rad(data.rotation_deg), data.scale, 0.0, data.position)
	for i in range(SEGMENTS + 1):
		var supported := 0.0
		for hull in hulls:
			for sample_y in [0.18, 0.5, 0.82]:
				var point := pose * _rest[2 * i].lerp(_rest[2 * i + 1], sample_y)
				if Geometry2D.is_point_in_polygon(point, hull):
					supported += 0.5
			if supported >= 1.0:
				break
		_target[i] = 0.0 if hulls.is_empty() else _amplitude * drape_boost * (1.0 - minf(supported, 1.0))
	# Round off contact edges before integration to avoid abrupt kinks.
	for pass_idx in range(3):
		var prev := _target.duplicate()
		for i in range(1, SEGMENTS):
			_target[i] = (prev[i - 1] + 2.0 * prev[i] + prev[i + 1]) * 0.25
	if animate:
		set_process(true)
	else:
		_offset = _target.duplicate()
		_redraw_mesh()


func bounce() -> void:
	for i in range(SEGMENTS + 1):
		var x := 2.0 * i / SEGMENTS - 1.0
		_speed[i] = _amplitude * (15.0 * x * x - 5.0)
	set_process(true)


func lift() -> void:
	_in_flight = true
	# Carry by the middle and let the two loose ends lag behind.
	for i in range(SEGMENTS + 1):
		var x := 2.0 * i / SEGMENTS - 1.0
		_target[i] = _amplitude * (1.35 * x * x - 0.25)
	bounce()


func _process(delta: float) -> void:
	var remaining := minf(delta, 0.066)
	var moving := false
	while remaining > 0.0:
		var dt := minf(remaining, 1.0 / 120.0)
		remaining -= dt
		moving = false
		if _cord != null:
			var pull := 23.0 if _in_flight else _offset[3] * 0.65
			_cord_speed += ((pull - _cord_drop) * 170.0 - _cord_speed * 13.0) * dt
			_cord_drop += _cord_speed * dt
			moving = absf(pull - _cord_drop) > 0.04 or absf(_cord_speed) > 0.25
		for i in range(SEGMENTS + 1):
			var error := _target[i] - _offset[i]
			_speed[i] += (380.0 * error - 21.0 * _speed[i]) * dt
			_offset[i] += _speed[i] * dt
			if absf(error) > 0.03 or absf(_speed[i]) > 0.25:
				moving = true
	if not moving:
		_offset = _target.duplicate()
		_speed.fill(0.0)
		set_process(false)
	_redraw_mesh()


func set_projection(offset: Vector2) -> void:
	_projection = offset
	if is_instance_valid(shadow):
		shadow.position = offset
	_redraw_mesh()


func _redraw_mesh() -> void:
	var body := _rest.duplicate()
	var shade := _rest.duplicate()
	var tint := PackedColorArray()
	for k in range(body.size()):
		var drop := _offset[k >> 1]
		body[k] += _down * drop
		# Fabric approaching the floor casts a closer, denser shadow.
		var contact := clampf(drop / 12.0, 0.0, 1.0)
		shade[k] = body[k] - _projection * (0.74 * contact)
		tint.append(Color(1.0, 1.0, 1.0, 0.74 + contact * 0.26))
	polygon = body
	if is_instance_valid(shadow):
		shadow.polygon = shade
		shadow.vertex_colors = tint
	if _cord != null:
		_draw_cord()


func _draw_cord() -> void:
	# Root follows the left ear cup. The free end trails on a slower spring.
	var points := PackedVector2Array()
	var projected := PackedVector2Array()
	var root := Vector2(-0.21, 0.43) * _size + _down * _offset[3]
	for i in range(17):
		var u := float(i) / 16.0
		var trail := u * _cord_drop
		var bend := Vector2(0.78 * u, 0.06 * u + 0.098 * sin(TAU * u)) * _size
		var point := root + bend + _down * trail
		points.append(point)
		projected.append(point - _projection * (0.28 + 0.44 * u))
	_cord.points = points
	if is_instance_valid(_cord_shadow):
		_cord_shadow.points = projected


func hits_cord(point: Vector2) -> bool:
	if _cord != null:
		var points := _cord.points
		for i in range(1, points.size()):
			var closest := Geometry2D.get_closest_point_to_segment(point, points[i - 1], points[i])
			if point.distance_squared_to(closest) <= 6.25:
				return true
	return false


func to_rest(point: Vector2) -> Vector2:
	# Invert the exact piecewise linear displacement, including rotation.
	var vertices := polygon
	for i in range(SEGMENTS):
		var a := vertices[2 * i]
		var b := vertices[2 * i + 2]
		if point.x >= a.x and point.x <= b.x:
			var t := inverse_lerp(a.x, b.x, point.x)
			return point - _down * lerpf(_offset[i], _offset[i + 1], t)
	return Vector2.INF
