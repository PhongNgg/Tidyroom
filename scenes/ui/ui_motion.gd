class_name UIMotion
extends RefCounted
## Feedback is owned by the affected control. Replaying it replaces the previous tween.

const MOTION := &"_ui_motion"
const MIN_TOUCH := 116.0


class TouchButton extends Button:
	func _ready() -> void:
		UIMotion.bind_press(self, get_parent() as Control if flat else self)

	func _has_point(point: Vector2) -> bool:
		return UIMotion.hit_rect(self).has_point(point)


class TouchIcon extends TextureButton:
	func _ready() -> void:
		UIMotion.bind_press(self, self)

	func _has_point(point: Vector2) -> bool:
		return UIMotion.hit_rect(self).has_point(point)


static func hit_rect(button: Control) -> Rect2:
	# Preserve the original hit area during a press. Limit expansion between adjacent buttons.
	var extra := (Vector2.ONE * MIN_TOUCH - button.size).clamp(Vector2.ZERO, Vector2(12, 24))
	var extent := (button.size + extra) / button.scale
	return Rect2((button.size - extent) * 0.5, extent)


static func stop(control: Control) -> void:
	if control.has_meta(MOTION):
		var previous: Tween = control.get_meta(MOTION)
		if previous != null and previous.is_valid():
			previous.kill()
		control.remove_meta(MOTION)


static func _start(control: Control) -> Tween:
	stop(control)
	control.pivot_offset = control.size * 0.5
	var tween := control.create_tween()
	control.set_meta(MOTION, tween)
	return tween


static func bind_press(button: BaseButton, face: Control) -> void:
	button.button_down.connect(func() -> void:
		_start(face).tween_property(face, "scale", Vector2.ONE * 0.93, 0.075).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	)
	button.button_up.connect(func() -> void:
		if face.is_visible_in_tree():
			# A quick tap may start and end between two rendered frames.
			face.scale = Vector2.ONE * minf(face.scale.x, 0.96)
			_start(face).tween_property(face, "scale", Vector2.ONE, 0.17).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	)
	button.visibility_changed.connect(func() -> void:
		if not button.is_visible_in_tree() and is_instance_valid(face):
			stop(face)
			face.scale = Vector2.ONE
	)


static func enter(card: Control, delay: float = 0.0, initial_scale: float = 0.88) -> void:
	var tween := _start(card)
	card.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
	card.scale = Vector2.ONE * initial_scale
	card.modulate.a = 0.0
	tween.tween_property(card, "modulate:a", 1.0, 0.14).set_delay(delay)
	tween.parallel().tween_property(card, "scale", Vector2.ONE, 0.24).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


static func dismiss(overlay: Control, card: Control, after: Callable = Callable()) -> void:
	if not overlay.visible or card.mouse_behavior_recursive == Control.MOUSE_BEHAVIOR_DISABLED:
		return
	# Keep the modal backdrop active until the last frame to prevent taps passing through.
	card.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	var tween := _start(card)
	tween.tween_property(card, "scale", Vector2.ONE * 0.93, 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(card, "modulate:a", 0.0, 0.13)
	tween.tween_callback(func() -> void:
		overlay.hide()
		card.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
		card.scale = Vector2.ONE
		card.modulate.a = 1.0
		if after.is_valid():
			after.call()
	)


static func toast(panel: Control, seconds: float) -> void:
	# Preserve anchors and the original offsets when a second toast interrupts the first.
	var home: Vector2 = panel.get_meta(&"_toast_offsets", Vector2(panel.offset_top, panel.offset_bottom))
	panel.set_meta(&"_toast_offsets", home)
	panel.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	panel.show()
	var tween := _start(panel)
	panel.modulate.a = 0.0
	panel.scale = Vector2.ONE * 0.94
	# A wrapping label may still have its pre-layout height. Animate both offsets
	# so that this transient minimum size cannot permanently stretch the panel.
	var move := func(dy: float) -> void:
		panel.offset_top = home.x + dy
		panel.offset_bottom = home.y + dy
		panel.pivot_offset = panel.size * 0.5
	move.call(32.0)
	tween.tween_property(panel, "modulate:a", 1.0, 0.12)
	tween.parallel().tween_method(move, 32.0, 0.0, 0.20).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(panel, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if seconds > 0.0:
		tween.tween_interval(seconds)
		tween.tween_property(panel, "modulate:a", 0.0, 0.18)
		tween.parallel().tween_method(move, 0.0, -22.0, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.tween_callback(panel.hide)
