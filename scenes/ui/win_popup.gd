class_name WinPopupUI
extends Control
## The reward is already credited when this animation begins.

signal advance_requested()

const REVEAL_SECONDS := 0.58
const HOLD_SECONDS := 1.35
const CONTENT_SIZE := Vector2(1000, 440)

var _content: Control
var _title_label: Label
var _reward_row: HBoxContainer
var _coin: TextureRect
var _reward_label: Label
var _motion: Tween
var _can_advance := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()

	var shade := TextureRect.new()
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var glow := GradientTexture2D.new()
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(0.5, 0.5)
	glow.fill_to = Vector2(0.5, 1.0)
	glow.gradient = Gradient.new()
	glow.gradient.offsets = PackedFloat32Array([0.0, 0.48, 1.0])
	glow.gradient.colors = PackedColorArray([Color("#A4470F70"), Color("#351329A8"), Color("#1D1021D6")])
	shade.texture = glow
	add_child(shade)

	_content = Control.new()
	_content.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	_content.size = CONTENT_SIZE
	_content.pivot_offset = CONTENT_SIZE * 0.5
	add_child(_content)
	resized.connect(_layout)
	_layout()

	_title_label = Label.new()
	_title_label.text = "PERFECT"
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UIThemeHelper.apply_game_label_style(_title_label, 208, Color.WHITE, Color("#762909"), 26)
	_title_label.add_theme_constant_override("outline_size", 30)
	_title_label.add_theme_constant_override("shadow_offset_y", 17)
	_title_label.add_theme_constant_override("shadow_outline_size", 34)
	_title_label.add_theme_color_override("font_shadow_color", Color("#451520DE"))
	_title_label.size = Vector2(CONTENT_SIZE.x, 260)
	_title_label.pivot_offset = _title_label.size * 0.5
	var gold := ShaderMaterial.new()
	gold.shader = preload("res://shaders/perfect_title.gdshader")
	_title_label.material = gold
	_content.add_child(_title_label)

	_reward_row = HBoxContainer.new()
	_reward_row.size = Vector2(CONTENT_SIZE.x, 160)
	_reward_row.pivot_offset = _reward_row.size * 0.5
	_reward_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_reward_row.add_theme_constant_override("separation", 20)
	_content.add_child(_reward_row)

	_coin = TextureRect.new()
	_coin.texture = UIThemeHelper.TEX_COIN
	_coin.custom_minimum_size = Vector2(144, 144)
	_coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_coin.pivot_offset = _coin.custom_minimum_size * 0.5
	_coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_reward_row.add_child(_coin)

	_reward_label = Label.new()
	_reward_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UIThemeHelper.apply_game_label_style(_reward_label, 124, Color("#FFF9DC"), Color("#59200F"), 18)
	_reward_label.add_theme_constant_override("shadow_offset_y", 8)
	_reward_row.add_child(_reward_label)


func _layout() -> void:
	_content.position = (size - CONTENT_SIZE) * 0.5
	_content.scale = Vector2.ONE * minf(size.x / 1080.0, size.y / 1540.0)


func show_win(reward_coins: int) -> void:
	hide_popup()
	_reward_label.text = "+%d" % reward_coins
	_title_label.scale = Vector2.ONE * 0.55
	_title_label.position.y = 32.0
	_reward_row.position.y = 342.0
	_reward_row.modulate.a = 0.0
	_coin.rotation = -0.65
	modulate.a = 0.0
	show()

	_motion = create_tween().set_parallel(true)
	_motion.tween_property(self, "modulate:a", 1.0, 0.20)
	_motion.tween_property(_title_label, "position:y", -25.0, 0.30).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_motion.tween_property(_title_label, "scale", Vector2.ONE, 0.38).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_motion.tween_property(_reward_row, "modulate:a", 1.0, 0.14).set_delay(0.20)
	_motion.tween_property(_reward_row, "position:y", 263.0, 0.34).set_delay(0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_motion.tween_property(_coin, "rotation", 0.0, 0.38).set_delay(0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var gold := _title_label.material as ShaderMaterial
	_motion.tween_method(func(x: float) -> void: gold.set_shader_parameter("shine", x), -0.2, 1.2, 0.62).set_delay(0.36)
	_motion.tween_callback(func() -> void: _can_advance = true).set_delay(REVEAL_SECONDS)
	_motion.tween_callback(_advance).set_delay(REVEAL_SECONDS + HOLD_SECONDS)


func _gui_input(event: InputEvent) -> void:
	if (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		accept_event()
		_advance()


func _advance() -> void:
	if not _can_advance:
		return
	_can_advance = false
	advance_requested.emit()


func hide_popup() -> void:
	if _motion != null and _motion.is_valid():
		_motion.kill()
	_can_advance = false
	hide()
