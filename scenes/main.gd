extends Node

signal startup_finished

const GAME_SCENE := preload("res://scenes/gameplay/game_screen.tscn")
const LoadingScreen := preload("res://scenes/ui/loading_screen.gd")
const STARTUP_TIMEOUT_SEC := 10.0

var _game_instance: GameScreen = null
var _fade_layer: CanvasLayer = null
var _fade_rect: ColorRect = null
var _is_transitioning: bool = false


func _ready() -> void:
	_build_transition_overlay()
	var splash := LoadingScreen.new()
	_fade_layer.add_child(splash)
	var level := GameState.current_level
	# Smooth the actual catalog and first-room milestones even on a warm cache.
	var elapsed := 0.0
	while splash.bar.value < 0.9:
		await get_tree().process_frame
		var dt := get_process_delta_time()
		elapsed += dt
		var ready := EndlessLevelProvider.get_ready_buffer_end(level) >= level or elapsed >= STARTUP_TIMEOUT_SEC
		var target := 0.9 if ready else 0.08 + 0.69 * EndlessLevelProvider.get_texture_progress()
		var rate := 2.4 if ready else 1.0
		splash.bar.value = move_toward(splash.bar.value, target, dt * rate)

	EconomyManager.refresh_life_regeneration()
	_mount_game_screen(level)
	if EconomyManager.lives <= 0:
		_game_instance.show_out_of_lives_gate()
	var reveal := create_tween()
	reveal.tween_property(splash.bar, "value", 1.0, 0.1)
	reveal.tween_property(splash, "modulate:a", 0.0, 0.16)
	await reveal.finished
	splash.queue_free()
	EventBus.return_home_requested.connect(_on_return_home)
	startup_finished.emit()


func _build_transition_overlay() -> void:
	_fade_layer = CanvasLayer.new()
	_fade_layer.name = "FadeTransitionLayer"
	_fade_layer.layer = 100
	add_child(_fade_layer)

	_fade_rect = ColorRect.new()
	_fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade_rect.color = Color(0.08, 0.06, 0.14, 0.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_layer.add_child(_fade_rect)


func _run_fade_transition(on_mid_switch: Callable) -> void:
	if _is_transitioning:
		return
	_is_transitioning = true
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	var tw := create_tween()
	tw.tween_property(_fade_rect, "color:a", 1.0, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		if on_mid_switch.is_valid():
			on_mid_switch.call()
	)
	tw.tween_property(_fade_rect, "color:a", 0.0, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void:
		_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_is_transitioning = false
	)


func _mount_game_screen(level_number: int) -> void:
	if _game_instance != null and is_instance_valid(_game_instance):
		_game_instance.queue_free()
	_game_instance = GAME_SCENE.instantiate() as GameScreen
	add_child(_game_instance)
	_game_instance.start_level(level_number)


func _on_return_home() -> void:
	EconomyManager.refresh_life_regeneration()
	if EconomyManager.lives <= 0:
		if _game_instance != null and is_instance_valid(_game_instance):
			_game_instance.show_out_of_lives_gate()
		return
	_run_fade_transition(func() -> void:
		_mount_game_screen(GameState.current_level)
	)
