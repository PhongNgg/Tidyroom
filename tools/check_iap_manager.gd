extends SceneTree
## Headless unit tests for IAPManager (GodotGooglePlayBilling v3.3.0 / Play Billing 9.1.0).
## Run: godot --headless --path . --script tools/check_iap_manager.gd

const IAPManagerScript := preload("res://autoloads/iap_manager.gd")
const SaveManagerScript := preload("res://autoloads/save_manager.gd")

var _passed: int = 0
var _failed: int = 0


class MockSave extends Node:
	const MAX_TOKENS := 100
	var data: Dictionary = {
		"iap_one_time_owned": [],
		"iap_consumed_tokens": [],
	}

	func has_granted_purchase_token(token: String) -> bool:
		return not token.is_empty() and (data["iap_consumed_tokens"] as Array).has(token)

	func mark_purchase_token_granted(token: String, _save_immediately: bool = true) -> void:
		if token.is_empty():
			return
		var arr: Array = data["iap_consumed_tokens"]
		if not arr.has(token):
			arr.append(token)
			while arr.size() > MAX_TOKENS:
				arr.pop_front()

	func is_iap_one_time_owned(sku_id: String) -> bool:
		return (data["iap_one_time_owned"] as Array).has(sku_id)

	func mark_iap_one_time_owned(sku_id: String, _save_immediately: bool = true) -> void:
		var arr: Array = data["iap_one_time_owned"]
		if not arr.has(sku_id):
			arr.append(sku_id)


class MockEconomy extends Node:
	var coins: int = 0
	var fill_tickets: int = 0
	var lives: int = 1
	var refills: int = 0

	func add_coins(amount: int) -> void:
		coins += amount

	func add_fill_tickets(amount: int) -> void:
		fill_tickets += amount

	func refill_all_lives_free() -> void:
		lives = 5
		refills += 1


class MockBillingClient extends Node:
	signal connected
	signal disconnected
	signal connect_error(response_code: int, debug_message: String)
	signal query_product_details_response(response: Dictionary)
	signal query_purchases_response(response: Dictionary)
	signal on_purchase_updated(response: Dictionary)
	signal consume_purchase_response(response: Dictionary)
	signal acknowledge_purchase_response(response: Dictionary)

	var acknowledged_tokens: Array[String] = []
	var consumed_tokens: Array[String] = []
	var query_purchases_calls: int = 0
	var query_product_details_calls: int = 0
	var start_connection_calls: int = 0
	var next_purchase_response: Variant = null

	func acknowledge_purchase(token: String) -> void:
		acknowledged_tokens.append(token)

	func consume_purchase(token: String) -> void:
		consumed_tokens.append(token)

	func query_purchases(_product_type: int) -> void:
		query_purchases_calls += 1

	func query_product_details(_products: PackedStringArray, _product_type: int) -> void:
		query_product_details_calls += 1

	func start_connection() -> void:
		start_connection_calls += 1

	func purchase(_product_id: String) -> Variant:
		return next_purchase_response

	func end_connection() -> void:
		pass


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
	var mock_save := MockSave.new()
	var mock_eco := MockEconomy.new()
	var iap: Node = IAPManagerScript.new()
	iap.name = "TestIAPManager"
	iap._save_override = mock_save
	iap._economy_override = mock_eco
	root.add_child(iap)
	await process_frame

	var completed: Array[Dictionary] = []
	var pending: Array[String] = []
	var cancelled: Array[String] = []
	var unavailable: Array[Dictionary] = []
	var restores: Array[Dictionary] = []
	var prices: Dictionary = {}
	iap.purchase_completed.connect(func(sku: String, rewards: Dictionary) -> void: completed.append({"sku": sku, "rewards": rewards}))
	iap.purchase_pending.connect(func(sku: String) -> void: pending.append(sku))
	iap.purchase_cancelled.connect(func(sku: String) -> void: cancelled.append(sku))
	iap.purchase_unavailable.connect(func(sku: String, msg: String) -> void: unavailable.append({"sku": sku, "msg": msg}))
	iap.restore_completed.connect(func(status: int, reason: String) -> void: restores.append({"status": status, "reason": reason}))
	iap.product_price_updated.connect(func(sku: String, p: String) -> void: prices[sku] = p)

	# --- Case 1: SKU catalog (tidypile package + 1B Starter Bundle) & mock mode ---
	_assert(iap.is_store_ready(), "Case 1: store ready in editor mock mode")
	_assert_eq(IAPManagerScript.SKU_STARTER, "com.ngpdroid.tidypile.starter", "Case 1: starter SKU uses tidypile package")
	var starter_pack: Dictionary = iap.get_pack(IAPManagerScript.SKU_STARTER)
	_assert_eq(int(starter_pack["coins"]), 2500, "Case 1: Starter Bundle grants 2500 coins (option 1B)")
	_assert_eq(int(starter_pack["fill_tickets"]), 0, "Case 1: Starter Bundle has 0 fill_tickets (option 1B)")
	_assert(bool(starter_pack["refill_lives"]) and bool(starter_pack["one_time"]), "Case 1: Starter Bundle refills lives and is one_time")
	_assert_eq(iap.get_formatted_price(IAPManagerScript.SKU_COINS_500), "$0.99", "Case 1: mock fallback price for coins_500")

	# --- Case 2: Mock consumable purchase ---
	iap.request_purchase(IAPManagerScript.SKU_COINS_500)
	_assert_eq(mock_eco.coins, 500, "Case 2: mock coins_500 grants +500 coins")
	_assert_eq(completed.back()["sku"], IAPManagerScript.SKU_COINS_500, "Case 2: emitted purchase_completed for coins_500")

	# --- Case 3: Mock non-consumable Starter Bundle + duplicate block ---
	mock_eco.lives = 1
	iap.request_purchase(IAPManagerScript.SKU_STARTER)
	_assert_eq(mock_eco.coins, 3000, "Case 3: starter grants +2500 coins")
	_assert_eq(mock_eco.lives, 5, "Case 3: starter refills lives to 5")
	_assert(iap.is_one_time_purchased(IAPManagerScript.SKU_STARTER), "Case 3: starter marked one_time owned")
	var unavail_before := unavailable.size()
	iap.request_purchase(IAPManagerScript.SKU_STARTER)
	_assert_eq(mock_eco.coins, 3000, "Case 3: second starter purchase does NOT double-grant")
	_assert_eq(unavailable.size(), unavail_before + 1, "Case 3: second starter emits purchase_unavailable")

	# --- Case 4: Mock debug outcomes ---
	iap.debug_mock_outcome = "cancelled"
	iap.request_purchase(IAPManagerScript.SKU_COINS_500)
	_assert_eq(cancelled.back(), IAPManagerScript.SKU_COINS_500, "Case 4a: mock cancelled emits purchase_cancelled")
	iap.debug_mock_outcome = "pending"
	iap.request_purchase(IAPManagerScript.SKU_COINS_500)
	_assert_eq(pending.back(), IAPManagerScript.SKU_COINS_500, "Case 4b: mock pending emits purchase_pending")
	iap.debug_mock_outcome = "failed"
	iap.request_purchase(IAPManagerScript.SKU_COINS_500)
	_assert(String(unavailable.back()["msg"]).contains("failed"), "Case 4c: mock failed emits purchase_unavailable")
	iap.debug_mock_outcome = "ok"

	# --- Case 5: Switch to Android runtime mock client & extract Billing v9.x / legacy prices ---
	var mock_client := MockBillingClient.new()
	iap._client = mock_client
	iap.add_child(mock_client)
	iap._is_mock_mode = false
	iap._is_android_runtime = true
	iap._on_query_product_details_response({
		"response_code": 0,
		"product_details": [
			{
				"product_id": IAPManagerScript.SKU_STARTER,
				"one_time_purchase_offer_details_list": [{"formatted_price": "49.000 ₫"}],
			},
			{
				"product_id": IAPManagerScript.SKU_COINS_1500,
				"one_time_purchase_offer_details": {"formatted_price": "79.000 ₫"},
			},
		],
	})
	_assert_eq(iap.get_formatted_price(IAPManagerScript.SKU_STARTER), "49.000 ₫", "Case 5a: extracts v9.x list price")
	_assert_eq(iap.get_formatted_price(IAPManagerScript.SKU_COINS_1500), "79.000 ₫", "Case 5b: extracts legacy single-offer price")
	_assert_eq(iap._extract_formatted_price({"one_time_purchase_offer_details_list": ["bad"]}), "", "Case 5c: malformed offer list safe")

	# --- Case 6: Consumable token dedupe & consume_purchase ---
	var coins_before := mock_eco.coins
	iap._on_purchase_updated({
		"response_code": 0,
		"purchases": [{
			"product_ids": [IAPManagerScript.SKU_COINS_1500],
			"purchase_state": 1,
			"purchase_token": "tok_c1500_01",
			"is_acknowledged": false,
		}],
	})
	_assert_eq(mock_eco.coins, coins_before + 1500, "Case 6a: grants +1500 coins on valid consumable")
	_assert(mock_client.consumed_tokens.has("tok_c1500_01"), "Case 6a: calls consume_purchase")
	iap._on_query_purchases_response({
		"response_code": 0,
		"purchases": [{
			"product_ids": [IAPManagerScript.SKU_COINS_1500],
			"purchase_state": 1,
			"purchase_token": "tok_c1500_01",
			"is_acknowledged": false,
		}],
	})
	_assert_eq(mock_eco.coins, coins_before + 1500, "Case 6b: duplicate token re-delivery does NOT double-grant")

	# --- Case 7: Empty token consumable rejected ---
	var comp_before_empty := completed.size()
	iap._on_purchase_updated({
		"response_code": 0,
		"purchases": [{
			"product_ids": [IAPManagerScript.SKU_COINS_500],
			"purchase_state": 1,
			"purchase_token": "",
			"is_acknowledged": false,
		}],
	})
	_assert_eq(mock_eco.coins, coins_before + 1500, "Case 7: empty token consumable does NOT grant")
	_assert_eq(completed.size(), comp_before_empty, "Case 7: empty token consumable does NOT emit purchase_completed")

	# --- Case 8: Non-consumable acknowledge_purchase & dedupe ---
	mock_save.data["iap_one_time_owned"] = []
	var coins_before_starter := mock_eco.coins
	iap._on_purchase_updated({
		"response_code": 0,
		"purchases": [{
			"product_ids": PackedStringArray([IAPManagerScript.SKU_STARTER]),
			"purchase_state": 1,
			"purchase_token": "tok_starter_99",
			"is_acknowledged": false,
		}],
	})
	_assert_eq(mock_eco.coins, coins_before_starter + 2500, "Case 8a: starter non-consumable grants 2500 coins")
	_assert(mock_client.acknowledged_tokens.has("tok_starter_99"), "Case 8a: starter calls acknowledge_purchase")
	iap._on_query_purchases_response({
		"response_code": 0,
		"purchases": [{
			"product_ids": PackedStringArray([IAPManagerScript.SKU_STARTER]),
			"purchase_state": 1,
			"purchase_token": "tok_starter_99",
			"is_acknowledged": true,
		}],
	})
	_assert_eq(mock_eco.coins, coins_before_starter + 2500, "Case 8b: silent restore of owned starter does NOT double-grant")
	_assert(not iap._pending_ack_tokens.has("tok_starter_99"), "Case 8b: already acknowledged starter clears pending ack")

	# --- Case 9: USER_CANCELED, PENDING & ITEM_ALREADY_OWNED ---
	iap._active_purchase_sku = IAPManagerScript.SKU_COINS_500
	iap._on_purchase_updated({"response_code": 1})
	_assert_eq(cancelled.back(), IAPManagerScript.SKU_COINS_500, "Case 9a: USER_CANCELED emits purchase_cancelled")

	iap._on_purchase_updated({
		"response_code": 0,
		"purchases": [{
			"product_ids": [IAPManagerScript.SKU_COINS_500],
			"purchase_state": 2,
			"purchase_token": "tok_pending_1",
			"is_acknowledged": false,
		}],
	})
	_assert_eq(pending.back(), IAPManagerScript.SKU_COINS_500, "Case 9b: PENDING emits purchase_pending")

	var q_before := mock_client.query_purchases_calls
	var coins_before_owned := mock_eco.coins
	mock_client.next_purchase_response = {"response_code": 7}
	iap.request_purchase(IAPManagerScript.SKU_COINS_500)
	_assert_eq(mock_eco.coins, coins_before_owned, "Case 9c: sync ITEM_ALREADY_OWNED on consumable does NOT grant directly")
	_assert_eq(mock_client.query_purchases_calls, q_before + 1, "Case 9c: sync ITEM_ALREADY_OWNED triggers query_purchases")
	_assert_eq(pending.back(), IAPManagerScript.SKU_COINS_500, "Case 9c: sync ITEM_ALREADY_OWNED on consumable emits purchase_pending")
	mock_client.next_purchase_response = null

	# --- Case 10: Timeouts clear busy ---
	iap._purchase_in_flight = true
	iap._active_purchase_sku = IAPManagerScript.SKU_COINS_500
	iap._on_purchase_timeout()
	_assert(not iap.is_busy(), "Case 10a: purchase timeout clears busy")

	iap._restore_in_flight = true
	iap._on_restore_timeout()
	_assert(not iap.is_busy(), "Case 10b: restore timeout clears busy")
	_assert_eq(restores.back()["status"], IAPManagerScript.RestoreResult.ERROR, "Case 10b: restore timeout emits ERROR")

	# --- Case 11: Ack/consume retryable vs permanent errors ---
	iap._pending_ack_tokens["tok_ack_retry"] = true
	iap._ack_in_flight_tokens["tok_ack_retry"] = true
	iap._on_acknowledge_purchase_response({"response_code": 2, "token": "tok_ack_retry"})
	_assert(iap._pending_ack_tokens.has("tok_ack_retry") and not iap._ack_retry_timer.is_stopped(), "Case 11a: transient ack error schedules retry")

	iap._pending_consume_tokens["tok_con_perm"] = true
	iap._consume_in_flight_tokens["tok_con_perm"] = true
	iap._on_consume_purchase_response({"response_code": 5, "token": "tok_con_perm"})
	_assert(not iap._pending_consume_tokens.has("tok_con_perm"), "Case 11b: permanent consume error drops token")

	# --- Case 12: Sync cooldown & disconnect/reconnect ---
	iap._query_in_flight = false
	iap._ack_in_flight_tokens.clear()
	iap._consume_in_flight_tokens.clear()
	iap._last_sync_msec = -1
	var q_sync := mock_client.query_purchases_calls
	iap.sync_purchases_if_needed()
	_assert_eq(mock_client.query_purchases_calls, q_sync + 1, "Case 12a: sync runs when eligible")
	iap._query_in_flight = false
	iap.sync_purchases_if_needed()
	_assert_eq(mock_client.query_purchases_calls, q_sync + 1, "Case 12b: sync respects cooldown")

	iap._restore_in_flight = true
	iap._on_billing_disconnected()
	_assert(not iap.is_store_ready() and not iap._reconnect_timer.is_stopped(), "Case 12c: disconnected schedules reconnect")
	iap._on_billing_connected()
	_assert(iap.is_store_ready() and iap._reconnect_attempt == 0, "Case 12d: connected restores ready state")
	iap._query_in_flight = false

	# --- Case 13: Unavailable store (release guard) never grants free items ---
	iap._is_mock_mode = false
	iap._is_android_runtime = false
	iap._set_store_ready(false)
	var coins_unavail := mock_eco.coins
	iap.request_purchase(IAPManagerScript.SKU_COINS_18000)
	_assert_eq(mock_eco.coins, coins_unavail, "Case 13a: unavailable store never grants coins")
	iap.restore_purchases()
	_assert_eq(restores.back()["status"], IAPManagerScript.RestoreResult.ERROR, "Case 13b: unavailable store restore emits ERROR")

	# --- Case 14: Real SaveManager ring-buffer cap ---
	var real_save: Node = SaveManagerScript.new()
	real_save.data = real_save.get_default_data()
	var cap: int = SaveManagerScript.MAX_STORED_PURCHASE_TOKENS
	for i in range(cap + 5):
		real_save.mark_purchase_token_granted("ring_tok_%d" % i, false)
	var stored: Array = real_save.data["iap_consumed_tokens"]
	_assert_eq(stored.size(), cap, "Case 14: SaveManager ring-buffer caps tokens at MAX_STORED_PURCHASE_TOKENS")
	_assert(not real_save.has_granted_purchase_token("ring_tok_0"), "Case 14: oldest token evicted")
	_assert(real_save.has_granted_purchase_token("ring_tok_%d" % (cap + 4)), "Case 14: newest token retained")

	real_save.free()
	iap.free()
	mock_eco.free()
	mock_save.free()
	await process_frame

	print("==== IAPManager Tests: %d passed, %d failed ====" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
