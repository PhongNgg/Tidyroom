extends SceneTree
## Headless unit tests for AdManager (Poing Studios AdMob v5.1.0 - Rewarded Ad only).
## Run: godot --headless --path . --script tools/check_ad_manager.gd

var _passed: int = 0
var _failed: int = 0


class MockAudio extends Node:
	var paused: bool = false
	var events: Array[bool] = []

	func set_ad_audio_paused(p: bool) -> void:
		paused = p
		events.append(p)


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] " + msg)
	else:
		_failed += 1
		push_error("[FAIL] " + msg)
		print("[FAIL] " + msg)


func _assert_eq(actual, expected, msg: String) -> void:
	_assert(actual == expected, "%s (actual=%s, expected=%s)" % [msg, str(actual), str(expected)])


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var ad_script := load("res://autoloads/ad_manager.gd") as GDScript
	_assert(ad_script != null, "Case 0: AdManager script loads cleanly")
	if ad_script == null:
		quit(1)
		return

	var mock_audio := MockAudio.new()
	var mgr: Node = ad_script.new()
	mgr.name = "TestAdManager"
	mgr._audio_manager_override = mock_audio
	root.add_child(mgr)
	await process_frame

	var completed: Array[String] = []
	var failed: Array[Dictionary] = []
	var dismissed: Array[String] = []
	mgr.rewarded_ad_completed.connect(func(p: String) -> void: completed.append(p))
	mgr.rewarded_ad_failed.connect(func(p: String, r: String) -> void: failed.append({"placement": p, "reason": r}))
	mgr.rewarded_ad_dismissed.connect(func(p: String) -> void: dismissed.append(p))

	# --- Case 1: Google Test IDs & initial state ---
	var ps_service := load("res://addons/admob/internal/services/project_settings_service.gd")
	var configured_app_id := str(ProjectSettings.get_setting(
		"admob/general/android/app_id",
		ps_service.ANDROID_DEFAULT_APP_ID if ps_service != null else ""
	))
	_assert_eq(
		mgr.get_active_rewarded_unit_id(),
		"ca-app-pub-3940256099942544/5224354917",
		"Case 1a: active rewarded unit ID is Google Official Test ID"
	)
	_assert_eq(
		configured_app_id,
		"ca-app-pub-3940256099942544~3347511713",
		"Case 1b: Android App ID resolves to Google Official Test App ID"
	)
	_assert(
		bool(ProjectSettings.get_setting("admob/general/android/enable_r8_optimization", false)),
		"Case 1b2: Android R8 optimization enabled in project.godot"
	)
	_assert(mgr.is_rewarded_ready(), "Case 1c: rewarded ready in PC/editor mock mode")
	_assert(not mgr.is_ad_in_progress(), "Case 1d: no ad in progress initially")

	# --- Case 2: Synchronous PC mock outcomes ---
	var cb_hits: Array[String] = []
	var started: bool = mgr.show_rewarded(
		"fill_basket",
		func() -> void: cb_hits.append("ok"),
		func(r: String) -> void: cb_hits.append("fail:" + r)
	)
	_assert(started, "Case 2a: show_rewarded returns true")
	_assert_eq(cb_hits, ["ok"], "Case 2b: mock rewarded grants synchronously")
	_assert_eq(completed, ["fill_basket"], "Case 2c: emitted rewarded_ad_completed")
	_assert(not mgr.is_ad_in_progress(), "Case 2d: ad not in progress after sync mock")
	_assert(not mock_audio.paused, "Case 2e: audio resumed after sync mock")
	_assert_eq(mock_audio.events, [true, false], "Case 2f: audio paused then resumed")

	cb_hits.clear()
	mgr.debug_mock_outcome = "dismissed"
	mgr.show_rewarded(
		"unlock_basket",
		func() -> void: cb_hits.append("ok"),
		func(r: String) -> void: cb_hits.append("fail:" + r)
	)
	_assert_eq(cb_hits, ["fail:dismissed"], "Case 2g: mock dismissed invokes on_failed('dismissed')")
	_assert_eq(dismissed, ["unlock_basket"], "Case 2h: emitted rewarded_ad_dismissed")

	cb_hits.clear()
	mgr.debug_mock_outcome = "failed"
	mgr.show_rewarded(
		"unlock_tray_slot",
		func() -> void: cb_hits.append("ok"),
		func(r: String) -> void: cb_hits.append("fail:" + r)
	)
	_assert_eq(cb_hits, ["fail:ad_load_failed"], "Case 2i: mock failed invokes on_failed('ad_load_failed')")
	_assert_eq(failed.size(), 1, "Case 2j: emitted rewarded_ad_failed")
	mgr.debug_mock_outcome = "rewarded"

	# --- Case 3: Manual SDK lifecycle (showed -> earned -> dismissed) + re-entry block + delayed audio pause ---
	mgr._force_manual_sdk_mode = true
	cb_hits.clear()
	mock_audio.events.clear()
	var s1: bool = mgr.show_rewarded(
		"fill_basket",
		func() -> void: cb_hits.append("ok"),
		func(r: String) -> void: cb_hits.append("fail:" + r)
	)
	var s2: bool = mgr.show_rewarded("unlock_basket", func() -> void: cb_hits.append("dup"))
	_assert(s1 and not s2, "Case 3a: duplicate show_rewarded rejected while ad is in progress")
	_assert(mgr.is_ad_in_progress(), "Case 3b: ad in progress during manual SDK flow")
	_assert(not mock_audio.paused, "Case 3c: audio stays active while waiting for ad load/show")
	_assert(mock_audio.events.is_empty(), "Case 3c1: no audio pause event emitted before ad shows")
	mgr.on_sdk_ad_showed()
	_assert(mock_audio.paused, "Case 3c2: audio pauses once ad actually shows")
	mgr.on_sdk_reward_earned()
	_assert(cb_hits.is_empty(), "Case 3d: reward waits until ad is dismissed")
	mgr.on_sdk_ad_dismissed()
	_assert_eq(cb_hits, ["ok"], "Case 3e: reward granted on dismiss")
	_assert(not mgr.is_ad_in_progress(), "Case 3f: ad cleared after dismiss")
	_assert(not mock_audio.paused, "Case 3g: audio resumed after dismiss")
	_assert_eq(mock_audio.events, [true, false], "Case 3h: audio paused only on show then resumed")

	# --- Case 4: Dismiss arrives BEFORE reward within grace window ---
	cb_hits.clear()
	mgr.show_rewarded(
		"unlock_basket",
		func() -> void: cb_hits.append("ok"),
		func(r: String) -> void: cb_hits.append("fail:" + r)
	)
	mgr.on_sdk_ad_showed()
	mgr.on_sdk_ad_dismissed()
	_assert(mgr.is_ad_in_progress(), "Case 4a: waiting in dismiss grace window")
	_assert(cb_hits.is_empty(), "Case 4b: neither reward nor dismiss finalized yet")
	mgr.on_sdk_reward_earned()
	_assert_eq(cb_hits, ["ok"], "Case 4c: late reward within grace window grants reward")
	_assert(not mgr.is_ad_in_progress(), "Case 4d: ad cleared after late reward")

	# --- Case 5: Dismiss without reward -> grace timeout expires ---
	cb_hits.clear()
	mgr.show_rewarded(
		"unlock_tray_slot",
		func() -> void: cb_hits.append("ok"),
		func(r: String) -> void: cb_hits.append("fail:" + r)
	)
	mgr.on_sdk_ad_showed()
	mgr.on_sdk_ad_dismissed()
	mgr._on_dismiss_grace_timeout()
	_assert_eq(cb_hits, ["fail:dismissed"], "Case 5a: grace timeout finalizes as dismissed without reward")
	_assert(not mgr.is_ad_in_progress(), "Case 5b: ad cleared after grace timeout")
	_assert(not mock_audio.paused, "Case 5c: audio resumed after grace timeout")

	# --- Case 6: Load timeout clears _is_loading, invalidates stale loader, and allows 2nd load ---
	cb_hits.clear()
	mock_audio.events.clear()
	mgr._is_loading = true
	var old_load_gen: int = mgr._load_gen
	mgr.show_rewarded(
		"fill_basket",
		func() -> void: cb_hits.append("ok"),
		func(r: String) -> void: cb_hits.append("fail:" + r)
	)
	mgr._on_load_timeout()
	_assert_eq(cb_hits, ["fail:timeout"], "Case 6a: load timeout triggers on_failed('timeout')")
	_assert(not mgr.is_ad_in_progress(), "Case 6b: ad cleared after timeout")
	_assert(not mgr.is_rewarded_loading(), "Case 6c: _is_loading reset to false after load timeout")
	_assert(mgr._ad_loader == null, "Case 6d: _ad_loader cleared after load timeout")
	_assert(mgr._load_gen > old_load_gen, "Case 6e: _load_gen incremented on timeout to invalidate stale callbacks")
	_assert(not mock_audio.paused and mock_audio.events.is_empty(), "Case 6f: audio never paused on pre-show timeout")
	mgr._retry_attempt = 0
	mgr._is_android_runtime = true
	mgr._is_initialized = true
	mgr._on_sdk_ad_failed_to_load("stale_err", old_load_gen)
	_assert_eq(mgr._retry_attempt, 0, "Case 6g: stale load failure callback ignored by _load_gen")
	mgr._is_android_runtime = false
	mgr._is_initialized = false
	cb_hits.clear()
	var s_retry: bool = mgr.show_rewarded(
		"fill_basket",
		func() -> void: cb_hits.append("ok2"),
		func(r: String) -> void: cb_hits.append("fail:" + r)
	)
	_assert(s_retry, "Case 6h: 2nd show_rewarded succeeds immediately after timeout")
	mgr.on_sdk_ad_showed()
	mgr.on_sdk_reward_earned()
	mgr.on_sdk_ad_dismissed()
	_assert_eq(cb_hits, ["ok2"], "Case 6i: 2nd load/show completes and grants reward")

	# --- Case 7: Show failure & load failure retry backoff ---
	cb_hits.clear()
	mgr.show_rewarded(
		"fill_basket",
		func() -> void: cb_hits.append("ok"),
		func(r: String) -> void: cb_hits.append("fail:" + r)
	)
	mgr.on_sdk_ad_failed("ad_show_failed")
	_assert_eq(cb_hits, ["fail:ad_show_failed"], "Case 7a: ad_show_failed triggers on_failed")
	mgr._is_android_runtime = true
	mgr._is_initialized = true
	mgr._retry_attempt = 0
	mgr._on_sdk_ad_failed_to_load("code=3 msg=No fill")
	_assert_eq(mgr._retry_attempt, 1, "Case 7b: load failure increments retry attempt")
	_assert(not mgr._retry_timer.is_stopped(), "Case 7c: retry backoff timer started")
	mgr._retry_timer.stop()
	mgr._is_android_runtime = false
	mgr._is_initialized = false

	# --- Case 8: Real AudioManager set_ad_audio_paused ---
	var real_audio := root.get_node_or_null("AudioManager")
	var real_save := root.get_node_or_null("SaveManager")
	if real_audio != null and real_save != null:
		var prev_bgm: bool = bool(real_save.data.get("settings", {}).get("bgm_enabled", true))
		real_save.data["settings"]["bgm_enabled"] = true
		real_audio.start_room_music()
		real_audio._apply_bgm_setting()
		await process_frame
		if real_audio._bgm_player != null:
			real_audio._bgm_player.volume_linear = 1.0
		real_audio.set_ad_audio_paused(true)
		_assert(bool(real_audio._ad_audio_paused), "Case 8a: AudioManager sets _ad_audio_paused=true")
		if real_audio._bgm_player != null:
			_assert(real_audio._bgm_player.stream_paused, "Case 8b: AudioManager pauses BGM stream during ad")
		real_audio.set_ad_audio_paused(false)
		_assert(not bool(real_audio._ad_audio_paused), "Case 8c: AudioManager clears _ad_audio_paused")
		if real_audio._bgm_player != null:
			_assert(not real_audio._bgm_player.stream_paused, "Case 8d: AudioManager resumes BGM stream after ad")
			_assert(real_audio._bgm_player.volume_linear < 0.2, "Case 8e: AudioManager resets volume_linear to 0.0 before fade-in")
		real_save.data["settings"]["bgm_enabled"] = prev_bgm
	else:
		_assert(false, "Case 8: AudioManager/SaveManager autoload missing")

	# --- Case 9: Resume watchdog recovers stuck ad after NOTIFICATION_APPLICATION_RESUMED ---
	cb_hits.clear()
	mgr.show_rewarded(
		"fill_basket",
		func() -> void: cb_hits.append("ok"),
		func(r: String) -> void: cb_hits.append("fail:" + r)
	)
	mgr.on_sdk_ad_showed()
	mgr.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	_assert(not mgr._resume_watchdog_timer.is_stopped(), "Case 9a: resume watchdog starts on APPLICATION_RESUMED while ad showing")
	mgr._on_resume_watchdog_timeout()
	_assert_eq(cb_hits, ["fail:resume_recovery"], "Case 9b: resume watchdog recovers stuck ad without reward")
	_assert(not mgr.is_ad_in_progress() and not mock_audio.paused, "Case 9c: resume watchdog clears state & resumes audio")

	cb_hits.clear()
	mgr.show_rewarded(
		"unlock_basket",
		func() -> void: cb_hits.append("ok"),
		func(r: String) -> void: cb_hits.append("fail:" + r)
	)
	mgr.on_sdk_ad_showed()
	mgr.on_sdk_reward_earned()
	mgr.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	mgr._on_resume_watchdog_timeout()
	_assert_eq(cb_hits, ["ok"], "Case 9d: resume watchdog grants reward if already earned before missing dismiss")
	_assert(not mgr.is_ad_in_progress() and not mock_audio.paused, "Case 9e: state clean after rewarded resume recovery")

	cb_hits.clear()
	mgr.show_rewarded(
		"unlock_tray_slot",
		func() -> void: cb_hits.append("ok"),
		func(r: String) -> void: cb_hits.append("fail:" + r)
	)
	mgr.on_sdk_ad_showed()
	mgr.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	mgr.on_sdk_ad_dismissed()
	_assert(mgr._resume_watchdog_timer.is_stopped(), "Case 9f: normal dismissed cancels resume watchdog timer")
	mgr._on_dismiss_grace_timeout()

	# --- Case 10: Android missing PoingGodotAdMob singleton returns sdk_unavailable ---
	cb_hits.clear()
	mock_audio.events.clear()
	mgr._force_manual_sdk_mode = false
	mgr._is_android_runtime = false
	mgr._simulate_android_missing_singleton = true
	_assert(not mgr.is_rewarded_ready(), "Case 10a: rewarded not ready when Android singleton missing")
	mgr.show_rewarded(
		"fill_basket",
		func() -> void: cb_hits.append("ok"),
		func(r: String) -> void: cb_hits.append("fail:" + r)
	)
	_assert_eq(cb_hits, ["fail:sdk_unavailable"], "Case 10b: missing Android singleton fails with sdk_unavailable")
	_assert(not mgr.is_ad_in_progress(), "Case 10c: ad cleared after sdk_unavailable")
	_assert(not mock_audio.paused and mock_audio.events.is_empty(), "Case 10d: audio untouched on sdk_unavailable")
	mgr._simulate_android_missing_singleton = false

	# --- Case 11: GameScreen integration with dismissed & failed mock outcomes ---
	var real_ad := root.get_node_or_null("AdManager")
	var real_econ := root.get_node_or_null("EconomyManager")
	var game_script := load("res://scenes/gameplay/game_screen.gd") as GDScript
	if real_ad != null and real_econ != null and game_script != null:
		var prev_outcome: String = real_ad.debug_mock_outcome
		var prev_delay: float = real_ad.mock_delay_sec
		var prev_coins: int = real_econ.coins
		real_econ.coins = 0
		real_ad.mock_delay_sec = 0.0

		var game: Node = game_script.new()
		root.add_child(game)
		game.start_level(3, false)
		await create_timer(0.45).timeout

		var collected_before: int = game._baskets.slots[0].collected
		real_ad.debug_mock_outcome = "dismissed"
		game._on_fill_basket_pressed(0)
		_assert_eq(game._baskets.slots[0].collected, collected_before, "Case 11a: dismissed fill_basket grants no items")
		_assert_eq(real_econ.coins, 0, "Case 11b: dismissed fill_basket does not deduct coins")
		_assert(game._room_world.camera.input_enabled, "Case 11c: camera input restored after dismissed fill_basket")

		game._on_unlock_basket_pressed()
		_assert(not game._baskets.slots[2].unlocked, "Case 11d: dismissed unlock_basket does not unlock 3rd basket")
		_assert(game._room_world.camera.input_enabled, "Case 11e: camera input restored after dismissed unlock_basket")

		game._on_unlock_tray_slot_pressed(5)
		_assert_eq(game._tray.unlocked_slots, 5, "Case 11f: dismissed unlock_tray_slot does not unlock slot 6")
		_assert(game._room_world.camera.input_enabled, "Case 11g: camera input restored after dismissed unlock_tray_slot")

		real_ad.debug_mock_outcome = "failed"
		game._on_fill_basket_pressed(0)
		_assert_eq(game._baskets.slots[0].collected, collected_before, "Case 11h: failed fill_basket grants no items")
		_assert(game._room_world.camera.input_enabled, "Case 11i: camera input restored after failed fill_basket")

		game._on_unlock_basket_pressed()
		_assert(not game._baskets.slots[2].unlocked, "Case 11j: failed unlock_basket does not unlock 3rd basket")
		_assert(game._room_world.camera.input_enabled, "Case 11k: camera input restored after failed unlock_basket")

		game._on_unlock_tray_slot_pressed(5)
		_assert_eq(game._tray.unlocked_slots, 5, "Case 11l: failed unlock_tray_slot does not unlock slot 6")
		_assert(game._room_world.camera.input_enabled, "Case 11m: camera input restored after failed unlock_tray_slot")

		# Verify camera locked & _process paused while ad is actively in progress
		real_ad._force_manual_sdk_mode = true
		game._on_unlock_basket_pressed()
		_assert(real_ad.is_ad_in_progress(), "Case 11n: ad in progress during manual unlock_basket")
		_assert(not game._room_world.camera.input_enabled, "Case 11o: camera input locked while ad in progress")
		var elapsed_before: float = game._elapsed_time
		game._process(0.5)
		_assert(is_equal_approx(game._elapsed_time, elapsed_before), "Case 11p: _process pauses elapsed_time while ad in progress")
		real_ad.on_sdk_ad_failed("ad_load_failed")
		_assert(game._room_world.camera.input_enabled, "Case 11q: camera input restored after async ad failure")
		real_ad._force_manual_sdk_mode = false

		real_ad.debug_mock_outcome = prev_outcome
		real_ad.mock_delay_sec = prev_delay
		real_econ.coins = prev_coins
		if real_save != null and real_save.has_method("clear_active_session"):
			real_save.clear_active_session()
		game.queue_free()
		await process_frame
	else:
		_assert(false, "Case 11: GameScreen/AdManager/EconomyManager missing")

	mgr.queue_free()
	mock_audio.queue_free()
	await process_frame

	print("AdManager check summary: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
