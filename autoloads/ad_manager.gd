extends Node
## Quản lý Google AdMob Rewarded Ad (Poing Studios AdMob v5.1.0) cho Android.
## Chỉ tích hợp Rewarded Ad (không Banner, không Interstitial).

signal rewarded_ad_completed(placement: String)
signal rewarded_ad_failed(placement: String, reason: String)
signal rewarded_ad_dismissed(placement: String)

const FORCE_TEST_ADS_IN_DEBUG: bool = true

# Google Official Test AdMob Rewarded Unit ID (Android)
const TEST_ANDROID_REWARDED_ID: String = "ca-app-pub-3940256099942544/5224354917"

# Production Android Rewarded Unit ID (tạm dùng Google Test ID, đổi khi phát hành thực tế)
const PROD_ANDROID_REWARDED_ID: String = "ca-app-pub-3940256099942544/5224354917"

const UMP_TIMEOUT_SEC: float = 5.0
const AD_LOAD_TIMEOUT_SEC: float = 12.0
const DISMISS_GRACE_SEC: float = 0.6
const RESUME_WATCHDOG_SEC: float = 2.0
const RETRY_BACKOFF_SECS: Array[float] = [3.0, 6.0, 15.0, 30.0]

# Runtime / test hooks
var _is_android_runtime: bool = false
var _force_manual_sdk_mode: bool = false
var _simulate_android_missing_singleton: bool = false
var _audio_manager_override: Node = null
var debug_mock_outcome: String = "rewarded" # "rewarded" | "dismissed" | "failed"
var mock_delay_sec: float = 0.0

var _mobile_ads_init_started: bool = false
var _ump_in_progress: bool = false
var _is_initialized: bool = false
var _is_loading: bool = false
var _load_gen: int = 0
var _retry_attempt: int = 0

var _ad_in_progress: bool = false
var _ad_showing: bool = false
var _show_when_loaded: bool = false
var _show_requested: bool = false
var _reward_earned_pending: bool = false
var _awaiting_dismiss_grace: bool = false
var _audio_paused_by_ad: bool = false
var _ad_gen: int = 0
var _dismiss_grace_gen: int = 0
var _resume_watchdog_gen: int = 0
var _active_placement: String = ""
var _pending_on_rewarded: Callable = Callable()
var _pending_on_failed: Callable = Callable()
var _loaded_unit_id: String = ""
var _loading_unit_id: String = ""

var _load_timeout_timer: Timer
var _retry_timer: Timer
var _dismiss_grace_timer: Timer
var _resume_watchdog_timer: Timer
var _ump_timeout_timer: Timer

# Poing Studios AdMob v5.1.0 references (giữ ở member để tránh bị GC)
var _rewarded_ad: RewardedAd
var _pending_destroy_ad: RewardedAd
var _ad_loader: RewardedAdLoader
var _consent_form: ConsentForm
var _init_listener: OnInitializationCompleteListener
var _load_callback: RewardedAdLoadCallback
var _content_callback: FullScreenContentCallback
var _reward_listener: OnUserEarnedRewardListener


func _ready() -> void:
	_is_android_runtime = (OS.get_name() == "Android") and Engine.has_singleton("PoingGodotAdMob")

	_load_timeout_timer = Timer.new()
	_load_timeout_timer.one_shot = true
	_load_timeout_timer.wait_time = AD_LOAD_TIMEOUT_SEC
	_load_timeout_timer.timeout.connect(_on_load_timeout)
	add_child(_load_timeout_timer)

	_retry_timer = Timer.new()
	_retry_timer.one_shot = true
	_retry_timer.timeout.connect(_on_retry_timeout)
	add_child(_retry_timer)

	_dismiss_grace_timer = Timer.new()
	_dismiss_grace_timer.one_shot = true
	_dismiss_grace_timer.wait_time = DISMISS_GRACE_SEC
	_dismiss_grace_timer.timeout.connect(_on_dismiss_grace_timeout)
	add_child(_dismiss_grace_timer)

	_resume_watchdog_timer = Timer.new()
	_resume_watchdog_timer.one_shot = true
	_resume_watchdog_timer.wait_time = RESUME_WATCHDOG_SEC
	_resume_watchdog_timer.timeout.connect(_on_resume_watchdog_timeout)
	add_child(_resume_watchdog_timer)

	_ump_timeout_timer = Timer.new()
	_ump_timeout_timer.one_shot = true
	_ump_timeout_timer.wait_time = UMP_TIMEOUT_SEC
	_ump_timeout_timer.timeout.connect(_on_ump_timeout)
	add_child(_ump_timeout_timer)

	if not OS.is_debug_build() and PROD_ANDROID_REWARDED_ID == TEST_ANDROID_REWARDED_ID:
		push_warning("AdManager: PROD_ANDROID_REWARDED_ID is still using Google TEST_ANDROID_REWARDED_ID. Replace with Production Unit ID before release.")

	if _is_android_runtime:
		_setup_sdk_listeners()
		_request_ump_consent()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED:
		if _ad_in_progress and _ad_showing and not _awaiting_dismiss_grace:
			_resume_watchdog_gen = _ad_gen
			if _resume_watchdog_timer != null:
				_resume_watchdog_timer.start(RESUME_WATCHDOG_SEC)


func _exit_tree() -> void:
	if _load_timeout_timer != null:
		_load_timeout_timer.stop()
	if _retry_timer != null:
		_retry_timer.stop()
	if _dismiss_grace_timer != null:
		_dismiss_grace_timer.stop()
	if _resume_watchdog_timer != null:
		_resume_watchdog_timer.stop()
	if _ump_timeout_timer != null:
		_ump_timeout_timer.stop()
	if _rewarded_ad != null:
		_rewarded_ad.destroy()
		_rewarded_ad = null
	_destroy_pending_ad()
	if _audio_paused_by_ad:
		_set_ad_audio_paused(false)


func _use_test_ads() -> bool:
	return FORCE_TEST_ADS_IN_DEBUG and OS.is_debug_build()


func _is_pc_mock_mode() -> bool:
	if _simulate_android_missing_singleton:
		return false
	return (not _is_android_runtime) and (OS.has_feature("editor") or not OS.has_feature("android"))


func is_android_runtime() -> bool:
	return _is_android_runtime


func is_sdk_initialized() -> bool:
	return _is_initialized


func is_ad_in_progress() -> bool:
	return _ad_in_progress


func is_rewarded_ready() -> bool:
	if _is_android_runtime:
		return _rewarded_ad != null
	return _is_pc_mock_mode()


func is_rewarded_loading() -> bool:
	return _is_loading


func get_active_rewarded_unit_id() -> String:
	return _resolve_rewarded_unit_id()


func show_rewarded(placement: String, on_rewarded: Callable, on_failed: Callable = Callable()) -> bool:
	if _ad_in_progress:
		return false
	_ad_in_progress = true
	_ad_showing = false
	_show_when_loaded = false
	_show_requested = false
	_reward_earned_pending = false
	_awaiting_dismiss_grace = false
	_active_placement = placement
	_pending_on_rewarded = on_rewarded
	_pending_on_failed = on_failed
	_ad_gen += 1
	var my_gen := _ad_gen
	if _dismiss_grace_timer != null:
		_dismiss_grace_timer.stop()
	if _resume_watchdog_timer != null:
		_resume_watchdog_timer.stop()

	if _force_manual_sdk_mode:
		if _load_timeout_timer != null:
			_load_timeout_timer.start(AD_LOAD_TIMEOUT_SEC)
		return true

	if _is_android_runtime:
		var target_unit_id := _resolve_rewarded_unit_id()
		if target_unit_id.is_empty():
			on_sdk_ad_failed("ad_not_configured")
			return true
		if _load_timeout_timer != null:
			_load_timeout_timer.start(AD_LOAD_TIMEOUT_SEC)
		if _rewarded_ad != null and _loaded_unit_id == target_unit_id:
			_show_requested = true
			_set_ad_audio_paused(true)
			_rewarded_ad.show(_reward_listener)
		else:
			if _rewarded_ad != null:
				_rewarded_ad.destroy()
				_rewarded_ad = null
				_loaded_unit_id = ""
			_show_when_loaded = true
			if not _mobile_ads_init_started and not _ump_in_progress:
				_initialize_mobile_ads()
			else:
				_preload_rewarded()
		return true

	if _is_pc_mock_mode():
		if mock_delay_sec <= 0.0:
			_complete_mock_rewarded()
		else:
			if _load_timeout_timer != null:
				_load_timeout_timer.start(AD_LOAD_TIMEOUT_SEC)
			_simulate_rewarded_ad_async(my_gen)
		return true

	# Bản Android thật nhưng thiếu singleton PoingGodotAdMob: báo lỗi an toàn, tuyệt đối không cấp thưởng miễn phí
	on_sdk_ad_failed("sdk_unavailable")
	return true


func _resolve_rewarded_unit_id() -> String:
	if _use_test_ads():
		return TEST_ANDROID_REWARDED_ID
	var prod_id := PROD_ANDROID_REWARDED_ID.strip_edges()
	if prod_id.is_empty():
		push_error("AdManager: Missing Production Android Rewarded Unit ID")
		return ""
	return prod_id


func _setup_sdk_listeners() -> void:
	_init_listener = OnInitializationCompleteListener.new()
	_init_listener.on_initialization_complete = func(_status: InitializationStatus) -> void:
		call_deferred("_on_sdk_init_complete")

	_content_callback = FullScreenContentCallback.new()
	_content_callback.on_ad_showed_full_screen_content = func() -> void:
		call_deferred("on_sdk_ad_showed")
	_content_callback.on_ad_failed_to_show_full_screen_content = func(_err: AdError) -> void:
		call_deferred("on_sdk_ad_failed", "ad_show_failed")
	_content_callback.on_ad_dismissed_full_screen_content = func() -> void:
		call_deferred("on_sdk_ad_dismissed")

	_reward_listener = OnUserEarnedRewardListener.new()
	_reward_listener.on_user_earned_reward = func(_item: RewardedItem) -> void:
		call_deferred("on_sdk_reward_earned")


func _request_ump_consent() -> void:
	if not Engine.has_singleton("PoingGodotAdMobConsentInformation") or not Engine.has_singleton("PoingGodotAdMobUserMessagingPlatform"):
		_initialize_mobile_ads()
		return
	_ump_in_progress = true
	if _ump_timeout_timer != null:
		_ump_timeout_timer.start(UMP_TIMEOUT_SEC)
	var request := ConsentRequestParameters.new()
	UserMessagingPlatform.consent_information.update(
		request,
		_on_ump_update_success,
		_on_ump_update_failure
	)


func _finish_ump_and_init() -> void:
	_ump_in_progress = false
	if _ump_timeout_timer != null:
		_ump_timeout_timer.stop()
	_initialize_mobile_ads()


func _on_ump_timeout() -> void:
	if not is_inside_tree() or not _ump_in_progress:
		return
	_finish_ump_and_init()


func _on_ump_update_success() -> void:
	if UserMessagingPlatform.consent_information.get_is_consent_form_available():
		UserMessagingPlatform.load_consent_form(_on_ump_form_loaded, _on_ump_form_failed)
	else:
		_finish_ump_and_init()


func _on_ump_update_failure(_error: FormError) -> void:
	_finish_ump_and_init()


func _on_ump_form_loaded(form: ConsentForm) -> void:
	_consent_form = form
	var status := UserMessagingPlatform.consent_information.get_consent_status()
	if status == ConsentInformation.ConsentStatus.REQUIRED:
		if _ump_timeout_timer != null:
			_ump_timeout_timer.stop()
		form.show(_on_ump_form_dismissed)
	else:
		_consent_form = null
		_finish_ump_and_init()


func _on_ump_form_failed(_error: FormError) -> void:
	_consent_form = null
	_finish_ump_and_init()


func _on_ump_form_dismissed(_error: FormError) -> void:
	_consent_form = null
	_finish_ump_and_init()


func _initialize_mobile_ads() -> void:
	if _mobile_ads_init_started or not _is_android_runtime:
		return
	_mobile_ads_init_started = true
	MobileAds.initialize(_init_listener)


func _on_sdk_init_complete() -> void:
	_is_initialized = true
	_preload_rewarded()


func _preload_rewarded() -> void:
	if not _is_android_runtime or not _is_initialized or _is_loading:
		return
	var unit_id := _resolve_rewarded_unit_id()
	if unit_id.is_empty():
		if _ad_in_progress and _show_when_loaded:
			_show_when_loaded = false
			on_sdk_ad_failed("ad_not_configured")
		return
	if _retry_timer != null:
		_retry_timer.stop()
	_load_gen += 1
	var my_load_gen := _load_gen
	_is_loading = true
	_loading_unit_id = unit_id
	_load_callback = RewardedAdLoadCallback.new()
	_load_callback.on_ad_loaded = func(ad: RewardedAd) -> void:
		call_deferred("_on_sdk_ad_loaded", ad, my_load_gen)
	_load_callback.on_ad_failed_to_load = func(err: LoadAdError) -> void:
		var msg := ("code=%d msg=%s" % [err.code, err.message]) if err != null else "ad_load_failed"
		if OS.is_debug_build():
			push_warning("AdManager Rewarded load failed: %s" % msg)
		call_deferred("_on_sdk_ad_failed_to_load", msg, my_load_gen)
	_ad_loader = RewardedAdLoader.new()
	_ad_loader.load(unit_id, AdRequest.new(), _load_callback)


func _on_sdk_ad_loaded(ad: RewardedAd, load_gen: int = -1) -> void:
	if load_gen != -1 and load_gen != _load_gen:
		if ad != null:
			ad.destroy()
		return
	_is_loading = false
	_retry_attempt = 0
	if _rewarded_ad != null:
		_rewarded_ad.destroy()
	ad.full_screen_content_callback = _content_callback
	_rewarded_ad = ad
	_loaded_unit_id = _loading_unit_id
	if _ad_in_progress and _show_when_loaded:
		var target_unit_id := _resolve_rewarded_unit_id()
		if _loaded_unit_id == target_unit_id:
			_show_when_loaded = false
			_show_requested = true
			_set_ad_audio_paused(true)
			_rewarded_ad.show(_reward_listener)
		else:
			_rewarded_ad.destroy()
			_rewarded_ad = null
			_loaded_unit_id = ""
			_preload_rewarded()


func _on_sdk_ad_failed_to_load(_reason: String, load_gen: int = -1) -> void:
	if load_gen != -1 and load_gen != _load_gen:
		return
	_is_loading = false
	if _ad_in_progress and _show_when_loaded:
		_show_when_loaded = false
		on_sdk_ad_failed("ad_load_failed")
	if _is_android_runtime and _is_initialized and _retry_timer != null:
		var idx := mini(_retry_attempt, RETRY_BACKOFF_SECS.size() - 1)
		_retry_attempt += 1
		_retry_timer.start(RETRY_BACKOFF_SECS[idx])


func _on_retry_timeout() -> void:
	if not is_inside_tree() or not _is_android_runtime or not _is_initialized:
		return
	if _rewarded_ad == null and not _is_loading:
		_preload_rewarded()


func _on_load_timeout() -> void:
	if not is_inside_tree() or not _ad_in_progress or _ad_showing:
		return
	on_sdk_ad_failed("timeout")


func _on_dismiss_grace_timeout() -> void:
	if not is_inside_tree() or not _ad_in_progress or not _awaiting_dismiss_grace or _dismiss_grace_gen != _ad_gen:
		return
	_awaiting_dismiss_grace = false
	_destroy_pending_ad()
	_finish_ad(false)


func _on_resume_watchdog_timeout() -> void:
	if not is_inside_tree() or not _ad_in_progress or not _ad_showing or _resume_watchdog_gen != _ad_gen:
		return
	if _reward_earned_pending:
		on_sdk_ad_dismissed()
	else:
		on_sdk_ad_failed("resume_recovery")


func _complete_mock_rewarded() -> void:
	match debug_mock_outcome:
		"failed":
			on_sdk_ad_failed("ad_load_failed")
		"dismissed":
			on_sdk_ad_showed()
			_finish_ad(false)
		_:
			on_sdk_ad_showed()
			on_sdk_reward_earned()
			on_sdk_ad_dismissed()


func _simulate_rewarded_ad_async(gen: int) -> void:
	await get_tree().create_timer(mock_delay_sec).timeout
	if not is_inside_tree() or not _ad_in_progress or gen != _ad_gen:
		return
	_complete_mock_rewarded()


func on_sdk_ad_showed() -> void:
	if not _ad_in_progress:
		return
	_ad_showing = true
	_show_when_loaded = false
	_set_ad_audio_paused(true)
	if _load_timeout_timer != null:
		_load_timeout_timer.stop()


func on_sdk_reward_earned() -> void:
	if not _ad_in_progress:
		return
	_reward_earned_pending = true
	if _awaiting_dismiss_grace:
		_awaiting_dismiss_grace = false
		if _dismiss_grace_timer != null:
			_dismiss_grace_timer.stop()
		_destroy_pending_ad()
		_finish_ad(true)


func on_sdk_ad_failed(reason: String = "ad_load_failed") -> void:
	if not _ad_in_progress:
		return
	var was_showing := _ad_showing
	_ad_showing = false
	_show_when_loaded = false
	_awaiting_dismiss_grace = false
	if _resume_watchdog_timer != null:
		_resume_watchdog_timer.stop()
	if reason == "timeout" and not was_showing:
		_load_gen += 1
		_is_loading = false
		_ad_loader = null
	if (reason == "ad_show_failed" or _show_requested) and _rewarded_ad != null:
		_rewarded_ad.destroy()
		_rewarded_ad = null
		_loaded_unit_id = ""
		_preload_rewarded()
	_destroy_pending_ad()
	_finish_ad(false, reason)


func on_sdk_ad_dismissed() -> void:
	if not _ad_in_progress or _awaiting_dismiss_grace:
		return
	_ad_showing = false
	_show_when_loaded = false
	if _load_timeout_timer != null:
		_load_timeout_timer.stop()
	if _resume_watchdog_timer != null:
		_resume_watchdog_timer.stop()
	if _rewarded_ad != null:
		_destroy_pending_ad()
		_pending_destroy_ad = _rewarded_ad
		_rewarded_ad = null
		_loaded_unit_id = ""
		_preload_rewarded()
	if _reward_earned_pending:
		_destroy_pending_ad()
		_finish_ad(true)
	else:
		_awaiting_dismiss_grace = true
		_dismiss_grace_gen = _ad_gen
		if _dismiss_grace_timer != null:
			_dismiss_grace_timer.start(DISMISS_GRACE_SEC)


func _destroy_pending_ad() -> void:
	if _pending_destroy_ad != null:
		_pending_destroy_ad.destroy()
		_pending_destroy_ad = null


func _set_ad_audio_paused(paused: bool) -> void:
	if paused == _audio_paused_by_ad:
		return
	_audio_paused_by_ad = paused
	var audio_mgr := _audio_manager_override
	if audio_mgr == null:
		var tree := get_tree()
		audio_mgr = tree.root.get_node_or_null("AudioManager") if tree != null else null
	if audio_mgr != null and audio_mgr.has_method("set_ad_audio_paused"):
		audio_mgr.call("set_ad_audio_paused", paused)


func _finish_ad(granted: bool, fail_reason: String = "") -> void:
	if not _ad_in_progress:
		return
	var placement := _active_placement
	var on_ok := _pending_on_rewarded
	var on_fail := _pending_on_failed
	_ad_in_progress = false
	_ad_showing = false
	_show_when_loaded = false
	_show_requested = false
	_reward_earned_pending = false
	_awaiting_dismiss_grace = false
	_active_placement = ""
	_pending_on_rewarded = Callable()
	_pending_on_failed = Callable()
	if _load_timeout_timer != null:
		_load_timeout_timer.stop()
	if _dismiss_grace_timer != null:
		_dismiss_grace_timer.stop()
	if _resume_watchdog_timer != null:
		_resume_watchdog_timer.stop()
	_set_ad_audio_paused(false)
	if granted:
		rewarded_ad_completed.emit(placement)
		if on_ok.is_valid():
			on_ok.call()
	elif not fail_reason.is_empty():
		rewarded_ad_failed.emit(placement, fail_reason)
		if on_fail.is_valid():
			on_fail.call(fail_reason)
	else:
		rewarded_ad_dismissed.emit(placement)
		if on_fail.is_valid():
			on_fail.call("dismissed")
