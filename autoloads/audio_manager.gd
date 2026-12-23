extends Node
## AudioManager phát âm thanh ASMR tổng hợp bằng Procedural AudioStreamWAV
## khi chưa thay file .ogg/.wav thật, đồng thời hỗ trợ Haptics nhẹ trên Mobile.

var _players: Array[AudioStreamPlayer] = []
var _bgm_player: AudioStreamPlayer = null
var _streams: Dictionary = {}
var _rr_index: int = 0
const POOL_SIZE := 8
const PENTATONIC_SCALE := [1.0, 1.122, 1.260, 1.498, 1.682, 2.0]


func _ready() -> void:
	for i in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.name = "SfxPlayer_%d" % i
		add_child(p)
		_players.append(p)
	_build_procedural_sfx()
	_setup_cozy_bgm()
	EventBus.settings_changed.connect(_on_settings_changed)


func _exit_tree() -> void:
	if _bgm_player != null:
		_bgm_player.stop()
		_bgm_player.stream = null
	for p in _players:
		if is_instance_valid(p):
			p.stop()
			p.stream = null
	_streams.clear()


func play_sfx(sound_name: StringName, pitch_jitter: float = 0.04, base_pitch: float = 1.0) -> void:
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
	chosen.volume_db = -6.0
	chosen.play()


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
	var settings: Dictionary = SaveManager.data.get("settings", {})
	if not bool(settings.get("haptics_enabled", true)):
		return
	if OS.has_feature("mobile"):
		Input.vibrate_handheld(duration_ms)


func _setup_cozy_bgm() -> void:
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.name = "CozyBgmPlayer"
	_bgm_player.stream = _synth_cozy_bgm_loop()
	_bgm_player.volume_db = -17.0
	add_child(_bgm_player)
	_apply_bgm_setting()


func _on_settings_changed(_settings: Dictionary) -> void:
	_apply_bgm_setting()


func _apply_bgm_setting() -> void:
	if _bgm_player == null:
		return
	var settings: Dictionary = SaveManager.data.get("settings", {})
	var enabled := bool(settings.get("bgm_enabled", true))
	if enabled and not _bgm_player.playing:
		_bgm_player.play()
	elif not enabled and _bgm_player.playing:
		_bgm_player.stop()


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


func _synth_cozy_bgm_loop() -> AudioStreamWAV:
	## Tổng hợp vòng hợp âm Cozy Kalimba / Lo-Fi êm dịu (Cmaj7 -> Am7 -> Fmaj7 -> G6, lặp 8 giây).
	var sample_rate := 16000
	var chord_sec := 2.0
	var chords: Array = [
		[261.63, 329.63, 392.00, 493.88], # Cmaj7
		[220.00, 261.63, 329.63, 392.00], # Am7
		[174.61, 220.00, 261.63, 329.63], # Fmaj7
		[196.00, 246.94, 293.66, 329.63], # G6
	]
	var total_sec := chord_sec * float(chords.size())
	var count := int(sample_rate * total_sec)
	var data := PackedByteArray()
	data.resize(count * 2)
	var samples_per_chord := int(sample_rate * chord_sec)

	for c_idx in range(chords.size()):
		var notes: Array = chords[c_idx]
		var base_i := c_idx * samples_per_chord
		for j in range(samples_per_chord):
			var idx := base_i + j
			if idx >= count:
				break
			var t_local := float(j) / float(sample_rate)
			var norm_t := float(j) / float(samples_per_chord)
			# Pad nền ấm mờ nhẹ
			var pad_env := sin(norm_t * PI)
			var val := 0.0
			for n_idx in range(notes.size()):
				var f: float = float(notes[n_idx])
				val += sin(TAU * f * t_local) * 0.18 * pad_env
				# Nốt kalimba rải chậm từng 0.45s
				var pluck_t := t_local - float(n_idx) * 0.45
				if pluck_t >= 0.0:
					var pluck_env := exp(-pluck_t * 3.8) * minf(1.0, pluck_t * 45.0)
					val += sin(TAU * (f * 2.0) * pluck_t) * 0.14 * pluck_env
			var sample := clampi(int(val * 0.28 * 32767.0), -32768, 32767)
			data.encode_s16(idx * 2, sample)

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = count
	wav.data = data
	return wav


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
