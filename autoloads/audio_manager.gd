extends Node
## Nhạc nền xuyên suốt các màn, hiệu ứng tương tác và rung trên thiết bị di động.

const ROOM_MUSIC := preload("res://assets/audio/music/sunlit_shelves.ogg")
const SHUTDOWN_TIMEOUT_USEC := 150_000

var _players: Array[AudioStreamPlayer] = []
var _bgm_player: AudioStreamPlayer = null
var _music_fade: Tween
var _music_enabled := false
var _ad_audio_paused := false
var _streams: Dictionary = {}
var _rr_index: int = 0
const POOL_SIZE := 8
const PENTATONIC_SCALE := [1.0, 1.122, 1.260, 1.498, 1.682, 2.0]


func _ready() -> void:
	for i in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.name = "SfxPlayer_%d" % i
		p.bus = &"SFX"
		add_child(p)
		_players.append(p)
	_build_procedural_sfx()
	EventBus.settings_changed.connect(_on_settings_changed)


func _exit_tree() -> void:
	if _music_fade != null and _music_fade.is_valid():
		_music_fade.kill()
	var had_playback := _bgm_player != null and _bgm_player.has_stream_playback()
	if _bgm_player != null:
		_bgm_player.stop()
		_bgm_player.stream = null
	for p in _players:
		if is_instance_valid(p):
			had_playback = had_playback or p.has_stream_playback()
			p.stop()
			p.stream = null
	_streams.clear()
	if had_playback and not OS.has_feature("web"):
		_wait_for_final_mix()


func _wait_for_final_mix() -> void:
	# Godot 4.7 retires stopped streams on the next audio mix. The tree
	# cannot await another frame here. Bound the wait for suspended drivers.
	var stopped_at := Time.get_ticks_usec()
	var elapsed := 0
	while elapsed < SHUTDOWN_TIMEOUT_USEC:
		if AudioServer.get_time_since_last_mix() * 1_000_000 < elapsed:
			return
		var until_mix := ceili(AudioServer.get_time_to_next_mix() * 1_000_000)
		OS.delay_usec(mini(maxi(until_mix, 1000), SHUTDOWN_TIMEOUT_USEC - elapsed))
		elapsed = Time.get_ticks_usec() - stopped_at


func play_sfx(sound_name: StringName, pitch_jitter: float = 0.04, base_pitch: float = 1.0) -> void:
	if _ad_audio_paused:
		return
	var settings: Dictionary = SaveManager.data.get("settings", {})
	if not bool(settings.get("sfx_enabled", true)):
		return
	if not _streams.has(sound_name) or _players.is_empty():
		return
	var chosen: AudioStreamPlayer = null
	for p in _players:
		if not p.playing:
			chosen = p
			break
	if chosen == null:
		chosen = _players[_rr_index % _players.size()]
		_rr_index = (_rr_index + 1) % _players.size()
	chosen.stream = _streams[sound_name]
	chosen.pitch_scale = clampf(base_pitch + randf_range(-pitch_jitter, pitch_jitter), 0.5, 2.4)
	chosen.play()
	if sound_name == &"win" or sound_name == &"fail":
		_duck_for_result()


func play_item_pickup_sfx(silhouette_group: int, combo_count: int = 1) -> void:
	## Phát âm thanh ASMR phân chất liệu theo nhóm hình dáng + leo cung ngũ âm theo chuỗi Combo!
	var snd := &"pop_match"
	match silhouette_group:
		CategoryDef.SilhouetteGroup.TALL_BOTTLE:
			snd = &"pop_glass"
		CategoryDef.SilhouetteGroup.BOX_RECT, CategoryDef.SilhouetteGroup.FLAT_CANOPY:
			snd = &"pop_box"
		CategoryDef.SilhouetteGroup.PLUSH_ORGANIC, CategoryDef.SilhouetteGroup.ROUND:
			snd = &"pop_soft"
		CategoryDef.SilhouetteGroup.LONG_THIN:
			snd = &"pop_tool"
	var idx := clampi(combo_count - 1, 0, PENTATONIC_SCALE.size() - 1)
	var pitch_mul: float = float(PENTATONIC_SCALE[idx])
	play_sfx(snd, 0.025, pitch_mul)


func trigger_haptic(duration_ms: int = 18) -> void:
	if _ad_audio_paused:
		return
	var settings: Dictionary = SaveManager.data.get("settings", {})
	if not bool(settings.get("haptics_enabled", true)):
		return
	if OS.has_feature("mobile"):
		Input.vibrate_handheld(duration_ms)


func start_room_music() -> void:
	# Only a playable room needs a music stream. Keep it across restarts.
	if _bgm_player != null:
		return
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.name = "CozyBgmPlayer"
	_bgm_player.stream = ROOM_MUSIC
	_bgm_player.bus = &"Music"
	_bgm_player.volume_linear = 0.0
	add_child(_bgm_player)
	_apply_bgm_setting()


func set_ad_audio_paused(paused: bool) -> void:
	if paused == _ad_audio_paused:
		return
	_ad_audio_paused = paused
	if paused:
		if _music_fade != null and _music_fade.is_valid():
			_music_fade.kill()
		if _bgm_player != null:
			_bgm_player.stream_paused = true
		for p in _players:
			if is_instance_valid(p) and p.playing:
				p.stop()
	else:
		if _bgm_player == null:
			return
		var settings: Dictionary = SaveManager.data.get("settings", {})
		var enabled := bool(settings.get("bgm_enabled", true))
		_music_enabled = enabled
		if enabled:
			_bgm_player.volume_linear = 0.0
			if _bgm_player.stream_paused:
				_bgm_player.stream_paused = false
			elif not _bgm_player.playing:
				_bgm_player.play()
			_fade_music(1.0, 0.25)
		else:
			_bgm_player.stream_paused = true


func _on_settings_changed(_settings: Dictionary) -> void:
	_apply_bgm_setting()


func _apply_bgm_setting() -> void:
	if _bgm_player == null:
		return
	var settings: Dictionary = SaveManager.data.get("settings", {})
	var enabled := bool(settings.get("bgm_enabled", true))
	if enabled == _music_enabled:
		return
	_music_enabled = enabled
	if _ad_audio_paused:
		_bgm_player.stream_paused = true
		return
	if enabled:
		if _bgm_player.stream_paused:
			_bgm_player.stream_paused = false
		elif not _bgm_player.playing:
			_bgm_player.play()
		_fade_music(1.0, 0.45)
	else:
		_fade_music(0.0, 0.12)
		_music_fade.tween_callback(func() -> void: _bgm_player.stream_paused = true)


func _fade_music(gain: float, seconds: float) -> void:
	# One envelope owns the player. A settings change cancels any pending
	# recovery or pause, while the bus keeps the baseline mix unchanged.
	if _music_fade != null and _music_fade.is_valid():
		_music_fade.kill()
	_music_fade = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_music_fade.tween_property(_bgm_player, "volume_linear", gain, seconds)


func _duck_for_result() -> void:
	if not _music_enabled:
		return
	_fade_music(minf(_bgm_player.volume_linear, 0.5), 0.07)
	_music_fade.tween_interval(0.38)
	_music_fade.tween_property(_bgm_player, "volume_linear", 1.0, 0.65)


func _build_procedural_sfx() -> void:
	_streams[&"pop_match"] = _synth_tone(640.0, 980.0, 0.09, 0.35)
	# ASMR phân chất liệu
	_streams[&"pop_glass"] = _synth_chord([880.0, 1318.5], 0.09, 0.30) # Cạch thủy tinh thanh trong
	_streams[&"pop_box"] = _synth_tone(290.0, 460.0, 0.085, 0.34)     # Thock bìa cứng ấm áp
	_streams[&"pop_soft"] = _synth_tone(480.0, 740.0, 0.095, 0.30)    # Bộp mềm êm (vải / thú bông)
	_streams[&"pop_tool"] = _synth_chord([740.0, 1108.7], 0.075, 0.28) # Lách cách nhẹ (dụng cụ / kính)

	_streams[&"pop_tray"] = _synth_tone(420.0, 320.0, 0.08, 0.28)
	_streams[&"blocked"] = _synth_tone(190.0, 140.0, 0.14, 0.32)
	_streams[&"basket_done"] = _synth_chord([523.25, 659.25, 783.99], 0.24, 0.32)
	_streams[&"auto_transfer"] = _synth_tone(720.0, 1180.0, 0.07, 0.25)
	_streams[&"warning"] = _synth_tone(480.0, 440.0, 0.18, 0.30)
	_streams[&"win"] = _synth_chord([523.25, 659.25, 783.99, 1046.5], 0.45, 0.36)
	_streams[&"fail"] = _synth_tone(300.0, 160.0, 0.32, 0.32)
	_streams[&"click"] = _synth_tone(540.0, 620.0, 0.045, 0.22)
	_streams[&"undo"] = _synth_tone(580.0, 340.0, 0.11, 0.26)
	_streams[&"streak"] = _synth_chord([659.25, 783.99, 1046.5, 1318.5], 0.32, 0.30)


func _synth_tone(freq_start: float, freq_end: float, duration: float, amp: float) -> AudioStreamWAV:
	var sample_rate := 22050
	var count := int(sample_rate * duration)
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(maxi(1, count - 1))
		var freq := lerpf(freq_start, freq_end, t)
		var env := sin(t * PI) * (1.0 - t * 0.35)
		phase += TAU * freq / float(sample_rate)
		var sample := clampi(int(sin(phase) * amp * env * 32767.0), -32768, 32767)
		data.encode_s16(i * 2, sample)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.stereo = false
	wav.data = data
	return wav


func _synth_chord(freqs: Array[float], duration: float, amp: float) -> AudioStreamWAV:
	var sample_rate := 22050
	var count := int(sample_rate * duration)
	var data := PackedByteArray()
	data.resize(count * 2)
	var inv_n := 1.0 / float(maxi(1, freqs.size()))
	for i in range(count):
		var t := float(i) / float(maxi(1, count - 1))
		var env := pow(1.0 - t, 1.4) * minf(1.0, t * 20.0)
		var val := 0.0
		for f in freqs:
			val += sin(TAU * f * float(i) / float(sample_rate))
		var sample := clampi(int(val * inv_n * amp * env * 32767.0), -32768, 32767)
		data.encode_s16(i * 2, sample)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.stereo = false
	wav.data = data
	return wav
