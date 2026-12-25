extends StyleBox
## Rounded faces drawn at the control's size so strokes stay sharp on wide and square buttons.

var _colors: Array
var _radius: float
var _stroke: float
var _rim: float
var _depth: float
var _gloss: bool
var _outer := StyleBoxFlat.new()


func _init(colors: Array, radius: float, stroke: float, rim: float, depth: float,
		pad_h: float, pad_v: float, gloss: bool = true) -> void:
	_colors = colors
	_radius = radius
	_stroke = stroke
	_rim = rim
	_depth = depth
	_gloss = gloss
	_outer.bg_color = colors[0]
	_outer.set_corner_radius_all(roundi(radius))
	_outer.corner_detail = 20
	_outer.anti_aliasing = true
	_outer.anti_aliasing_size = 1.5
	_outer.shadow_color = Color("#54200650")
	_outer.shadow_size = roundi(stroke * 1.5)
	_outer.shadow_offset = Vector2(0, stroke)
	content_margin_left = pad_h
	content_margin_right = pad_h
	content_margin_top = pad_v
	content_margin_bottom = pad_v + depth


func _draw(canvas: RID, rect: Rect2) -> void:
	if minf(rect.size.x, rect.size.y) <= 2.0 * (_stroke + _rim) + _depth:
		return
	_outer.draw(canvas, rect)
	var r := minf(_radius, minf(rect.size.x, rect.size.y) * 0.5)
	var face := rect.grow(-_stroke)
	r -= _stroke
	if _rim > 0:
		_round_rect(canvas, face, r, Color.WHITE, Color("#FFE5B8"))
		face = face.grow(-_rim)
		r -= _rim
	_round_rect(canvas, face, r, _colors[0], _colors[1])
	var lip := _stroke * 0.55
	face = face.grow(-lip)
	face.size.y -= _depth
	r = minf(r - lip, face.size.y * 0.5)
	_round_rect(canvas, face, r, _colors[2].lightened(0.64), _colors[3].lightened(0.18))
	face = face.grow_individual(-lip, -lip * 1.9, -lip, -lip)
	_round_rect(canvas, face, r - lip, _colors[2], _colors[3])
	if _gloss:
		var shine := face.grow(-lip)
		shine.size.y *= 0.45
		_round_rect(canvas, shine, r - 2 * lip, Color("#FFFFFF66"), Color("#FFFFFF24"))
		if shine.size.x > 110 and shine.size.y > 34:
			var start := shine.position + Vector2(r * 0.7, 5)
			var width := minf(shine.size.x * 0.17, 62)
			_round_rect(canvas, Rect2(start, Vector2(width, 9)), 4, Color("#FFFFFFC0"), Color("#FFFFFF55"))


static func draw_round_rect(canvas: RID, rect: Rect2, radius: float, top: Color, bottom: Color) -> void:
	_round_rect(canvas, rect, radius, top, bottom)


static func draw_circle_aa(canvas: RID, center: Vector2, radius: float, top: Color, bottom: Color) -> void:
	if radius <= 0.5:
		return
	var rect := Rect2(center - Vector2(radius, radius), Vector2(radius * 2.0, radius * 2.0))
	_round_rect(canvas, rect, radius, top, bottom)


static func _round_rect(canvas: RID, rect: Rect2, radius: float, top: Color, bottom: Color) -> void:
	if not rect.has_area():
		return
	var min_side := minf(rect.size.x, rect.size.y)
	var r := clampf(radius, 0.0, min_side * 0.5)
	var aa := minf(1.35, min_side * 0.25)
	var inner_rect := rect.grow(-aa * 0.5)
	var inner_r := maxf(0.0, r - aa * 0.5)
	var corners := inner_rect.grow(-inner_r)
	var perimeter := PackedVector2Array()
	var normals := PackedVector2Array()
	var perim_colors := PackedColorArray()
	var steps := clampi(ceili(r * 0.45), 8, 28)
	var inv_h := 1.0 / maxf(rect.size.y, 0.001)
	for corner in 4:
		var center := corners.position + Vector2(
			corners.size.x if corner in [1, 2] else 0.0,
			corners.size.y if corner >= 2 else 0.0
		)
		for i in range(steps + 1):
			var angle := PI * 0.5 * (corner + 2 + float(i) / steps)
			var n := Vector2.from_angle(angle)
			var p := center + n * inner_r
			if not perimeter.is_empty() and p.distance_squared_to(perimeter[-1]) < 0.001:
				continue
			perimeter.append(p)
			normals.append(n)
			perim_colors.append(top.lerp(bottom, clampf((p.y - rect.position.y) * inv_h, 0.0, 1.0)))
	if perimeter.size() >= 2 and perimeter[0].distance_squared_to(perimeter[-1]) < 0.001:
		perimeter.resize(perimeter.size() - 1)
		normals.resize(normals.size() - 1)
		perim_colors.resize(perim_colors.size() - 1)
	var count := perimeter.size()
	if count < 3:
		return

	# Single indexed triangle mesh: opaque interior fan + 1.35px analytical AA fringe.
	var verts := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	verts.resize(1 + count * 2)
	colors.resize(1 + count * 2)
	indices.resize(count * 9)

	verts[0] = rect.get_center()
	colors[0] = top.lerp(bottom, 0.5)
	for k in range(count):
		var p := perimeter[k]
		var c := perim_colors[k]
		verts[1 + k] = p
		colors[1 + k] = c
		verts[1 + count + k] = p + normals[k] * aa
		colors[1 + count + k] = Color(c.r, c.g, c.b, 0.0)
	for k in range(count):
		var next := (k + 1) % count
		var i0 := 1 + k
		var i1 := 1 + next
		var o0 := 1 + count + k
		var o1 := 1 + count + next
		var base := k * 9
		indices[base] = 0
		indices[base + 1] = i0
		indices[base + 2] = i1
		indices[base + 3] = i0
		indices[base + 4] = o0
		indices[base + 5] = o1
		indices[base + 6] = i0
		indices[base + 7] = o1
		indices[base + 8] = i1
	RenderingServer.canvas_item_add_triangle_array(canvas, indices, verts, colors)
