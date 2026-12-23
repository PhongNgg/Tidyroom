extends Node
## EventBus toàn cục tách biệt hoàn toàn Gameplay Logic <-> HUD UI <-> Audio <-> FTUE.

# --- Navigation & Lifecycle ---
signal start_level_requested(level_number: int)
signal return_home_requested()
signal level_loaded(level_data: LevelData)
signal level_completed(level_number: int, reward_coins: int)
signal level_failed_tray_full()
signal level_resumed_after_rescue(cleared_count: int)

# --- Item & Occlusion Events ---
signal item_tapped(instance_id: int)
signal item_blocked(instance_id: int, blocker_ids: Array[int])
signal item_freed(instance_id: int)
signal item_sent_to_basket(instance_id: int, basket_slot_index: int, category_id: StringName)
signal item_sent_to_tray(instance_id: int, tray_slot_index: int, item_id: StringName, category_id: StringName)
signal item_auto_transferred(instance_id: int, from_source: String, source_index: int, basket_slot_index: int)
signal item_hint_triggered(instance_id: int)

# --- Basket & Tray UI Sync ---
signal basket_state_changed(baskets_snapshot: Array[Dictionary])
signal basket_completed(basket_slot_index: int, category_id: StringName)
signal basket_fill_requested(basket_slot_index: int)
signal basket_unlock_requested()
signal tray_state_changed(tray_snapshot: Dictionary)
signal tray_one_slot_warning()
signal tray_unlock_slot_requested()
signal overflow_box_changed(overflow_count: int)

# --- Economy & Settings ---
signal coins_changed(new_coins: int)
signal lives_changed(current_lives: int, max_lives: int, next_regen_unix: int)
signal fill_tickets_changed(new_tickets: int)
signal skin_changed(skin_id: String)
signal settings_changed(settings: Dictionary)

# --- Endless Pre-Gen Telemetry ---
signal endless_cache_updated(ready_up_to_level: int)
