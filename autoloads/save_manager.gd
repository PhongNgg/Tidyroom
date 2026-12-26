extends Node
## SaveManager lưu tiến độ offline-first vào user://save_data.json.

const SAVE_PATH := "user://save_data.json"
const SESSION_PATH := "user://active_session.json"
const MAX_STORED_PURCHASE_TOKENS := 100

var data: Dictionary = {}


func _ready() -> void:
	load_save()


func get_default_data() -> Dictionary:
	return {
		"current_level": 1,
		"highest_cleared_level": 0,
		"win_streak": 0,
		"best_win_streak": 0,
		"coins": 1200,
		"lives": 5,
		"next_life_regen_unix": 0,
		"master_seed": 20261222,
		"room_album": {},
		"iap_one_time_owned": [],
		"iap_consumed_tokens": [],
		"settings": {
			"sfx_enabled": true,
			"bgm_enabled": true,
			"haptics_enabled": true,
			"hints_enabled": true,
		},
	}


func load_save() -> void:
	data = get_default_data()
	if not FileAccess.file_exists(SAVE_PATH):
		save()
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return
	var text := file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		_merge_dict(data, parsed)


func save() -> void:
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_warning("SaveManager: Could not open %s for writing." % SAVE_PATH)
		return
	file.store_string(JSON.stringify(data, "\t"))
	file.close()


func save_active_session(snapshot: Dictionary) -> void:
	var file := FileAccess.open(SESSION_PATH, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(snapshot))
	file.close()


func load_active_session() -> Dictionary:
	if not FileAccess.file_exists(SESSION_PATH):
		return {}
	var file := FileAccess.open(SESSION_PATH, FileAccess.READ)
	if file == null:
		return {}
	var text := file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		return parsed
	return {}


func clear_active_session() -> void:
	if FileAccess.file_exists(SESSION_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SESSION_PATH))


func has_granted_purchase_token(token: String) -> bool:
	if token.is_empty():
		return false
	var raw: Variant = data.get("iap_consumed_tokens", [])
	return raw is Array and (raw as Array).has(token)


func mark_purchase_token_granted(token: String, save_immediately: bool = true) -> void:
	if token.is_empty():
		return
	var tokens: Array = []
	var raw: Variant = data.get("iap_consumed_tokens", [])
	if raw is Array:
		tokens = (raw as Array).duplicate()
	if tokens.has(token):
		return
	tokens.append(token)
	while tokens.size() > MAX_STORED_PURCHASE_TOKENS:
		tokens.pop_front()
	data["iap_consumed_tokens"] = tokens
	if save_immediately:
		save()


func is_iap_one_time_owned(sku_id: String) -> bool:
	if sku_id.is_empty():
		return false
	var raw: Variant = data.get("iap_one_time_owned", [])
	return raw is Array and (raw as Array).has(sku_id)


func mark_iap_one_time_owned(sku_id: String, save_immediately: bool = true) -> void:
	if sku_id.is_empty():
		return
	var owned: Array = []
	var raw: Variant = data.get("iap_one_time_owned", [])
	if raw is Array:
		owned = (raw as Array).duplicate()
	if owned.has(sku_id):
		return
	owned.append(sku_id)
	data["iap_one_time_owned"] = owned
	if save_immediately:
		save()


func _merge_dict(target: Dictionary, source: Dictionary) -> void:
	for key in source.keys():
		if target.has(key) and target[key] is Dictionary and source[key] is Dictionary:
			_merge_dict(target[key], source[key])
		else:
			target[key] = source[key]
