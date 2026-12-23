extends Node
## GameState quản lý trạng thái tiến độ hiện tại, settings và cờ FTUE.

var current_level: int = 1
var highest_cleared_level: int = 0
var win_streak: int = 0
var best_win_streak: int = 0
var room_album: Dictionary = {}
var active_level_data: LevelData = null


func _ready() -> void:
	current_level = maxi(1, int(SaveManager.data.get("current_level", 1)))
	highest_cleared_level = maxi(0, int(SaveManager.data.get("highest_cleared_level", 0)))
	win_streak = maxi(0, int(SaveManager.data.get("win_streak", 0)))
	best_win_streak = maxi(0, int(SaveManager.data.get("best_win_streak", 0)))
	var saved_album: Variant = SaveManager.data.get("room_album", {})
	if saved_album is Dictionary:
		room_album = (saved_album as Dictionary).duplicate(true)


func mark_level_cleared(level_number: int, room_id: StringName = &"", elapsed_sec: float = 0.0) -> Dictionary:
	highest_cleared_level = maxi(highest_cleared_level, level_number)
	current_level = level_number + 1
	win_streak += 1
	best_win_streak = maxi(best_win_streak, win_streak)

	var unlocked_new_room := false
	var room_clears := 0
	var room_key := String(room_id)
	if not room_key.is_empty():
		var entry: Dictionary = {}
		if room_album.has(room_key) and room_album[room_key] is Dictionary:
			entry = (room_album[room_key] as Dictionary).duplicate()
		else:
			unlocked_new_room = true
			entry = {
				"clears": 0,
				"best_time_sec": 0.0,
				"first_cleared_level": level_number,
			}
		room_clears = int(entry.get("clears", 0)) + 1
		entry["clears"] = room_clears
		var prev_best := float(entry.get("best_time_sec", 0.0))
		if elapsed_sec > 0.0 and (prev_best <= 0.0 or elapsed_sec < prev_best):
			entry["best_time_sec"] = snappedf(elapsed_sec, 0.1)
		room_album[room_key] = entry

	SaveManager.data["highest_cleared_level"] = highest_cleared_level
	SaveManager.data["current_level"] = current_level
	SaveManager.data["win_streak"] = win_streak
	SaveManager.data["best_win_streak"] = best_win_streak
	SaveManager.data["room_album"] = room_album
	SaveManager.clear_active_session()
	SaveManager.save()

	return {
		"unlocked_new_room": unlocked_new_room,
		"win_streak": win_streak,
		"streak_bonus_pct": get_streak_bonus_percent(),
		"room_clears": room_clears,
	}


func reset_win_streak() -> void:
	if win_streak == 0:
		return
	win_streak = 0
	SaveManager.data["win_streak"] = 0
	SaveManager.save()


func get_streak_bonus_percent() -> int:
	if win_streak >= 10:
		return 50
	if win_streak >= 5:
		return 35
	if win_streak >= 3:
		return 20
	return 0


func get_streak_bonus_free_fills() -> int:
	return 1 if win_streak >= 3 else 0


func get_room_album_entry(room_id: StringName) -> Dictionary:
	var key := String(room_id)
	if room_album.has(key) and room_album[key] is Dictionary:
		return room_album[key] as Dictionary
	return {}


func get_unlocked_room_count() -> int:
	return room_album.size()


func is_hints_enabled() -> bool:
	var settings: Dictionary = SaveManager.data.get("settings", {})
	return bool(settings.get("hints_enabled", true))


func set_setting(key: String, value: Variant) -> void:
	if not SaveManager.data.has("settings"):
		SaveManager.data["settings"] = {}
	SaveManager.data["settings"][key] = value
	SaveManager.save()
	EventBus.settings_changed.emit(SaveManager.data["settings"])


func get_setting(key: String, default_value: Variant = true) -> Variant:
	var settings: Dictionary = SaveManager.data.get("settings", {})
	return settings.get(key, default_value)


func get_ftue_flag(flag_name: String) -> bool:
	var flags: Dictionary = SaveManager.data.get("ftue_flags", {})
	return bool(flags.get(flag_name, false))


func set_ftue_flag(flag_name: String, value: bool = true) -> void:
	if not SaveManager.data.has("ftue_flags"):
		SaveManager.data["ftue_flags"] = {}
	SaveManager.data["ftue_flags"][flag_name] = value
	SaveManager.save()
