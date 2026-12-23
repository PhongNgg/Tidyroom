extends Node
## Main Entry Point điều phối chuyển cảnh mượt giữa HomeScreen và GameScreen.

const HOME_SCENE := preload("res://scenes/home/home_screen.tscn")
const GAME_SCENE := preload("res://scenes/gameplay/game_screen.tscn")

var _home_instance: HomeScreen = null
var _game_instance: GameScreen = null
var _fade_layer: CanvasLayer = null
var _fade_rect: ColorRect = null
var _is_transitioning: bool = false


func _ready() -> void:
	_build_transition_overlay()
	EventBus.start_level_requested.connect(_on_start_level)
	EventBus.return_home_requested.connect(_on_return_home)

	# Luồng tối giản: chỉ có Gameplay + Cài đặt — mở game vào thẳng màn chơi hiện tại!
	EconomyManager.refresh_life_regeneration()
	if EconomyManager.lives <= 0:
		EconomyManager.lives = EconomyManager.MAX_LIVES
	_mount_game_screen(GameState.current_level)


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
	if _home_instance != null and is_instance_valid(_home_instance):
		_home_instance.queue_free()
		_home_instance = null
	if _game_instance != null and is_instance_valid(_game_instance):
		_game_instance.queue_free()
	_game_instance = GAME_SCENE.instantiate() as GameScreen
	add_child(_game_instance)
	_game_instance.start_level(level_number)


func _on_start_level(level_number: int) -> void:
	_run_fade_transition(func() -> void:
		_mount_game_screen(level_number)
	)


func _on_return_home() -> void:
	_run_fade_transition(func() -> void:
		_mount_game_screen(GameState.current_level)
	)
