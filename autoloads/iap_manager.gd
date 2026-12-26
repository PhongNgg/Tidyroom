extends Node
## IAPManager: Google Play Billing autoload wired to GodotGooglePlayBilling v3.3.0 (Play Billing Library 9.1.0).
## Supports:
## - Non-Consumable Starter Bundle (one-time, acknowledged)
## - Consumable Coin Packs (token-deduplicated grant, consumed after grant)
## - Automatic reconnect, ack/consume retry backoff, silent restore on startup/resume
## - Safe mock mode in PC Editor / debug builds without the Android plugin singleton
## - Strict lock (no free grants) on Android release builds if plugin singleton is missing.

enum RestoreResult { FOUND, EMPTY, ERROR }

signal store_ready_changed(ready: bool)
signal product_price_updated(sku_id: String, formatted_price: String)
signal purchase_completed(sku_id: String, rewards: Dictionary)
signal purchase_pending(sku_id: String)
signal purchase_cancelled(sku_id: String)
signal purchase_unavailable(sku_id: String, message: String)
signal restore_completed(status: int, reason: String)

const SKU_STARTER := "com.ngpdroid.tidypile.starter"
const SKU_COINS_500 := "com.ngpdroid.tidypile.coins_500"
const SKU_COINS_1500 := "com.ngpdroid.tidypile.coins_1500"
const SKU_COINS_3500 := "com.ngpdroid.tidypile.coins_3500"
const SKU_COINS_8000 := "com.ngpdroid.tidypile.coins_8000"
const SKU_COINS_18000 := "com.ngpdroid.tidypile.coins_18000"

const REAL_MONEY_PACKS := [
	{
		"sku_id": SKU_STARTER,
		"title": "Starter Bundle",
		"subtitle": "2,500 Coins + Full Lives",
		"coins": 2500,
		"fill_tickets": 0,
		"refill_lives": true,
		"price_display": "$1.99",
		"badge": "BEST VALUE",
		"one_time": true,
	},
	{
		"sku_id": SKU_COINS_500,
		"title": "Handful of Coins",
		"subtitle": "500 Coins",
		"coins": 500,
		"fill_tickets": 0,
		"refill_lives": false,
		"price_display": "$0.99",
		"badge": "",
		"one_time": false,
	},
	{
		"sku_id": SKU_COINS_1500,
		"title": "Bag of Coins",
		"subtitle": "1,500 Coins",
		"coins": 1500,
		"fill_tickets": 0,
		"refill_lives": false,
		"price_display": "$2.99",
		"badge": "POPULAR",
		"one_time": false,
	},
	{
		"sku_id": SKU_COINS_3500,
		"title": "Chest of Coins",
		"subtitle": "3,500 Coins (+15% Bonus)",
		"coins": 3500,
		"fill_tickets": 0,
		"refill_lives": false,
		"price_display": "$5.99",
		"badge": "+15%",
		"one_time": false,
	},
	{
		"sku_id": SKU_COINS_8000,
		"title": "Vault of Coins",
		"subtitle": "8,000 Coins (+35% Bonus)",
		"coins": 8000,
		"fill_tickets": 0,
		"refill_lives": false,
		"price_display": "$11.99",
		"badge": "+35%",
		"one_time": false,
	},
	{
		"sku_id": SKU_COINS_18000,
		"title": "Mega Treasury",
		"subtitle": "18,000 Coins (+50% Bonus)",
		"coins": 18000,
		"fill_tickets": 0,
		"refill_lives": false,
		"price_display": "$24.99",
		"badge": "BEST DEAL",
		"one_time": false,
	},
]

const MAX_RECONNECT_DELAY_SEC := 60.0
const BASE_RECONNECT_DELAY_SEC := 4.0
const SYNC_COOLDOWN_SEC := 10.0
const RESTORE_TIMEOUT_SEC := 25.0
const PURCHASE_TIMEOUT_SEC := 60.0
const ACK_RETRY_BASE_SEC := 10.0
const ACK_RETRY_MAX_SEC := 60.0
const MAX_ACK_RETRY_ATTEMPTS := 5

var _client: Object = null
var _save_override: Node = null
var _economy_override: Node = null
var _is_android_runtime: bool = false
var debug_mock_outcome: String = "ok"
var _is_mock_mode: bool = false
var _store_ready: bool = false
var _purchase_in_flight: bool = false
var _active_purchase_sku: String = ""
var _restore_in_flight: bool = false
var _query_in_flight: bool = false
var _loaded_products: Dictionary = {}
var _reconnect_attempt: int = 0
var _reconnect_timer: Timer = null
var _restore_timeout_timer: Timer = null
var _purchase_timeout_timer: Timer = null
var _ack_retry_timer: Timer = null
var _consume_retry_timer: Timer = null
var _ack_retry_attempt: int = 0
var _consume_retry_attempt: int = 0
var _price_cache: Dictionary = {}
var _emitted_success_tokens: Dictionary = {}
var _pending_ack_tokens: Dictionary = {}
var _ack_in_flight_tokens: Dictionary = {}
var _pending_consume_tokens: Dictionary = {}
var _consume_in_flight_tokens: Dictionary = {}
var _is_release_override: int = -1
var _last_sync_msec: int = -1


func _get_save_manager() -> Node:
	if _save_override != null:
		return _save_override
	var tree := get_tree()
	return tree.root.get_node_or_null("SaveManager") if tree != null else null


func _get_economy_manager() -> Node:
	if _economy_override != null:
		return _economy_override
	var tree := get_tree()
	return tree.root.get_node_or_null("EconomyManager") if tree != null else null


func _is_release_build() -> bool:
	if _is_release_override == 1:
		return true
	if _is_release_override == 0:
		return false
	return not OS.is_debug_build()


func _log_event(event_tag: String, detail: String = "") -> void:
	var msg: String = "[IAPManager] %s" % event_tag if detail.is_empty() else "[IAPManager] %s: %s" % [event_tag, detail]
	print(msg)


func _ready() -> void:
	_setup_timers()
	var on_android: bool = (OS.get_name() == "Android")
	var has_singleton: bool = Engine.has_singleton("GodotGooglePlayBilling")
	if on_android and has_singleton:
		_is_android_runtime = true
		_is_mock_mode = false
		_client = BillingClient.new()
		_connect_client_signals(_client)
		if _client is Node:
			add_child(_client as Node)
		_start_connection()
	elif on_android and _is_release_build():
		# Android release build without plugin singleton: NEVER grant free items.
		_is_android_runtime = false
		_is_mock_mode = false
		_set_store_ready(false)
		_log_event("unavailable", "GodotGooglePlayBilling singleton missing on Android release")
	else:
		_is_android_runtime = false
		_is_mock_mode = true
		for pack in REAL_MONEY_PACKS:
			_price_cache[String(pack["sku_id"])] = String(pack["price_display"])
		_set_store_ready(true)
		_log_event("mock_mode", "Editor/debug mode active")


func _exit_tree() -> void:
	_stop_all_timers()
	_purchase_in_flight = false
	_active_purchase_sku = ""
	_restore_in_flight = false
	_query_in_flight = false
	_ack_in_flight_tokens.clear()
	_consume_in_flight_tokens.clear()
	_set_store_ready(false)
	if _client != null:
		_disconnect_client_signals(_client)
		if _client.has_method("end_connection"):
			_client.call("end_connection")
		if _client is Node and is_instance_valid(_client):
			(_client as Node).queue_free()
		_client = null


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED:
		sync_purchases_if_needed()


func _setup_timers() -> void:
	if _reconnect_timer == null:
		_reconnect_timer = Timer.new()
		_reconnect_timer.one_shot = true
		_reconnect_timer.timeout.connect(_start_connection)
		add_child(_reconnect_timer)
	if _restore_timeout_timer == null:
		_restore_timeout_timer = Timer.new()
		_restore_timeout_timer.one_shot = true
		_restore_timeout_timer.wait_time = RESTORE_TIMEOUT_SEC
		_restore_timeout_timer.timeout.connect(_on_restore_timeout)
		add_child(_restore_timeout_timer)
	if _purchase_timeout_timer == null:
		_purchase_timeout_timer = Timer.new()
		_purchase_timeout_timer.one_shot = true
		_purchase_timeout_timer.wait_time = PURCHASE_TIMEOUT_SEC
		_purchase_timeout_timer.timeout.connect(_on_purchase_timeout)
		add_child(_purchase_timeout_timer)
	if _ack_retry_timer == null:
		_ack_retry_timer = Timer.new()
		_ack_retry_timer.one_shot = true
		_ack_retry_timer.timeout.connect(_on_ack_retry_timeout)
		add_child(_ack_retry_timer)
	if _consume_retry_timer == null:
		_consume_retry_timer = Timer.new()
		_consume_retry_timer.one_shot = true
		_consume_retry_timer.timeout.connect(_on_consume_retry_timeout)
		add_child(_consume_retry_timer)


func _stop_all_timers() -> void:
	_stop_reconnect_timer()
	_stop_restore_timeout()
	_stop_purchase_timeout()
	_stop_ack_retry_timer()
	_stop_consume_retry_timer()


func _stop_reconnect_timer() -> void:
	if _reconnect_timer != null and not _reconnect_timer.is_stopped():
		_reconnect_timer.stop()


func _stop_restore_timeout() -> void:
	if _restore_timeout_timer != null and not _restore_timeout_timer.is_stopped():
		_restore_timeout_timer.stop()


func _stop_purchase_timeout() -> void:
	if _purchase_timeout_timer != null and not _purchase_timeout_timer.is_stopped():
		_purchase_timeout_timer.stop()


func _stop_ack_retry_timer() -> void:
	if _ack_retry_timer != null and not _ack_retry_timer.is_stopped():
		_ack_retry_timer.stop()


func _stop_consume_retry_timer() -> void:
	if _consume_retry_timer != null and not _consume_retry_timer.is_stopped():
		_consume_retry_timer.stop()


func _is_retryable_billing_error(code: int) -> bool:
	return (
		code == BillingClient.BillingResponseCode.SERVICE_UNAVAILABLE
		or code == BillingClient.BillingResponseCode.NETWORK_ERROR
		or code == BillingClient.BillingResponseCode.SERVICE_DISCONNECTED
		or code == BillingClient.BillingResponseCode.ERROR
		or code == BillingClient.BillingResponseCode.SERVICE_TIMEOUT
	)


func _schedule_ack_retry() -> void:
	if _is_mock_mode or _client == null or _ack_retry_timer == null or _pending_ack_tokens.is_empty():
		return
	if not _ack_retry_timer.is_stopped():
		return
	if _ack_retry_attempt >= MAX_ACK_RETRY_ATTEMPTS:
		_stop_ack_retry_timer()
		_log_event("ack_retry_exhausted", "attempts=%d" % _ack_retry_attempt)
		return
	var delay: float = minf(ACK_RETRY_BASE_SEC * pow(2.0, float(_ack_retry_attempt)), ACK_RETRY_MAX_SEC)
	_ack_retry_attempt += 1
	_ack_retry_timer.start(delay)
	_log_event("ack_retry_scheduled", "attempt=%d delay=%.1fs" % [_ack_retry_attempt, delay])


func _schedule_consume_retry() -> void:
	if _is_mock_mode or _client == null or _consume_retry_timer == null or _pending_consume_tokens.is_empty():
		return
	if not _consume_retry_timer.is_stopped():
		return
	if _consume_retry_attempt >= MAX_ACK_RETRY_ATTEMPTS:
		_stop_consume_retry_timer()
		_log_event("consume_retry_exhausted", "attempts=%d" % _consume_retry_attempt)
		return
	var delay: float = minf(ACK_RETRY_BASE_SEC * pow(2.0, float(_consume_retry_attempt)), ACK_RETRY_MAX_SEC)
	_consume_retry_attempt += 1
	_consume_retry_timer.start(delay)
	_log_event("consume_retry_scheduled", "attempt=%d delay=%.1fs" % [_consume_retry_attempt, delay])


func _on_restore_timeout() -> void:
	if not _restore_in_flight:
		return
	_restore_in_flight = false
	_query_in_flight = false
	_log_event("restore_timeout")
	restore_completed.emit(RestoreResult.ERROR, "timeout")


func _on_purchase_timeout() -> void:
	if not _purchase_in_flight:
		return
	var sku := _active_purchase_sku
	_purchase_in_flight = false
	_active_purchase_sku = ""
	_log_event("purchase_timeout", sku)
	if not sku.is_empty():
		purchase_unavailable.emit(sku, "Store request timed out. Please try again.")


func _on_ack_retry_timeout() -> void:
	if not _store_ready or _client == null or not _client.has_method("acknowledge_purchase"):
		return
	for token_key in _pending_ack_tokens.keys():
		var token := str(token_key)
		if not token.is_empty() and not _ack_in_flight_tokens.has(token):
			_ack_in_flight_tokens[token] = true
			_client.call("acknowledge_purchase", token)


func _on_consume_retry_timeout() -> void:
	if not _store_ready or _client == null or not _client.has_method("consume_purchase"):
		return
	for token_key in _pending_consume_tokens.keys():
		var token := str(token_key)
		if not token.is_empty() and not _consume_in_flight_tokens.has(token):
			_consume_in_flight_tokens[token] = true
			_client.call("consume_purchase", token)


func _schedule_reconnect() -> void:
	if _is_mock_mode or _client == null or _reconnect_timer == null:
		return
	var delay: float = minf(BASE_RECONNECT_DELAY_SEC * pow(2.0, float(_reconnect_attempt)), MAX_RECONNECT_DELAY_SEC)
	_reconnect_attempt = mini(_reconnect_attempt + 1, 10)
	_reconnect_timer.start(delay)
	_log_event("reconnect_scheduled", "attempt=%d delay=%.1fs" % [_reconnect_attempt, delay])


func _connect_client_signals(client: Object) -> void:
	if client == null:
		return
	if client.has_signal("connected") and not client.is_connected("connected", _on_billing_connected):
		client.connect("connected", _on_billing_connected)
	if client.has_signal("disconnected") and not client.is_connected("disconnected", _on_billing_disconnected):
		client.connect("disconnected", _on_billing_disconnected)
	if client.has_signal("connect_error") and not client.is_connected("connect_error", _on_billing_connect_error):
		client.connect("connect_error", _on_billing_connect_error)
	if client.has_signal("query_product_details_response") and not client.is_connected("query_product_details_response", _on_query_product_details_response):
		client.connect("query_product_details_response", _on_query_product_details_response)
	if client.has_signal("query_purchases_response") and not client.is_connected("query_purchases_response", _on_query_purchases_response):
		client.connect("query_purchases_response", _on_query_purchases_response)
	if client.has_signal("on_purchase_updated") and not client.is_connected("on_purchase_updated", _on_purchase_updated):
		client.connect("on_purchase_updated", _on_purchase_updated)
	if client.has_signal("acknowledge_purchase_response") and not client.is_connected("acknowledge_purchase_response", _on_acknowledge_purchase_response):
		client.connect("acknowledge_purchase_response", _on_acknowledge_purchase_response)
	if client.has_signal("consume_purchase_response") and not client.is_connected("consume_purchase_response", _on_consume_purchase_response):
		client.connect("consume_purchase_response", _on_consume_purchase_response)


func _disconnect_client_signals(client: Object) -> void:
	if client == null:
		return
	if client.has_signal("connected") and client.is_connected("connected", _on_billing_connected):
		client.disconnect("connected", _on_billing_connected)
	if client.has_signal("disconnected") and client.is_connected("disconnected", _on_billing_disconnected):
		client.disconnect("disconnected", _on_billing_disconnected)
	if client.has_signal("connect_error") and client.is_connected("connect_error", _on_billing_connect_error):
		client.disconnect("connect_error", _on_billing_connect_error)
	if client.has_signal("query_product_details_response") and client.is_connected("query_product_details_response", _on_query_product_details_response):
		client.disconnect("query_product_details_response", _on_query_product_details_response)
	if client.has_signal("query_purchases_response") and client.is_connected("query_purchases_response", _on_query_purchases_response):
		client.disconnect("query_purchases_response", _on_query_purchases_response)
	if client.has_signal("on_purchase_updated") and client.is_connected("on_purchase_updated", _on_purchase_updated):
		client.disconnect("on_purchase_updated", _on_purchase_updated)
	if client.has_signal("acknowledge_purchase_response") and client.is_connected("acknowledge_purchase_response", _on_acknowledge_purchase_response):
		client.disconnect("acknowledge_purchase_response", _on_acknowledge_purchase_response)
	if client.has_signal("consume_purchase_response") and client.is_connected("consume_purchase_response", _on_consume_purchase_response):
		client.disconnect("consume_purchase_response", _on_consume_purchase_response)


func _set_store_ready(ready: bool) -> void:
	if _store_ready == ready:
		return
	_store_ready = ready
	store_ready_changed.emit(ready)


func _start_connection() -> void:
	if _client == null or not _client.has_method("start_connection"):
		return
	_log_event("connecting")
	_client.call("start_connection")


func _all_sku_ids() -> PackedStringArray:
	var ids := PackedStringArray()
	for pack in REAL_MONEY_PACKS:
		ids.append(String(pack["sku_id"]))
	return ids


func _query_product_details() -> void:
	if _client == null or not _client.has_method("query_product_details"):
		return
	_client.call("query_product_details", _all_sku_ids(), BillingClient.ProductType.INAPP)


func _query_existing_purchases() -> void:
	if _client == null or not _client.has_method("query_purchases"):
		return
	_query_in_flight = true
	_last_sync_msec = Time.get_ticks_msec()
	_client.call("query_purchases", BillingClient.ProductType.INAPP)


func is_android_billing_available() -> bool:
	return _is_android_runtime and _client != null


func is_store_ready() -> bool:
	return _store_ready


func is_busy() -> bool:
	return _purchase_in_flight or _restore_in_flight


func get_pack(sku_id: String) -> Dictionary:
	for p in REAL_MONEY_PACKS:
		if String(p["sku_id"]) == sku_id:
			return p
	return {}


func get_formatted_price(sku_id: String) -> String:
	if _price_cache.has(sku_id):
		return str(_price_cache[sku_id])
	var pack := get_pack(sku_id)
	if not pack.is_empty():
		return String(pack.get("price_display", ""))
	return ""


func is_one_time_purchased(sku_id: String) -> bool:
	var sm := _get_save_manager()
	if sm != null and sm.has_method("is_iap_one_time_owned"):
		return bool(sm.call("is_iap_one_time_owned", sku_id))
	if sm != null and sm.get("data") is Dictionary:
		var bought: Variant = (sm.get("data") as Dictionary).get("iap_one_time_owned", [])
		if bought is Array:
			return (bought as Array).has(sku_id)
	return false


func _has_granted_token(token: String) -> bool:
	if token.is_empty():
		return false
	var sm := _get_save_manager()
	if sm != null and sm.has_method("has_granted_purchase_token"):
		return bool(sm.call("has_granted_purchase_token", token))
	return false


func _mark_token_granted(token: String) -> void:
	if token.is_empty():
		return
	var sm := _get_save_manager()
	if sm != null and sm.has_method("mark_purchase_token_granted"):
		sm.call("mark_purchase_token_granted", token, true)


func _mark_one_time_owned(sku_id: String) -> void:
	var sm := _get_save_manager()
	if sm != null and sm.has_method("mark_iap_one_time_owned"):
		sm.call("mark_iap_one_time_owned", sku_id, true)


func _grant_pack_rewards(pack: Dictionary, token: String = "") -> Dictionary:
	var sku_id := String(pack["sku_id"])
	var is_one_time := bool(pack.get("one_time", false))
	if is_one_time:
		if is_one_time_purchased(sku_id):
			if not token.is_empty():
				_mark_token_granted(token)
			return {"granted": false, "rewards": {}}
	else:
		if not token.is_empty() and _has_granted_token(token):
			return {"granted": false, "rewards": {}}

	var c := int(pack.get("coins", 0))
	var f := int(pack.get("fill_tickets", 0))
	var r := bool(pack.get("refill_lives", false))
	var eco := _get_economy_manager()
	if eco != null:
		if c > 0 and eco.has_method("add_coins"):
			eco.call("add_coins", c)
		if f > 0 and eco.has_method("add_fill_tickets"):
			eco.call("add_fill_tickets", f)
		if r and eco.has_method("refill_all_lives_free"):
			eco.call("refill_all_lives_free")
	if is_one_time:
		_mark_one_time_owned(sku_id)
	if not token.is_empty():
		_mark_token_granted(token)
	return {"granted": true, "rewards": {"coins": c, "fill_tickets": f, "refill_lives": r}}


func _handle_mock_purchase(pack: Dictionary) -> void:
	var sku_id := String(pack["sku_id"])
	var outcome := debug_mock_outcome if OS.is_debug_build() else "ok"
	match outcome:
		"failed":
			_log_event("mock_purchase_failed", sku_id)
			purchase_unavailable.emit(sku_id, "Purchase failed. Please try again.")
		"unavailable":
			_log_event("mock_purchase_unavailable", sku_id)
			purchase_unavailable.emit(sku_id, "Store is currently unavailable.")
		"cancelled":
			_log_event("mock_purchase_cancelled", sku_id)
			purchase_cancelled.emit(sku_id)
		"pending":
			_log_event("mock_purchase_pending", sku_id)
			purchase_pending.emit(sku_id)
		_:
			_log_event("mock_purchase_ok", sku_id)
			var res := _grant_pack_rewards(pack)
			if bool(res["granted"]):
				purchase_completed.emit(sku_id, res["rewards"])


func request_purchase(sku_id: String) -> void:
	if is_busy():
		return
	var pack := get_pack(sku_id)
	if pack.is_empty():
		purchase_unavailable.emit(sku_id, "Pack not found.")
		return
	if bool(pack.get("one_time", false)) and is_one_time_purchased(sku_id):
		purchase_unavailable.emit(sku_id, "Already purchased!")
		return
	if _is_mock_mode:
		_handle_mock_purchase(pack)
		return
	_launch_purchase(sku_id, pack)


func _launch_purchase(sku_id: String, pack: Dictionary) -> void:
	if not is_android_billing_available() or not _store_ready:
		_log_event("purchase_error", "store_unavailable (%s)" % sku_id)
		purchase_unavailable.emit(sku_id, "Store is currently unavailable.")
		return
	if not _loaded_products.has(sku_id):
		_query_product_details()
	_purchase_in_flight = true
	_active_purchase_sku = sku_id
	if _purchase_timeout_timer != null:
		_purchase_timeout_timer.start(PURCHASE_TIMEOUT_SEC)
	var launch_res: Variant = _client.call("purchase", sku_id)
	if launch_res is Dictionary:
		var code: int = int((launch_res as Dictionary).get("response_code", BillingClient.BillingResponseCode.OK))
		if code != BillingClient.BillingResponseCode.OK:
			_stop_purchase_timeout()
			_purchase_in_flight = false
			_active_purchase_sku = ""
			if code == BillingClient.BillingResponseCode.USER_CANCELED:
				_log_event("purchase_cancelled", "launch_cancelled (%s)" % sku_id)
				purchase_cancelled.emit(sku_id)
			elif code == BillingClient.BillingResponseCode.ITEM_ALREADY_OWNED:
				if bool(pack.get("one_time", false)):
					_log_event("purchase_already_owned", sku_id)
					var res := _grant_pack_rewards(pack)
					_query_existing_purchases()
					if bool(res["granted"]):
						purchase_completed.emit(sku_id, res["rewards"])
					else:
						purchase_unavailable.emit(sku_id, "Already purchased!")
				else:
					# Consumable left unconsumed from an earlier session -> recover & consume via query_purchases
					_log_event("consumable_already_owned", sku_id)
					_query_existing_purchases()
					purchase_pending.emit(sku_id)
			elif code == BillingClient.BillingResponseCode.SERVICE_UNAVAILABLE or code == BillingClient.BillingResponseCode.BILLING_UNAVAILABLE or code == BillingClient.BillingResponseCode.NETWORK_ERROR:
				_log_event("purchase_error", "unavailable_code_%d (%s)" % [code, sku_id])
				purchase_unavailable.emit(sku_id, "Store is currently unavailable.")
			else:
				_log_event("purchase_error", "code_%d (%s)" % [code, sku_id])
				purchase_unavailable.emit(sku_id, "Purchase failed. Please try again.")


func restore_purchases() -> void:
	if is_busy():
		return
	if _is_mock_mode:
		var found := false
		for pack in REAL_MONEY_PACKS:
			if bool(pack.get("one_time", false)) and is_one_time_purchased(String(pack["sku_id"])):
				found = true
				break
		_log_event("mock_restore", "found=%s" % str(found))
		restore_completed.emit(RestoreResult.FOUND if found else RestoreResult.EMPTY, "")
		return
	if not is_android_billing_available() or not _store_ready:
		_log_event("restore_unavailable")
		restore_completed.emit(RestoreResult.ERROR, "unavailable")
		return
	_restore_in_flight = true
	if _restore_timeout_timer != null:
		_restore_timeout_timer.start(RESTORE_TIMEOUT_SEC)
	if not _query_in_flight:
		_query_existing_purchases()


func sync_purchases_if_needed() -> void:
	if not _store_ready or is_busy() or _query_in_flight:
		return
	if not is_android_billing_available():
		return
	if not _ack_in_flight_tokens.is_empty() or not _consume_in_flight_tokens.is_empty():
		return
	var now_msec: int = Time.get_ticks_msec()
	if _last_sync_msec >= 0 and (now_msec - _last_sync_msec) < int(SYNC_COOLDOWN_SEC * 1000.0):
		return
	_query_existing_purchases()


func _on_billing_connected() -> void:
	_reconnect_attempt = 0
	_stop_reconnect_timer()
	_set_store_ready(true)
	_log_event("connected")
	_query_product_details()
	_query_existing_purchases()


func _on_billing_disconnected() -> void:
	var was_restore: bool = _restore_in_flight
	_stop_restore_timeout()
	_stop_purchase_timeout()
	_stop_ack_retry_timer()
	_stop_consume_retry_timer()
	_purchase_in_flight = false
	_active_purchase_sku = ""
	_restore_in_flight = false
	_query_in_flight = false
	_ack_in_flight_tokens.clear()
	_consume_in_flight_tokens.clear()
	_set_store_ready(false)
	_log_event("disconnected")
	if was_restore:
		restore_completed.emit(RestoreResult.ERROR, "unavailable")
	_schedule_reconnect()


func _on_billing_connect_error(response_code: int, debug_message: String) -> void:
	var was_restore: bool = _restore_in_flight
	_stop_restore_timeout()
	_stop_purchase_timeout()
	_stop_ack_retry_timer()
	_stop_consume_retry_timer()
	_purchase_in_flight = false
	_active_purchase_sku = ""
	_restore_in_flight = false
	_query_in_flight = false
	_ack_in_flight_tokens.clear()
	_consume_in_flight_tokens.clear()
	_set_store_ready(false)
	_log_event("connect_error", "code=%d msg=%s" % [response_code, debug_message])
	if was_restore:
		restore_completed.emit(RestoreResult.ERROR, "unavailable")
	_schedule_reconnect()


func _on_query_product_details_response(response: Dictionary) -> void:
	var code: int = int(response.get("response_code", -1))
	if code != BillingClient.BillingResponseCode.OK:
		_log_event("query_products_error", "code=%d" % code)
		return
	var details_list: Variant = response.get("product_details", [])
	if not (details_list is Array):
		return
	for raw_item: Variant in details_list:
		if not (raw_item is Dictionary):
			continue
		var item: Dictionary = raw_item
		var pid: String = str(item.get("product_id", ""))
		if pid.is_empty():
			continue
		var price: String = _extract_formatted_price(item)
		if not price.is_empty():
			_price_cache[pid] = price
			_loaded_products[pid] = true
			product_price_updated.emit(pid, price)


func _extract_formatted_price(product_dict: Dictionary) -> String:
	# GodotGooglePlayBilling v3.3.0 (Billing Library 9.x) uses one_time_purchase_offer_details_list
	var offers_list: Variant = product_dict.get("one_time_purchase_offer_details_list", null)
	if offers_list is Array and not (offers_list as Array).is_empty():
		var first_offer: Variant = (offers_list as Array)[0]
		if first_offer is Dictionary:
			return str((first_offer as Dictionary).get("formatted_price", ""))
	# Fallback for legacy single-offer payload shape
	var single_offer: Variant = product_dict.get("one_time_purchase_offer_details", null)
	if single_offer is Dictionary:
		return str((single_offer as Dictionary).get("formatted_price", ""))
	return ""


func _purchase_product_ids(purchase: Dictionary) -> Array[String]:
	var ids: Array[String] = []
	var product_ids: Variant = purchase.get("product_ids", [])
	if product_ids is PackedStringArray:
		for pid in (product_ids as PackedStringArray):
			ids.append(String(pid))
	elif product_ids is Array:
		for pid: Variant in product_ids:
			ids.append(str(pid))
	return ids


func _process_purchase_dict(purchase: Dictionary, emit_success_signal: bool) -> Dictionary:
	var result := {"one_time_found": false, "one_time_newly_granted": false, "consumable_recovered": false}
	var state: int = int(purchase.get("purchase_state", BillingClient.PurchaseState.UNSPECIFIED_STATE))
	var token: String = str(purchase.get("purchase_token", ""))
	var acknowledged: bool = bool(purchase.get("is_acknowledged", false))

	for sku_id in _purchase_product_ids(purchase):
		var pack := get_pack(sku_id)
		if pack.is_empty():
			continue
		var is_one_time := bool(pack.get("one_time", false))

		if is_one_time:
			if state == BillingClient.PurchaseState.PURCHASED:
				var grant_res := _grant_pack_rewards(pack, token)
				var granted_now := bool(grant_res["granted"])
				result["one_time_found"] = true
				if granted_now:
					result["one_time_newly_granted"] = true
				if not acknowledged and not token.is_empty():
					_pending_ack_tokens[token] = true
					if not _ack_in_flight_tokens.has(token) and _client != null and _client.has_method("acknowledge_purchase"):
						_ack_in_flight_tokens[token] = true
						_client.call("acknowledge_purchase", token)
				elif acknowledged and not token.is_empty():
					_pending_ack_tokens.erase(token)
					_ack_in_flight_tokens.erase(token)
				if emit_success_signal or granted_now:
					var dedupe_key: String = "%s:%s" % [sku_id, token if not token.is_empty() else "ok"]
					if not _emitted_success_tokens.has(dedupe_key):
						_emitted_success_tokens[dedupe_key] = true
						_log_event("purchase_ok", sku_id)
						var rewards: Dictionary = grant_res["rewards"] if granted_now else {
							"coins": int(pack.get("coins", 0)),
							"fill_tickets": int(pack.get("fill_tickets", 0)),
							"refill_lives": bool(pack.get("refill_lives", false)),
						}
						purchase_completed.emit(sku_id, rewards)
			elif state == BillingClient.PurchaseState.PENDING:
				_log_event("purchase_pending", sku_id)
				if emit_success_signal:
					purchase_pending.emit(sku_id)
		else:
			if state == BillingClient.PurchaseState.PURCHASED:
				if token.is_empty():
					_log_event("purchase_error", "missing_token (%s)" % sku_id)
				else:
					var dedupe_key: String = "%s:%s" % [sku_id, token]
					var grant_res := _grant_pack_rewards(pack, token)
					var granted_now := bool(grant_res["granted"])
					if granted_now:
						result["consumable_recovered"] = true
					_pending_consume_tokens[token] = true
					if not _consume_in_flight_tokens.has(token) and _client != null and _client.has_method("consume_purchase"):
						_consume_in_flight_tokens[token] = true
						_client.call("consume_purchase", token)
					if (emit_success_signal or granted_now) and not _emitted_success_tokens.has(dedupe_key):
						_emitted_success_tokens[dedupe_key] = true
						_log_event("purchase_ok", sku_id)
						var rewards: Dictionary = grant_res["rewards"] if granted_now else {
							"coins": int(pack.get("coins", 0)),
							"fill_tickets": int(pack.get("fill_tickets", 0)),
							"refill_lives": bool(pack.get("refill_lives", false)),
						}
						purchase_completed.emit(sku_id, rewards)
			elif state == BillingClient.PurchaseState.PENDING:
				_log_event("purchase_pending", sku_id)
				if emit_success_signal:
					purchase_pending.emit(sku_id)

	return result


func _on_query_purchases_response(response: Dictionary) -> void:
	_stop_restore_timeout()
	var was_restore: bool = _restore_in_flight
	_restore_in_flight = false
	_query_in_flight = false
	var code: int = int(response.get("response_code", -1))
	if code != BillingClient.BillingResponseCode.OK:
		var reason: String = "unavailable" if (
			code == BillingClient.BillingResponseCode.SERVICE_UNAVAILABLE
			or code == BillingClient.BillingResponseCode.BILLING_UNAVAILABLE
			or code == BillingClient.BillingResponseCode.NETWORK_ERROR
		) else ("code_%d" % code)
		_log_event("query_purchases_error", reason)
		if was_restore:
			restore_completed.emit(RestoreResult.ERROR, reason)
		return

	var found_one_time := false
	var newly_restored := false
	var purchases_list: Variant = response.get("purchases", [])
	if purchases_list is Array:
		for raw_purchase: Variant in purchases_list:
			if not (raw_purchase is Dictionary):
				continue
			var res := _process_purchase_dict(raw_purchase as Dictionary, false)
			if bool(res.get("one_time_found", false)):
				found_one_time = true
			if bool(res.get("one_time_newly_granted", false)):
				newly_restored = true
	if was_restore:
		_log_event("restore_ok" if found_one_time else "restore_empty")
		restore_completed.emit(RestoreResult.FOUND if found_one_time else RestoreResult.EMPTY, "")
	elif newly_restored:
		_log_event("silent_restore_ok")
		restore_completed.emit(RestoreResult.FOUND, "")


func _on_purchase_updated(response: Dictionary) -> void:
	_stop_purchase_timeout()
	var active_sku := _active_purchase_sku
	_purchase_in_flight = false
	_active_purchase_sku = ""
	var code: int = int(response.get("response_code", -1))
	if code == BillingClient.BillingResponseCode.OK:
		var purchases_list: Variant = response.get("purchases", [])
		if purchases_list is Array:
			for raw_purchase: Variant in purchases_list:
				if raw_purchase is Dictionary:
					_process_purchase_dict(raw_purchase as Dictionary, true)
	elif code == BillingClient.BillingResponseCode.USER_CANCELED:
		_log_event("purchase_cancelled", "user_canceled (%s)" % active_sku)
		if not active_sku.is_empty():
			purchase_cancelled.emit(active_sku)
	elif code == BillingClient.BillingResponseCode.ITEM_ALREADY_OWNED:
		if active_sku.is_empty():
			_log_event("purchase_already_owned", "unknown_product")
			_query_existing_purchases()
			return
		var pack := get_pack(active_sku)
		if not pack.is_empty() and bool(pack.get("one_time", false)):
			_log_event("purchase_already_owned", active_sku)
			var res := _grant_pack_rewards(pack)
			_query_existing_purchases()
			if bool(res["granted"]):
				purchase_completed.emit(active_sku, res["rewards"])
			else:
				purchase_unavailable.emit(active_sku, "Already purchased!")
		else:
			_log_event("consumable_already_owned", active_sku)
			_query_existing_purchases()
			purchase_pending.emit(active_sku)
	elif code == BillingClient.BillingResponseCode.SERVICE_UNAVAILABLE or code == BillingClient.BillingResponseCode.BILLING_UNAVAILABLE or code == BillingClient.BillingResponseCode.NETWORK_ERROR:
		_log_event("purchase_error", "unavailable_code_%d (%s)" % [code, active_sku])
		if not active_sku.is_empty():
			purchase_unavailable.emit(active_sku, "Store is currently unavailable.")
	else:
		_log_event("purchase_error", "code_%d (%s)" % [code, active_sku])
		if not active_sku.is_empty():
			purchase_unavailable.emit(active_sku, "Purchase failed. Please try again.")


func _on_acknowledge_purchase_response(response: Dictionary) -> void:
	var code: int = int(response.get("response_code", -1))
	var token: String = str(response.get("token", ""))
	var cleared_in_flight := false
	if not token.is_empty():
		_ack_in_flight_tokens.erase(token)
	else:
		cleared_in_flight = not _ack_in_flight_tokens.is_empty()
		_ack_in_flight_tokens.clear()
	if code == BillingClient.BillingResponseCode.OK:
		if not token.is_empty():
			_pending_ack_tokens.erase(token)
		elif cleared_in_flight:
			_pending_ack_tokens.clear()
		if _pending_ack_tokens.is_empty():
			_ack_retry_attempt = 0
			_stop_ack_retry_timer()
		_log_event("purchase_ack_ok")
	elif _is_retryable_billing_error(code) and _ack_retry_attempt < MAX_ACK_RETRY_ATTEMPTS:
		_log_event("purchase_ack_error", "code=%d" % code)
		_schedule_ack_retry()
	else:
		var is_permanent := not _is_retryable_billing_error(code)
		var attempts_used := _ack_retry_attempt
		if not token.is_empty():
			_pending_ack_tokens.erase(token)
		elif cleared_in_flight:
			_pending_ack_tokens.clear()
		if _pending_ack_tokens.is_empty():
			_ack_retry_attempt = 0
			_stop_ack_retry_timer()
		var err_tag := "purchase_ack_permanent_error" if is_permanent else "purchase_ack_retry_exhausted"
		_log_event(err_tag, "code=%d attempts=%d" % [code, attempts_used])


func _on_consume_purchase_response(response: Dictionary) -> void:
	var code: int = int(response.get("response_code", -1))
	var token: String = str(response.get("token", ""))
	var cleared_in_flight := false
	if not token.is_empty():
		_consume_in_flight_tokens.erase(token)
	else:
		cleared_in_flight = not _consume_in_flight_tokens.is_empty()
		_consume_in_flight_tokens.clear()
	if code == BillingClient.BillingResponseCode.OK:
		if not token.is_empty():
			_pending_consume_tokens.erase(token)
		elif cleared_in_flight:
			_pending_consume_tokens.clear()
		if _pending_consume_tokens.is_empty():
			_consume_retry_attempt = 0
			_stop_consume_retry_timer()
		_log_event("purchase_consume_ok")
	elif _is_retryable_billing_error(code) and _consume_retry_attempt < MAX_ACK_RETRY_ATTEMPTS:
		_log_event("purchase_consume_error", "code=%d" % code)
		_schedule_consume_retry()
	else:
		var is_permanent := not _is_retryable_billing_error(code)
		var attempts_used := _consume_retry_attempt
		if not token.is_empty():
			_pending_consume_tokens.erase(token)
		elif cleared_in_flight:
			_pending_consume_tokens.clear()
		if _pending_consume_tokens.is_empty():
			_consume_retry_attempt = 0
			_stop_consume_retry_timer()
		var err_tag := "purchase_consume_permanent_error" if is_permanent else "purchase_consume_retry_exhausted"
		_log_event(err_tag, "code=%d attempts=%d" % [code, attempts_used])
