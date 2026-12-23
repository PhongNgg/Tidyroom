extends Node
## IAPManager: Lớp trừu tượng sẵn sàng cho Google Play Billing / Apple StoreKit.
## Hiện tại CHƯA tích hợp SDK thanh toán thật — dùng chế độ Coming Soon an toàn mặc định
## (có thể bật IS_SANDBOX_MOCK = true khi Dev/QA cần giả lập mua xu miễn phí).

signal purchase_completed(sku_id: String, rewards: Dictionary)
signal purchase_unavailable(sku_id: String, message: String)

## Đổi sang true khi muốn test cộng xu giả lập mà chưa cần tích hợp Google Play Billing.
const IS_SANDBOX_MOCK := false

const REAL_MONEY_PACKS := [
	{
		"sku_id": "com.ngpdroid.tidyroom.starter",
		"title": "Starter Bundle",
		"subtitle": "1,500 Coins + 3x Fill + Full Lives",
		"coins": 1500,
		"fill_tickets": 3,
		"refill_lives": true,
		"price_display": "$1.99",
		"badge": "BEST VALUE",
		"one_time": true,
	},
	{
		"sku_id": "com.ngpdroid.tidyroom.coins_500",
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
		"sku_id": "com.ngpdroid.tidyroom.coins_1500",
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
		"sku_id": "com.ngpdroid.tidyroom.coins_3500",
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
		"sku_id": "com.ngpdroid.tidyroom.coins_8000",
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
		"sku_id": "com.ngpdroid.tidyroom.coins_18000",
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


func get_pack(sku_id: String) -> Dictionary:
	for p in REAL_MONEY_PACKS:
		if String(p["sku_id"]) == sku_id:
			return p
	return {}


func is_one_time_purchased(sku_id: String) -> bool:
	var bought: Variant = SaveManager.data.get("iap_one_time_owned", [])
	if bought is Array:
		return (bought as Array).has(sku_id)
	return false


func request_purchase(sku_id: String) -> void:
	## Điểm cắm duy nhất cho Billing SDK tương lai (Google Play Billing / StoreKit).
	var pack := get_pack(sku_id)
	if pack.is_empty():
		purchase_unavailable.emit(sku_id, "Pack not found.")
		return
	if bool(pack.get("one_time", false)) and is_one_time_purchased(sku_id):
		purchase_unavailable.emit(sku_id, "Already purchased!")
		return

	if not IS_SANDBOX_MOCK:
		purchase_unavailable.emit(sku_id, "Store payments coming soon! (IAP not connected yet)")
		return

	# Sandbox Mock grant (chỉ chạy khi bật IS_SANDBOX_MOCK = true)
	var c := int(pack.get("coins", 0))
	var f := int(pack.get("fill_tickets", 0))
	var r := bool(pack.get("refill_lives", false))
	if c > 0:
		EconomyManager.add_coins(c)
	if f > 0:
		EconomyManager.add_fill_tickets(f)
	if r:
		EconomyManager.refill_all_lives_free()
	if bool(pack.get("one_time", false)):
		var owned: Array = []
		var raw: Variant = SaveManager.data.get("iap_one_time_owned", [])
		if raw is Array:
			owned = (raw as Array).duplicate()
		if not owned.has(sku_id):
			owned.append(sku_id)
		SaveManager.data["iap_one_time_owned"] = owned
		SaveManager.save()
	purchase_completed.emit(sku_id, {"coins": c, "fill_tickets": f, "refill_lives": r})
