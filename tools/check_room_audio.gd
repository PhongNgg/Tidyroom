extends SceneTree
## godot --headless --script tools/check_room_audio.gd

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failures += 1
		push_error(message)


func _set_music(enabled: bool) -> void:
	# Exercise the settings signal without persisting test preferences.
	var settings: Dictionary = root.get_node("SaveManager").data.settings
	settings.bgm_enabled = enabled
	root.get_node("EventBus").settings_changed.emit(settings)


func _run() -> void:
	var manager := root.get_node("AudioManager")
	_set_music(false)
	manager.start_room_music()
	var player: AudioStreamPlayer = manager._bgm_player
	_check(not player.playing, "Music started despite saved preference")
	_check(player.bus == &"Music" and player.stream.loop, "Missing music bus or loop")
	for effect: AudioStreamPlayer in manager._players:
		_check(effect.bus == &"SFX", "Effect bypassed the SFX bus")
	_set_music(true)
	await create_timer(0.7).timeout
	var pos := player.get_playback_position()
	_check(player.playing and pos > 0.0 and is_equal_approx(player.volume_linear, 1.0), "Music did not fade in")
	manager.start_room_music()
	_check(manager._bgm_player == player and player.get_playback_position() >= pos, "Room restart reset music")
	root.get_node("SaveManager").data.settings.sfx_enabled = true
	manager.play_sfx(&"win")
	await create_timer(0.16).timeout
	_check(player.volume_linear < 0.6, "Result sound did not lower the music")
	_set_music(false)
	await create_timer(0.35).timeout
	var paused := player.get_playback_position()
	await create_timer(0.85).timeout
	_check(player.stream_paused and player.volume_linear < 0.001, "Result fade overrode mute")
	_check(absf(player.get_playback_position() - paused) < 0.05, "Muted music kept advancing")
	_set_music(true)
	await create_timer(0.6).timeout
	_check(player.get_playback_position() > paused, "Unmute restarted the track")
	_set_music(false)
	_set_music(true)
	await create_timer(0.6).timeout
	_check(not player.stream_paused and is_equal_approx(player.volume_linear, 1.0), "Rapid toggle left music paused")
	player.seek(player.stream.get_length() - 0.35)
	await create_timer(0.85).timeout
	_check(player.playing and player.get_playback_position() < 2.0, "Music did not loop")
	manager.play_sfx(&"fail")
	await create_timer(1.4).timeout
	_check(is_equal_approx(player.volume_linear, 1.0), "Result fade did not recover")
	# Exercise normal teardown with a live stream. Check the engine log after quit.
	_check(player.has_stream_playback(), "Expected live music at shutdown")
	print("Room audio failures: ", _failures)
	quit(1 if _failures else 0)
