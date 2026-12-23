extends Node
## EconomyManager quản lý Coins, Lives (hồi theo thời gian thực) và chi phí Booster (không Ads).

const MAX_LIVES := 5
const LIFE_REGEN_SECONDS := 1800 # 30 phút hồi 1 tim

const COST_PLAY_ON_3_SLOTS := 900
const COST_PLAY_ON_1_SLOT := 350
const COST_REFILL_LIVES := 900
const COST_FILL_BASKET := 250
const COST_UNLOCK_BASKET_3 := 200
const COST_UNLOCK_TRAY_SLOT := 150
const COST_UNDO := 100
const COST_HINT := 80

const SKIN_CATALOG := [
	{"id": "orange", "name": "Golden Orange", "cost": 0, "tint": Color(1.0, 1.0, 1.0, 1.0)},
	{"id": "sakura", "name": "Sakura Pink", "cost": 1500, "tint": Color(1.0, 0.72, 0.86, 1.0)},
	{"id": "mint", "name": "Mint Fresh", "cost": 1500, "tint": Color(0.72, 0.98, 0.88, 1.0)},
	{"id": "wood", "name": "Cozy Wood", "cost": 2000, "tint": Color(0.88, 0.76, 0.64, 1.0)},
]

var coins: int = 1200
var lives: int = MAX_LIVES
var fill_tickets: int = 0
var owned_skins: Array[String] = ["orange"]
var selected_skin: String = "orange"
var next_life_regen_unix: int = 0
var _regen_check_timer: float = 0.0


func _ready() -> void:
	_sync_from_save()
	refresh_life_regeneration()


func _process(delta: float) -> void:
	if lives >= MAX_LIVES:
		return
	_regen_check_timer += delta
	if _regen_check_timer >= 1.0:
		_regen_check_timer = 0.0
		refresh_life_regeneration()


func _sync_from_save() -> void:
	coins = int(SaveManager.data.get("coins", 1200))
	lives = clampi(int(SaveManager.data.get("lives", MAX_LIVES)), 0, MAX_LIVES)
	fill_tickets = maxi(0, int(SaveManager.data.get("fill_tickets", 0)))
	selected_skin = String(SaveManager.data.get("selected_skin", "orange"))
	owned_skins.clear()
	var raw_skins: Variant = SaveManager.data.get("owned_skins", ["orange"])
	if raw_skins is Array:
		for s in (raw_skins as Array):
			var sid := String(s)
			if not owned_skins.has(sid):
				owned_skins.append(sid)
	if not owned_skins.has("orange"):
		owned_skins.append("orange")
	if not owned_skins.has(selected_skin):
		selected_skin = "orange"
	next_life_regen_unix = int(SaveManager.data.get("next_life_regen_unix", 0))


func _persist() -> void:
	SaveManager.data["coins"] = coins
	SaveManager.data["lives"] = lives
	SaveManager.data["fill_tickets"] = fill_tickets
	SaveManager.data["owned_skins"] = owned_skins.duplicate()
	SaveManager.data["selected_skin"] = selected_skin
	SaveManager.data["next_life_regen_unix"] = next_life_regen_unix
	SaveManager.save()


func refresh_life_regeneration() -> void:
	if lives >= MAX_LIVES:
		next_life_regen_unix = 0
		return
	var now := int(Time.get_unix_time_from_system())
	if next_life_regen_unix <= 0:
		next_life_regen_unix = now + LIFE_REGEN_SECONDS
		_persist()
		EventBus.lives_changed.emit(lives, MAX_LIVES, next_life_regen_unix)
		return
	var changed := false
	while lives < MAX_LIVES and now >= next_life_regen_unix:
		lives += 1
		changed = true
		if lives < MAX_LIVES:
			next_life_regen_unix += LIFE_REGEN_SECONDS
		else:
			next_life_regen_unix = 0
	if changed:
		_persist()
		EventBus.lives_changed.emit(lives, MAX_LIVES, next_life_regen_unix)


func add_coins(amount: int) -> void:
	if amount <= 0:
		return
	coins += amount
	_persist()
	EventBus.coins_changed.emit(coins)


func can_afford(cost: int) -> bool:
	return coins >= cost


func spend_coins(cost: int) -> bool:
	if cost <= 0:
		return true
	if coins < cost:
		return false
	coins -= cost
	_persist()
	EventBus.coins_changed.emit(coins)
	return true


func add_fill_tickets(amount: int) -> void:
	if amount <= 0:
		return
	fill_tickets += amount
	_persist()
	EventBus.fill_tickets_changed.emit(fill_tickets)


func consume_fill_ticket() -> bool:
	if fill_tickets <= 0:
		return false
	fill_tickets -= 1
	_persist()
	EventBus.fill_tickets_changed.emit(fill_tickets)
	return true


func buy_fill_pack(ticket_count: int, coin_cost: int) -> bool:
	if ticket_count <= 0 or not spend_coins(coin_cost):
		return false
	add_fill_tickets(ticket_count)
	return true


func refill_all_lives_free() -> void:
	lives = MAX_LIVES
	next_life_regen_unix = 0
	_persist()
	EventBus.lives_changed.emit(lives, MAX_LIVES, next_life_regen_unix)


func owns_skin(skin_id: String) -> bool:
	return owned_skins.has(skin_id)


func buy_or_equip_skin(skin_id: String) -> String:
	## Trả về "equipped", "purchased", hoặc "insufficient_coins".
	if owns_skin(skin_id):
		selected_skin = skin_id
		_persist()
		EventBus.skin_changed.emit(selected_skin)
		return "equipped"
	var cost := 0
	for entry in SKIN_CATALOG:
		if String(entry["id"]) == skin_id:
			cost = int(entry["cost"])
			break
	if not spend_coins(cost):
		return "insufficient_coins"
	owned_skins.append(skin_id)
	selected_skin = skin_id
	_persist()
	EventBus.skin_changed.emit(selected_skin)
	return "purchased"


func get_selected_skin_tint() -> Color:
	for entry in SKIN_CATALOG:
		if String(entry["id"]) == selected_skin:
			return entry["tint"] as Color
	return Color.WHITE


func consume_life() -> bool:
	refresh_life_regeneration()
	if lives <= 0:
		return false
	var was_full := (lives == MAX_LIVES)
	lives -= 1
	if was_full:
		next_life_regen_unix = int(Time.get_unix_time_from_system()) + LIFE_REGEN_SECONDS
	_persist()
	EventBus.lives_changed.emit(lives, MAX_LIVES, next_life_regen_unix)
	return true


func refill_all_lives_with_coins() -> bool:
	if lives >= MAX_LIVES:
		return true
	if not spend_coins(COST_REFILL_LIVES):
		return false
	lives = MAX_LIVES
	next_life_regen_unix = 0
	_persist()
	EventBus.lives_changed.emit(lives, MAX_LIVES, next_life_regen_unix)
	return true


func get_seconds_to_next_life() -> int:
	if lives >= MAX_LIVES or next_life_regen_unix <= 0:
		return 0
	return maxi(0, next_life_regen_unix - int(Time.get_unix_time_from_system()))


func get_reward_for_tier(tier: LevelData.DifficultyTier) -> int:
	match tier:
		LevelData.DifficultyTier.ONBOARDING:
			return 20
		LevelData.DifficultyTier.NORMAL:
			return 25
		LevelData.DifficultyTier.HARD:
			return 40
		LevelData.DifficultyTier.SUPER_HARD:
			return 75
		LevelData.DifficultyTier.RELIEF:
			return 50
	return 20
