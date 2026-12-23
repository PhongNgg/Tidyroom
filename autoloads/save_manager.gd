extends Node
## SaveManager lưu tiến độ offline-first vào user://save_data.json.

const SAVE_PATH := "user://save_data.json"
const SESSION_PATH := "user://active_session.json"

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
		"settings": {
			"sfx_enabled": true,
			"bgm_enabled": true,
			"haptics_enabled": true,
			"hints_enabled": true,
		},
		"ftue_flags": {
			"saw_occlusion_tip": false,
			"saw_zoom_tip": false,
			"saw_tray_tip": false,
			"saw_booster_tip": false,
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


func has_active_session() -> bool:
	return FileAccess.file_exists(SESSION_PATH)


func clear_active_session() -> void:
	if FileAccess.file_exists(SESSION_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SESSION_PATH))


func reset_progress() -> void:
	data = get_default_data()
	clear_active_session()
	save()


func _merge_dict(target: Dictionary, source: Dictionary) -> void:
	for key in source.keys():
		if target.has(key) and target[key] is Dictionary and source[key] is Dictionary:
			_merge_dict(target[key], source[key])
		else:
			target[key] = source[key]
