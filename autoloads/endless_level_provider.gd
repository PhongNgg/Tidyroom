extends Node
## All levels use the same generator. Only the main thread owns the RAM window.
## One background job at a time keeps the next level ahead of more distant work.

const CACHE_DIR := "user://level_cache"
const GENERATOR_VERSION := 22
const LOOKAHEAD_BUFFER := 3
const STARTUP_BATCH_USEC := 6000

var catalog: ContentCatalog
var _texture_count: int
var _mem_cache: Dictionary = {}
var _master_seed := 20261222
var _anchor := 1
var _task := -1
var _loading := 0
var _reading := ""
var _result: LevelData


func _ready() -> void:
	catalog = ContentCatalog.new()
	catalog.build_default_catalog(true)
	_master_seed = int(SaveManager.data.get("master_seed", 20261222))
	DirAccess.make_dir_recursive_absolute(_get_versioned_cache_dir())
	_anchor = GameState.current_level
	# Generation only uses logical sizes. Wait for its item IDs before loading sprites.
	set_process(true)


func get_texture_progress() -> float:
	if not _mem_cache.has(_anchor):
		return 0.0
	return 1.0 - float(catalog.pending_textures.size()) / maxi(1, _texture_count)


func get_level(level_number: int) -> LevelData:
	var lv := maxi(1, level_number)
	ensure_lookahead(lv)
	if _loading == lv:
		_finish_task()
	if not _mem_cache.has(lv):
		# Direct jump outside the window while another level is still loading.
		_mem_cache[lv] = _load_or_generate(lv)
		_prepare_textures()
	# Direct requests and fast transitions can arrive before the last batch.
	catalog.load_texture_batch()
	_queue_next()
	return _mem_cache[lv]


func ensure_lookahead(from_level: int) -> void:
	var target := maxi(1, from_level)
	if _anchor != target:
		_anchor = target
		for lv: int in _mem_cache.keys():
			if not _in_window(lv):
				_mem_cache.erase(lv)
		catalog.pending_textures.clear()
		if _mem_cache.has(_anchor):
			_prepare_textures()
	_queue_next()


func _prepare_textures() -> void:
	catalog.prepare_level_textures(_mem_cache[_anchor])
	_texture_count = catalog.pending_textures.size()


func _in_window(lv: int) -> bool:
	return lv >= _anchor and lv <= _anchor + LOOKAHEAD_BUFFER


func get_ready_buffer_end(from_level: int) -> int:
	if from_level == _anchor and not catalog.pending_textures.is_empty():
		return from_level - 1
	var lv := maxi(1, from_level)
	while _mem_cache.has(lv):
		lv += 1
	return lv - 1


func _queue_next() -> void:
	if _loading != 0:
		return
	for lv in range(_anchor, _anchor + LOOKAHEAD_BUFFER + 1):
		if not _mem_cache.has(lv):
			_loading = lv
			var path := _cache_path(lv)
			if FileAccess.file_exists(path) and ResourceLoader.load_threaded_request(path) == OK:
				_reading = path
			else:
				_task = WorkerThreadPool.add_task(_prepare.bind(lv), false, "LoadLevel%d" % lv)
			set_process(true)
			return
	set_process(not catalog.pending_textures.is_empty())


func _prepare(lv: int) -> void:
	# Read only after joining this task.
	_result = _generate(lv)


func _process(_delta: float) -> void:
	if not catalog.pending_textures.is_empty():
		catalog.load_texture_batch(STARTUP_BATCH_USEC)
	if _loading == 0:
		_queue_next()
		return
	if _reading != "":
		if ResourceLoader.load_threaded_get_status(_reading) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return
	elif _task == -1 or not WorkerThreadPool.is_task_completed(_task):
		return
	if _loading != 0:
		_finish_task()
		_queue_next()


func _finish_task() -> void:
	var lv := _loading
	if _reading != "":
		_result = ResourceLoader.load_threaded_get(_reading) as LevelData
		_reading = ""
		if _result == null or _result.level_number != lv or not _result.solver_verified:
			_result = _generate(lv)
	else:
		WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	_loading = 0
	if _in_window(lv):
		_mem_cache[lv] = _result
		if lv == _anchor:
			_prepare_textures()
	_result = null


func _cache_path(lv: int) -> String:
	return "%s/level_%03d.res" % [_get_versioned_cache_dir(), lv]


func _load_or_generate(lv: int) -> LevelData:
	var path := _cache_path(lv)
	if FileAccess.file_exists(path):
		var cached := ResourceLoader.load(path) as LevelData
		if cached != null and cached.level_number == lv and cached.solver_verified:
			return cached
	return _generate(lv)


func _generate(lv: int) -> LevelData:
	var path := _cache_path(lv)
	var data := RoomGenerator.generate_verified_level(
		lv, _master_seed, catalog.categories, catalog.items, catalog.room_blueprints
	)
	if data != null and data.solver_verified:
		var tmp := path.get_basename() + ".tmp.res"
		if ResourceSaver.save(data, tmp) == OK:
			if DirAccess.rename_absolute(tmp, path) != OK:
				DirAccess.remove_absolute(tmp)
	return data


func _get_versioned_cache_dir() -> String:
	return "%s/v%d/%d" % [CACHE_DIR, GENERATOR_VERSION, _master_seed]


func _exit_tree() -> void:
	if _reading != "":
		ResourceLoader.load_threaded_get(_reading)
	if _task != -1:
		WorkerThreadPool.wait_for_task_completion(_task)
	_result = null
	_mem_cache.clear()
