class_name RoomCamera
extends Camera2D
## Camera2D điều khiển Pan (kéo 1 ngón/chuột), Pinch-to-Zoom (2 ngón/con lăn chuột)
## với ngưỡng deadzone 14px phân biệt Tap vs Drag và tự động giới hạn biên trong khung phòng.

signal tap_detected(world_pos: Vector2)
signal gesture_started
signal motion_changed(active: bool)

const DEFAULT_ZOOM_MULTIPLIER := 1.75
const MIN_ZOOM := 0.605
const HUD_HEIGHT := 606.0
const MAX_ZOOM := 3.20
const ROOM_HALF_WIDTH := 892.5
const ROOM_VISUAL_TOP_Y := -910.0
const ROOM_VISUAL_BOTTOM_Y := 1050.0
const OVERVIEW_BLEND_SPAN := 0.12
const TAP_DEADZONE_PX := 14.0
const ZOOM_SMOOTH_RATE := 20.0
const INERTIA_DECEL := 8.8
const TOP_REBOUND_MIN_PX := 24.0
const TOP_REBOUND_MAX_PX := 52.0
const MIN_FLING_SPEED := 75.0
const MAX_FLING_SPEED := 2600.0
const FLING_HOLD_CUTOFF_USEC := 85_000
const STOP_SPEED_SQ := 16.0
const SNAP_EPS_SQ := 0.04

var room_bounds: Rect2 = Rect2(Vector2(-560.0, -560.0), Vector2(1120.0, 1200.0))
var bg_world_rect: Rect2 = Rect2()
var _play_area := Rect2()
var _bottom_inset := 0.0
var input_enabled: bool = true:
	set(value):
		input_enabled = value
		if not value:
			_cancel_input()

var _focus_tween: Tween
var _pinch_center := Vector2.ZERO
var _hud_bottom := HUD_HEIGHT

var _touches: Dictionary = {} # touch_index -> Vector2 (screen pos)
var _touch_start_pos: Vector2 = Vector2.ZERO
var _is_dragging: bool = false
var _pinch_start_dist: float = 0.0
var _pinch_start_zoom: float = 1.0
var _mouse_down: bool = false
var _mouse_start_pos: Vector2 = Vector2.ZERO

var _target_pos: Vector2 = Vector2.ZERO
var _pending_pan_screen: Vector2 = Vector2.ZERO
var _pan_velocity: Vector2 = Vector2.ZERO
var _last_drag_usec: int = 0
var _drag_has_motion: bool = false
var _pressed_top := false
var _zoom_smoothing := false
var _target_zoom: float = DEFAULT_ZOOM_MULTIPLIER
var _zoom_anchor_screen := Vector2.ZERO
var _motion_active := false


func _set_motion_active(active: bool) -> void:
	if _motion_active == active:
		return
	_motion_active = active
	motion_changed.emit(active)


func _ready() -> void:
	_target_pos = position
	_target_zoom = zoom.x
	set_process(false)
	if get_viewport() != null:
		get_viewport().size_changed.connect(reset_view.bind(false))


func _flush_pending_pan(dt: float) -> bool:
	if _pending_pan_screen.length_squared() <= 0.0001:
		return false
	var prev_pos := position
	var delta_world := -_pending_pan_screen / maxf(zoom.x, 0.01)
	_pending_pan_screen = Vector2.ZERO
	var requested := prev_pos + delta_world
	var clamped := clamp_world_pos(requested)
	if not _drag_has_motion or delta_world.y != 0.0:
		_pressed_top = requested.y < clamped.y and bg_world_rect.has_area()
	position = clamped
	_target_pos = clamped
	force_update_scroll()

	var inst_vel := (clamped - prev_pos) / clampf(dt, 0.004, 0.05)
	if not _drag_has_motion:
		_pan_velocity = inst_vel
		_drag_has_motion = true
	else:
		_pan_velocity = _pan_velocity.lerp(inst_vel, 0.50)
	if _pan_velocity.length() > MAX_FLING_SPEED:
		_pan_velocity = _pan_velocity.normalized() * MAX_FLING_SPEED
	return true


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	if _zoom_smoothing:
		var z_alpha := 1.0 - exp(-ZOOM_SMOOTH_RATE * dt)
		var next_z := lerpf(zoom.x, _target_zoom, z_alpha)
		if absf(next_z - _target_zoom) <= 0.002:
			next_z = _target_zoom
			_zoom_smoothing = false
		_apply_zoom_immediate(_zoom_anchor_screen, _zoom_anchor_screen, next_z)
		if not _zoom_smoothing and not _is_dragging and _pan_velocity.length_squared() <= STOP_SPEED_SQ:
			set_process(false)
			_set_motion_active(false)
		return

	if _is_dragging and (_touches.size() == 1 or _mouse_down):
		if not _flush_pending_pan(dt):
			if Time.get_ticks_usec() - _last_drag_usec > FLING_HOLD_CUTOFF_USEC:
				_pan_velocity = Vector2.ZERO
				set_process(false)
		return

	if _pan_velocity.length_squared() > STOP_SPEED_SQ:
		var idt := minf(delta, 0.1)
		var next_pos := position + _pan_velocity * idt
		var clamped := clamp_world_pos(next_pos)
		if not is_equal_approx(clamped.x, next_pos.x):
			_pan_velocity.x = 0.0
		if not is_equal_approx(clamped.y, next_pos.y):
			_pan_velocity.y = _top_rebound_speed() if next_pos.y < clamped.y else 0.0
		_target_pos = clamped
		position = clamped
		_pan_velocity *= exp(-INERTIA_DECEL * idt)
		force_update_scroll()
		if _pan_velocity.length_squared() <= STOP_SPEED_SQ:
			_pan_velocity = Vector2.ZERO
			set_process(false)
			_set_motion_active(false)
		return

	position = _target_pos
	_pan_velocity = Vector2.ZERO
	set_process(false)
	_set_motion_active(false)


func setup_bounds(bounds: Rect2, backdrop_rect: Rect2 = Rect2(), play_area: Rect2 = Rect2(), bottom_inset: float = 0.0) -> void:
	room_bounds = bounds.grow(110.0)
	bg_world_rect = backdrop_rect
	_play_area = play_area
	_bottom_inset = bottom_inset
	reset_view(false)


func reset_view(animate: bool = true, duration: float = 0.25, overview: bool = false) -> void:
	# Tự động cân bằng khung hình phòng theo chiều cao/rộng màn hình (9:20, 9:16, 3:4 Tablet)
	var vp_sz := get_viewport().get_visible_rect().size if is_inside_tree() and get_viewport() != null else Vector2(1080.0, 1920.0)
	var safe := UIThemeHelper.get_safe_margins(get_viewport())
	_hud_bottom = HUD_HEIGHT + float(safe["top"])
	var bottom := maxf(_bottom_inset, float(safe.get("bottom", 0.0)))
	var available := vp_sz - Vector2(0.0, _hud_bottom + bottom)
	var area := _play_area if _play_area.has_area() else room_bounds
	var min_zoom := _minimum_zoom(vp_sz)
	var base_zoom := maxf(DEFAULT_ZOOM_MULTIPLIER, min_zoom)
	var center := area.get_center() - Vector2.DOWN * (_hud_bottom - bottom) * 0.5 / base_zoom
	if overview:
		base_zoom = min_zoom
		center = Vector2(0.0, (ROOM_VISUAL_TOP_Y + ROOM_VISUAL_BOTTOM_Y) * 0.5 - (_hud_bottom - bottom) * 0.5 / base_zoom)
	var target_zoom := Vector2(base_zoom, base_zoom)
	var target_pos := clamp_world_pos(center, base_zoom)
	_cancel_input()
	if animate and is_inside_tree():
		_focus_tween = create_tween().set_parallel(true)
		_focus_tween.tween_property(self, "position", target_pos, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_focus_tween.tween_property(self, "zoom", target_zoom, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_focus_tween.finished.connect(func() -> void:
			_target_pos = position
		)
	else:
		position = target_pos
		_target_pos = target_pos
		zoom = target_zoom
		if is_inside_tree():
			force_update_scroll()


func _cancel_input() -> void:
	_touches.clear()
	_mouse_down = false
	_is_dragging = false
	_pinch_start_dist = 0.0
	_pending_pan_screen = Vector2.ZERO
	_drag_has_motion = false
	_pan_velocity = Vector2.ZERO
	_target_pos = position
	_zoom_smoothing = false
	_target_zoom = zoom.x
	set_process(false)
	_set_motion_active(false)
	_stop_focus()


func _stop_focus() -> void:
	if _focus_tween != null and _focus_tween.is_valid():
		_focus_tween.kill()
	_focus_tween = null


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_cancel_input()


func is_interacting() -> bool:
	return _mouse_down or not _touches.is_empty()


func _target_area() -> Rect2:
	var vp := get_viewport_rect().size
	return Rect2(0.0, _hud_bottom, vp.x, vp.y - _hud_bottom - _bottom_inset).grow(-88.0)


func is_visible_target(screen: Vector2) -> bool:
	return _target_area().has_point(screen)


func reveal_hint(point: Vector2, immediate: bool = false) -> void:
	if is_interacting():
		return
	var vp := get_viewport_rect().size
	var screen := (point - position) * zoom + vp * 0.5
	var safe := _target_area()
	if safe.has_point(screen):
		return
	var target := clamp_world_pos(point - (safe.get_center() - vp * 0.5) / zoom)
	_pan_velocity = Vector2.ZERO
	set_process(false)
	_stop_focus()
	if immediate:
		position = target
		_target_pos = target
		force_update_scroll()
	else:
		_target_pos = target
		_focus_tween = create_tween()
		_focus_tween.tween_property(self, "position", target, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_focus_tween.finished.connect(func() -> void:
			_target_pos = position
		)


func _minimum_zoom(view_size: Vector2) -> float:
	return maxf(MIN_ZOOM, view_size.x / (ROOM_HALF_WIDTH * 2.0))


func _apply_zoom_immediate(before: Vector2, after: Vector2, new_zoom: float) -> void:
	_pressed_top = false
	var view_size := get_viewport_rect().size
	var center := view_size * 0.5
	var anchor := position + (before - center) / zoom
	zoom = Vector2.ONE * clampf(new_zoom, _minimum_zoom(view_size), MAX_ZOOM)
	position = clamp_world_pos(anchor - (after - center) / zoom)
	_target_pos = position
	force_update_scroll()


func _zoom_at(before: Vector2, after: Vector2, new_zoom: float) -> void:
	_zoom_smoothing = false
	_pending_pan_screen = Vector2.ZERO
	_pan_velocity = Vector2.ZERO
	_apply_zoom_immediate(before, after, new_zoom)
	_target_zoom = zoom.x
	set_process(false)


func _smooth_zoom_at(screen_pos: Vector2, factor: float) -> void:
	var view_size := get_viewport_rect().size
	var base := _target_zoom if _zoom_smoothing else zoom.x
	_target_zoom = clampf(base * factor, _minimum_zoom(view_size), MAX_ZOOM)
	_zoom_anchor_screen = screen_pos
	_zoom_smoothing = true
	_pending_pan_screen = Vector2.ZERO
	_pan_velocity = Vector2.ZERO
	_set_motion_active(true)
	set_process(true)


func _apply_pan_delta(screen_rel: Vector2) -> void:
	if screen_rel.length_squared() <= 0.0001:
		return
	_zoom_smoothing = false
	_pending_pan_screen += screen_rel
	_last_drag_usec = Time.get_ticks_usec()
	_set_motion_active(true)
	set_process(true)


func _top_rebound_speed() -> float:
	# Exponential friction carries the camera about speed / INERTIA_DECEL.
	# Reflect only Y and keep the travel in screen pixels at every zoom.
	var vp_sz := get_viewport().get_visible_rect().size if is_inside_tree() and get_viewport() != null else Vector2(1080.0, 1920.0)
	if not bg_world_rect.has_area() or zoom.y <= _minimum_zoom(vp_sz) + 0.001:
		return 0.0
	var travel := clampf(-_pan_velocity.y * zoom.y * 0.22 / INERTIA_DECEL, TOP_REBOUND_MIN_PX, TOP_REBOUND_MAX_PX)
	return travel * INERTIA_DECEL / zoom.y


func _begin_inertia_if_fast() -> void:
	_flush_pending_pan(0.016)
	var idle_usec := Time.get_ticks_usec() - _last_drag_usec
	if not _drag_has_motion or idle_usec > FLING_HOLD_CUTOFF_USEC or _pan_velocity.length() < MIN_FLING_SPEED:
		_pan_velocity = Vector2.ZERO
	# A finger held against the edge has lost its fling velocity by release.
	if _drag_has_motion and _pressed_top and absf(position.y - _target_pos.y) * zoom.y < 2.0:
		_pan_velocity.y = _top_rebound_speed()
	_pressed_top = false
	if _pan_velocity != Vector2.ZERO:
		# Tiếp nối mượt ngay từ vị trí hiện tại để không bị giật khung khi nhấc tay
		_target_pos = position
		_set_motion_active(true)
		set_process(true)
	else:
		position = _target_pos
		set_process(false)
		_set_motion_active(false)
	_drag_has_motion = false


func _input(event: InputEvent) -> void:
	# Finish only room gestures here, even when a finger slides over the HUD.
	if _mouse_down and event is InputEventMouseButton and not event.pressed and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event.position.y < _hud_bottom:
			var was_dragging := _is_dragging
			_mouse_down = false
			_is_dragging = false
			if was_dragging:
				_begin_inertia_if_fast()
	if not input_enabled or _touches.is_empty():
		return
	if event is InputEventScreenTouch and not event.pressed and _touches.has(event.index):
		var was_dragging := _is_dragging
		var tap: bool = _touches.size() == 1 and not _is_dragging and not event.canceled
		_touches.erase(event.index)
		_pinch_start_dist = 0.0
		if _touches.size() == 1:
			# Chuyển từ 2 ngón (pinch) -> 1 ngón không giật khung
			_target_pos = position
			_pan_velocity = Vector2.ZERO
			_drag_has_motion = false
			_last_drag_usec = Time.get_ticks_usec()
		elif _touches.is_empty():
			_is_dragging = false
			if was_dragging and not event.canceled:
				_begin_inertia_if_fast()
			else:
				_pending_pan_screen = Vector2.ZERO
				_pan_velocity = Vector2.ZERO
				_target_pos = position
				_drag_has_motion = false
				set_process(false)
				_set_motion_active(false)
		if tap and event.position.y >= _hud_bottom and event.position.distance_to(_touch_start_pos) < TAP_DEADZONE_PX:
			_handle_tap_screen_pos(event.position)
	elif event is InputEventScreenDrag and _touches.has(event.index):
		_touches[event.index] = event.position
		if _touches.size() == 1:
			if not _is_dragging and event.position.distance_to(_touch_start_pos) >= TAP_DEADZONE_PX:
				_is_dragging = true
				_target_pos = position
				_pan_velocity = Vector2.ZERO
				_drag_has_motion = false
				_last_drag_usec = Time.get_ticks_usec()
			if _is_dragging:
				_apply_pan_delta(event.relative)
		elif _pinch_start_dist > 0.0:
			var pts := _touches.values()
			var midpoint: Vector2 = (pts[0] + pts[1]) * 0.5
			var distance: float = pts[0].distance_to(pts[1])
			_set_motion_active(true)
			_zoom_at(_pinch_center, midpoint, _pinch_start_zoom * distance / _pinch_start_dist)
			_pinch_center = midpoint


func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled:
		return
	if event is InputEventScreenTouch and event.pressed:
		if event.position.y < _hud_bottom or _touches.size() >= 2:
			return
		_stop_focus()
		_pan_velocity = Vector2.ZERO
		_target_pos = position
		_drag_has_motion = false
		_last_drag_usec = Time.get_ticks_usec()
		set_process(false)
		gesture_started.emit()
		_touches[event.index] = event.position
		if _touches.size() == 1:
			_touch_start_pos = event.position
			_is_dragging = false
		else:
			_is_dragging = true
			var pts := _touches.values()
			_pinch_start_dist = maxf(1.0, pts[0].distance_to(pts[1]))
			_pinch_center = (pts[0] + pts[1]) * 0.5
			_pinch_start_zoom = zoom.x
	elif event is InputEventMagnifyGesture:
		var ev := event as InputEventMagnifyGesture
		_stop_focus()
		gesture_started.emit()
		_zoom_at(ev.position, ev.position, zoom.x * ev.factor)
	elif event is InputEventMouseButton:
		if event.device == InputEvent.DEVICE_ID_EMULATION:
			return
		var ev := event as InputEventMouseButton
		if ev.pressed:
			if ev.position.y < _hud_bottom:
				return
			_stop_focus()
			_pan_velocity = Vector2.ZERO
			_target_pos = position
			set_process(false)
			gesture_started.emit()
		if ev.button_index == MOUSE_BUTTON_WHEEL_UP and ev.pressed:
			_smooth_zoom_at(ev.position, 1.12)
		elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN and ev.pressed:
			_smooth_zoom_at(ev.position, 0.89)
		elif ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed:
				_mouse_down = true
				_mouse_start_pos = ev.position
				_is_dragging = false
				_drag_has_motion = false
				_last_drag_usec = Time.get_ticks_usec()
			else:
				var was_click := (_mouse_down and not _is_dragging)
				var was_dragging := (_mouse_down and _is_dragging)
				_mouse_down = false
				_is_dragging = false
				if was_click:
					_handle_tap_screen_pos(ev.position)
				elif was_dragging:
					_begin_inertia_if_fast()
		elif ev.button_index == MOUSE_BUTTON_RIGHT:
			_mouse_down = ev.pressed
			_is_dragging = ev.pressed
			if ev.pressed:
				_drag_has_motion = false
				_last_drag_usec = Time.get_ticks_usec()
			else:
				_begin_inertia_if_fast()

	elif event is InputEventMouseMotion and _mouse_down:
		if event.device == InputEvent.DEVICE_ID_EMULATION:
			return
		var ev := event as InputEventMouseMotion
		if not _is_dragging and ev.position.distance_to(_mouse_start_pos) >= TAP_DEADZONE_PX:
			_is_dragging = true
			_target_pos = position
			_pan_velocity = Vector2.ZERO
			_drag_has_motion = false
			_last_drag_usec = Time.get_ticks_usec()
		if _is_dragging:
			_apply_pan_delta(ev.relative)


func _handle_tap_screen_pos(screen_pos: Vector2) -> void:
	var world_pos := get_canvas_transform().affine_inverse() * screen_pos
	tap_detected.emit(world_pos)


func clamp_world_pos(pos: Vector2, at_zoom: float = -1.0) -> Vector2:
	var z := zoom.x if at_zoom <= 0.0 else at_zoom
	var fallback_min_x := room_bounds.position.x * 0.55
	var fallback_max_x := room_bounds.end.x * 0.55
	var fallback_min_y := room_bounds.position.y * 0.55
	var fallback_max_y := room_bounds.end.y * 0.55

	if not bg_world_rect.has_area():
		return Vector2(
			clampf(pos.x, fallback_min_x, fallback_max_x),
			clampf(pos.y, fallback_min_y, fallback_max_y)
		)

	var vp_sz := get_viewport().get_visible_rect().size if is_inside_tree() and get_viewport() != null else Vector2(1080.0, 1920.0)
	var half_view := vp_sz * 0.5 / maxf(z, 0.01)
	var safe := UIThemeHelper.get_safe_margins(get_viewport())
	var safe_bottom := float(safe.get("bottom", 0.0))
	var min_zoom := _minimum_zoom(vp_sz)
	var zoom_blend := clampf((z - min_zoom) / OVERVIEW_BLEND_SPAN, 0.0, 1.0)
	var bottom := lerpf(safe_bottom, maxf(_bottom_inset, safe_bottom), zoom_blend)

	var play_half_x := ROOM_HALF_WIDTH
	if _play_area.has_area():
		play_half_x = maxf(play_half_x, maxf(absf(_play_area.position.x), absf(_play_area.end.x)))
	var max_room_half_x := lerpf(ROOM_HALF_WIDTH, minf(play_half_x, bg_world_rect.size.x * 0.5), zoom_blend)
	var min_x := -max_room_half_x + half_view.x
	var max_x := max_room_half_x - half_view.x
	var cx: float
	if min_x >= max_x - 0.5:
		cx = 0.0
	else:
		cx = clampf(pos.x, min_x, max_x)

	# Keep the entire room centered below the trays/baskets at MIN_ZOOM, without HUD overlap.
	var room_top_y := ROOM_VISUAL_TOP_Y
	var room_bot_y := ROOM_VISUAL_BOTTOM_Y
	if _play_area.has_area():
		room_top_y = lerpf(room_top_y, minf(room_top_y, _play_area.position.y), zoom_blend)
		room_bot_y = lerpf(room_bot_y, maxf(room_bot_y, _play_area.end.y), zoom_blend)
	var min_y := room_top_y + half_view.y - _hud_bottom / maxf(z, 0.01)
	var max_y := room_bot_y - half_view.y + bottom / maxf(z, 0.01)
	var cy: float
	if min_y >= max_y - 0.5:
		cy = (min_y + max_y) * 0.5
	else:
		cy = clampf(pos.y, min_y, max_y)

	return Vector2(cx, cy)


func _clamp_position() -> void:
	position = clamp_world_pos(position)
