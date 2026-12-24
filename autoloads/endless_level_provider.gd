extends Node
## EndlessLevelProvider — Kiến trúc sinh trước nhiều màn (Rolling Pre-Gen Buffer) cho chế độ Endless:
## 1. Starter Pack đóng băng sẵn (res://data/levels/level_001.tres .. level_030.tres) -> Load tức thì < 10ms.
## 2. Bộ đệm chạy nền trên WorkerThreadPool (Godot 4.7) luôn sinh trước LOOKAHEAD_BUFFER = 10 màn,
##    chạy LevelSolver xác thực 100% Solvable và lưu vào user://level_cache/level_XXX.tres.
## 3. Tuyệt đối KHÔNG làm lag khung hình khi chơi và KHÔNG bao giờ gặp màn không thể giải!

const PREBAKED_DIR := "res://data/levels"
const CACHE_DIR := "user://level_cache"
const GENERATOR_VERSION := 12
const LOOKAHEAD_BUFFER := 10
const MAX_MEM_CACHE := 25

var catalog: ContentCatalog = null
var _mem_cache: Dictionary = {}        # int -> LevelData
var _pending_tasks: Dictionary = {}    # int -> int (WorkerThreadPool task_id)
var _mutex := Mutex.new()
var _master_seed: int = 20261222


func _ready() -> void:
	catalog = ContentCatalog.new()
	catalog.build_default_catalog()
	_master_seed = int(SaveManager.data.get("master_seed", 20261222))
	DirAccess.make_dir_recursive_absolute(_get_versioned_cache_dir())
	# Tự động khởi động pre-gen bộ đệm 10 màn phía trước ngay từ lúc mở app
	ensure_lookahead(GameState.current_level)


func get_level(level_number: int) -> LevelData:
	## Lấy màn chơi tức thì từ RAM -> Pre-baked res:// -> Disk cache user://.
	## Chỉ sinh đồng bộ làm phương án dự phòng cuối nếu người chơi nhảy vượt quá buffer.
	var lv := maxi(1, level_number)

	# 1. Kiểm tra RAM cache hoặc chiếm quyền chờ task nền (chỉ wait đúng 1 lần!)
	_mutex.lock()
	if _mem_cache.has(lv):
		var cached: LevelData = _mem_cache[lv]
		_mutex.unlock()
		ensure_lookahead(lv)
		return cached
	var pending_task_id := -1
	if _pending_tasks.has(lv):
		pending_task_id = int(_pending_tasks[lv])
		_pending_tasks.erase(lv)
	_mutex.unlock()

	# 2. Nếu luồng nền đang sinh đúng màn này -> chờ hoàn tất đúng 1 lần rồi lấy kết quả
	if pending_task_id != -1:
		WorkerThreadPool.wait_for_task_completion(pending_task_id)
		_mutex.lock()
		var ready_lv: LevelData = _mem_cache.get(lv, null)
		_mutex.unlock()
		if ready_lv != null:
			ensure_lookahead(lv)
			return ready_lv

	# 3. Nạp từ Pre-baked Starter Pack (res://data/levels/level_001.tres ..)
	var prebaked_path := _get_prebaked_path(lv)
	if ResourceLoader.exists(prebaked_path):
		var loaded := ResourceLoader.load(prebaked_path) as LevelData
		if loaded != null:
			_store_in_mem_cache(lv, loaded)
			ensure_lookahead(lv)
			return loaded

	# 4. Nạp từ Endless Disk Cache theo phiên bản generator (user://level_cache/vX/level_XXX.tres)
	var disk_path := _get_cache_path(lv)
	if FileAccess.file_exists(disk_path):
		var cached_disk := ResourceLoader.load(disk_path) as LevelData
		if cached_disk != null and cached_disk.solver_verified:
			_store_in_mem_cache(lv, cached_disk)
			ensure_lookahead(lv)
			return cached_disk

	# 5. Dự phòng cuối: sinh & xác thực ngay rồi lưu cache nguyên tử
	var generated := RoomGenerator.generate_verified_level(
		lv, _master_seed, catalog.categories, catalog.items, catalog.room_blueprints
	)
	_atomic_save_level(generated, lv)
	_store_in_mem_cache(lv, generated)
	ensure_lookahead(lv)
	return generated


func ensure_lookahead(from_level: int) -> void:
	## Đẩy các màn chưa có sẵn trong khoảng [from_level .. from_level + LOOKAHEAD_BUFFER]
	## sang WorkerThreadPool để sinh trước ở nền (0 FPS drop).
	var start_lv := maxi(1, from_level)
	var end_lv := start_lv + LOOKAHEAD_BUFFER
	for lv in range(start_lv, end_lv + 1):
		if _is_level_available_fast(lv):
			continue
		_mutex.lock()
		var already_queued := _pending_tasks.has(lv)
		if not already_queued:
			var task_id := WorkerThreadPool.add_task(_worker_generate_level.bind(lv), false, "PreGenLv%d" % lv)
			_pending_tasks[lv] = task_id
		_mutex.unlock()


func get_ready_buffer_end(from_level: int) -> int:
	var lv := maxi(1, from_level)
	while _is_level_available_fast(lv) and lv < from_level + LOOKAHEAD_BUFFER + 5:
		lv += 1
	return lv - 1


func _is_level_available_fast(lv: int) -> bool:
	_mutex.lock()
	var in_mem := _mem_cache.has(lv)
	_mutex.unlock()
	if in_mem:
		return true
	if ResourceLoader.exists(_get_prebaked_path(lv)):
		return true
	if FileAccess.file_exists(_get_cache_path(lv)):
		return true
	return false


func _worker_generate_level(lv: int) -> void:
	## Chạy trên WorkerThreadPool — thuần tính toán & lưu đĩa nguyên tử, không chạm SceneTree.
	var generated := RoomGenerator.generate_verified_level(
		lv, _master_seed, catalog.categories, catalog.items, catalog.room_blueprints
	)
	_atomic_save_level(generated, lv)

	_mutex.lock()
	_mem_cache[lv] = generated
	_trim_mem_cache_locked(lv)
	_mutex.unlock()

	call_deferred("_on_worker_completed", lv)


func _on_worker_completed(lv: int) -> void:
	## Luôn chạy trên Main Thread để giải phóng đúng 1 lần WorkerThreadPool task handle.
	var tid := -1
	_mutex.lock()
	if _pending_tasks.has(lv):
		tid = int(_pending_tasks[lv])
		_pending_tasks.erase(lv)
	_mutex.unlock()
	if tid != -1:
		WorkerThreadPool.wait_for_task_completion(tid)
	EventBus.endless_cache_updated.emit(lv)


func _atomic_save_level(data: LevelData, lv: int) -> void:
	var cache_dir := _get_versioned_cache_dir()
	var tmp_path := "%s/tmp_level_%03d.tres" % [cache_dir, lv]
	var final_path := _get_cache_path(lv)
	if ResourceSaver.save(data, tmp_path) == OK:
		var abs_tmp := ProjectSettings.globalize_path(tmp_path)
		var abs_final := ProjectSettings.globalize_path(final_path)
		var err := DirAccess.rename_absolute(abs_tmp, abs_final)
		if err != OK:
			ResourceSaver.save(data, final_path)
			DirAccess.remove_absolute(abs_tmp)


func _store_in_mem_cache(lv: int, data: LevelData) -> void:
	_mutex.lock()
	_mem_cache[lv] = data
	_trim_mem_cache_locked(lv)
	_mutex.unlock()


func _trim_mem_cache_locked(anchor_lv: int) -> void:
	if _mem_cache.size() <= MAX_MEM_CACHE:
		return
	var keys := _mem_cache.keys()
	keys.sort()
	for k in keys:
		if _mem_cache.size() <= MAX_MEM_CACHE:
			break
		if int(k) != anchor_lv and abs(int(k) - anchor_lv) > LOOKAHEAD_BUFFER + 2:
			_mem_cache.erase(k)


func _get_versioned_cache_dir() -> String:
	return "%s/v%d" % [CACHE_DIR, GENERATOR_VERSION]


func _get_prebaked_path(lv: int) -> String:
	return "%s/level_%03d.tres" % [PREBAKED_DIR, lv]


func _get_cache_path(lv: int) -> String:
	return "%s/level_%03d.tres" % [_get_versioned_cache_dir(), lv]


func _exit_tree() -> void:
	_mutex.lock()
	var tasks := _pending_tasks.values()
	_pending_tasks.clear()
	_mutex.unlock()
	for tid in tasks:
		WorkerThreadPool.wait_for_task_completion(int(tid))
