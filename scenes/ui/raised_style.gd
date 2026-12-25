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
	_outer.corner_detail = 16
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


static func _round_rect(canvas: RID, rect: Rect2, radius: float, top: Color, bottom: Color) -> void:
	if not rect.has_area():
		return
	var r := clampf(radius, 0, minf(rect.size.x, rect.size.y) * 0.5)
	var corners := rect.grow(-r)
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	var steps := clampi(ceili(r * 0.28), 4, 18)
	for corner in 4:
		var center := corners.position + Vector2(corners.size.x if corner in [1, 2] else 0,
				corners.size.y if corner >= 2 else 0)
		for i in range(steps + 1):
			var angle := PI * 0.5 * (corner + 2 + float(i) / steps)
			var p := center + Vector2.from_angle(angle) * r
			if not points.is_empty() and p.distance_squared_to(points[-1]) < 0.001:
				continue
			points.append(p)
			colors.append(top.lerp(bottom, (p.y - rect.position.y) / rect.size.y))
	if points[0].distance_squared_to(points[-1]) < 0.001:
		points.resize(points.size() - 1)
		colors.resize(colors.size() - 1)
	RenderingServer.canvas_item_add_polygon(canvas, points, colors)
