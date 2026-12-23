class_name RoomCamera
extends Camera2D
## Camera2D điều khiển Pan (kéo 1 ngón/chuột), Pinch-to-Zoom (2 ngón/con lăn chuột)
## với ngưỡng deadzone 14px phân biệt Tap vs Drag và tự động giới hạn biên trong khung phòng.

signal tap_detected(world_pos: Vector2)

const MIN_ZOOM := 0.95
const MAX_ZOOM := 2.40
const TAP_DEADZONE_PX := 14.0

var room_bounds: Rect2 = Rect2(Vector2(-560.0, -560.0), Vector2(1120.0, 1200.0))
var input_enabled: bool = true

var _touches: Dictionary = {} # touch_index -> Vector2 (screen pos)
var _touch_start_pos: Vector2 = Vector2.ZERO
var _is_dragging: bool = false
var _pinch_start_dist: float = 0.0
var _pinch_start_zoom: float = 1.0
var _mouse_down: bool = false
var _mouse_start_pos: Vector2 = Vector2.ZERO


func _ready() -> void:
	if get_viewport() != null:
		get_viewport().size_changed.connect(func() -> void:
			if not _is_dragging:
				reset_view(false)
		)


func setup_bounds(bounds: Rect2) -> void:
	room_bounds = bounds.grow(110.0)
	reset_view(false)


func reset_view(animate: bool = true, duration: float = 0.25) -> void:
	# Tự động cân bằng khung hình phòng theo chiều cao/rộng màn hình (9:20, 9:16, 3:4 Tablet)
	var vp_sz := get_viewport().get_visible_rect().size if is_inside_tree() and get_viewport() != null else Vector2(1080.0, 1920.0)
	# Khoảng HUD trên ~490px, HUD đáy ~135px -> dịch tâm camera nhẹ theo tỷ lệ chiều cao
	var extra_h := maxf(0.0, vp_sz.y - 1920.0)
	var target_pos := Vector2(0.0, 150.0 - extra_h * 0.14)
	# Nếu màn hình rộng hơn 1080 (Tablet 3:4 / Desktop), hơi zoom-in nhẹ vừa vặn để phòng đầy đặn không bị lọt thỏm
	var base_zoom := 1.0
	if vp_sz.x > 1180.0:
		base_zoom = clampf(vp_sz.x / 1380.0, 1.0, 1.15)
	var target_zoom := Vector2(base_zoom, base_zoom)
	_touches.clear()
	_mouse_down = false
	_is_dragging = false
	if animate and is_inside_tree():
		var tw := create_tween().set_parallel(true)
		tw.tween_property(self, "position", target_pos, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(self, "zoom", target_zoom, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		position = target_pos
		zoom = target_zoom


func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled:
		return

	# --- 1. MOBILE MULTI-TOUCH ---
	if event is InputEventScreenTouch:
		var ev := event as InputEventScreenTouch
		if ev.pressed:
			_touches[ev.index] = ev.position
			if _touches.size() == 1:
				_touch_start_pos = ev.position
				_is_dragging = false
			elif _touches.size() == 2:
				_is_dragging = true
				var pts := _touches.values()
				_pinch_start_dist = maxf(1.0, (pts[0] as Vector2).distance_to(pts[1] as Vector2))
				_pinch_start_zoom = zoom.x
		else:
			var was_single_tap := (_touches.size() == 1 and not _is_dragging)
			_touches.erase(ev.index)
			if was_single_tap:
				_handle_tap_screen_pos(ev.position)
			if _touches.size() < 2:
				_pinch_start_dist = 0.0

	elif event is InputEventScreenDrag:
		var ev := event as InputEventScreenDrag
		_touches[ev.index] = ev.position
		if _touches.size() == 1:
			if not _is_dragging and ev.position.distance_to(_touch_start_pos) >= TAP_DEADZONE_PX:
				_is_dragging = true
			if _is_dragging:
				position -= ev.relative / zoom.x
				_clamp_position()
		elif _touches.size() >= 2 and _pinch_start_dist > 0.0:
			var pts := _touches.values()
			var curr_dist := (pts[0] as Vector2).distance_to(pts[1] as Vector2)
			var new_z := clampf(_pinch_start_zoom * (curr_dist / _pinch_start_dist), MIN_ZOOM, MAX_ZOOM)
			zoom = Vector2(new_z, new_z)
			_clamp_position()

	elif event is InputEventMagnifyGesture:
		var ev := event as InputEventMagnifyGesture
		var new_z := clampf(zoom.x * ev.factor, MIN_ZOOM, MAX_ZOOM)
		zoom = Vector2(new_z, new_z)
		_clamp_position()

	# --- 2. DESKTOP MOUSE (Test nhanh trên PC, bỏ qua chuột giả lập từ cảm ứng Mobile) ---
	elif event is InputEventMouseButton:
		if event.device == InputEvent.DEVICE_ID_EMULATION:
			return
		var ev := event as InputEventMouseButton
		if ev.button_index == MOUSE_BUTTON_WHEEL_UP and ev.pressed:
			_zoom_step(1.12)
		elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN and ev.pressed:
			_zoom_step(0.89)
		elif ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed:
				_mouse_down = true
				_mouse_start_pos = ev.position
				_is_dragging = false
			else:
				var was_click := (_mouse_down and not _is_dragging)
				_mouse_down = false
				if was_click:
					_handle_tap_screen_pos(ev.position)
		elif ev.button_index == MOUSE_BUTTON_RIGHT:
			_mouse_down = ev.pressed
			_is_dragging = ev.pressed

	elif event is InputEventMouseMotion and _mouse_down:
		if event.device == InputEvent.DEVICE_ID_EMULATION:
			return
		var ev := event as InputEventMouseMotion
		if not _is_dragging and ev.position.distance_to(_mouse_start_pos) >= TAP_DEADZONE_PX:
			_is_dragging = true
		if _is_dragging:
			position -= ev.relative / zoom.x
			_clamp_position()


func _handle_tap_screen_pos(screen_pos: Vector2) -> void:
	var world_pos := get_canvas_transform().affine_inverse() * screen_pos
	tap_detected.emit(world_pos)


func _zoom_step(factor: float) -> void:
	var new_z := clampf(zoom.x * factor, MIN_ZOOM, MAX_ZOOM)
	zoom = Vector2(new_z, new_z)
	_clamp_position()


func _clamp_position() -> void:
	position.x = clampf(position.x, room_bounds.position.x * 0.55, room_bounds.end.x * 0.55)
	position.y = clampf(position.y, room_bounds.position.y * 0.55, room_bounds.end.y * 0.55)
