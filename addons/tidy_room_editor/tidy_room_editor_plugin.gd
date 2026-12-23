@tool
extends EditorPlugin
## Dock công cụ trong Godot 4.7 Editor giúp:
## - Sinh & đóng băng hàng loạt màn chơi (Pre-Bake) vào res://data/levels/
## - Kiểm chứng khả năng giải 100% của mọi file .tres bằng LevelSolver
## - Xem nhanh chỉ số Playliner (Tier, Items, Burial %, Peak Tray, DI)

var _dock: Control = null
var _from_spin: SpinBox
var _to_spin: SpinBox
var _seed_spin: SpinBox
var _log_box: RichTextLabel


func _enter_tree() -> void:
	_dock = _build_dock()
	add_control_to_dock(DOCK_SLOT_RIGHT_UL, _dock)


func _exit_tree() -> void:
	if _dock != null:
		remove_control_from_docks(_dock)
		_dock.queue_free()
		_dock = null


func _build_dock() -> Control:
	var root := VBoxContainer.new()
	root.name = "TidyRoomPlayliner"
	root.add_theme_constant_override("separation", 8)

	var header := Label.new()
	header.text = "Tidy Room — Playliner Level Baker"
	header.add_theme_font_size_override("font_size", 16)
	root.add_child(header)

	var range_h := HBoxContainer.new()
	root.add_child(range_h)

	var l1 := Label.new()
	l1.text = "From:"
	range_h.add_child(l1)
	_from_spin = SpinBox.new()
	_from_spin.min_value = 1
	_from_spin.max_value = 9999
	_from_spin.value = 1
	range_h.add_child(_from_spin)

	var l2 := Label.new()
	l2.text = "To:"
	range_h.add_child(l2)
	_to_spin = SpinBox.new()
	_to_spin.min_value = 1
	_to_spin.max_value = 9999
	_to_spin.value = 30
	range_h.add_child(_to_spin)

	var seed_h := HBoxContainer.new()
	root.add_child(seed_h)
	var ls := Label.new()
	ls.text = "Master Seed:"
	seed_h.add_child(ls)
	_seed_spin = SpinBox.new()
	_seed_spin.min_value = 1
	_seed_spin.max_value = 2147483647
	_seed_spin.value = 20261222
	_seed_spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seed_h.add_child(_seed_spin)

	var bake_btn := Button.new()
	bake_btn.text = "Generate & Pre-Bake Range (.tres)"
	bake_btn.pressed.connect(_on_bake_pressed)
	root.add_child(bake_btn)

	var validate_btn := Button.new()
	validate_btn.text = "Validate All Pre-Baked Levels"
	validate_btn.pressed.connect(_on_validate_all_pressed)
	root.add_child(validate_btn)

	_log_box = RichTextLabel.new()
	_log_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log_box.custom_minimum_size = Vector2(260.0, 280.0)
	_log_box.text = "Ready. Use 2D Scene Paint Mode (B) to fine-tune rooms."
	root.add_child(_log_box)

	return root


func _on_bake_pressed() -> void:
	var catalog := ContentCatalog.new()
	catalog.build_default_catalog()
	DirAccess.make_dir_recursive_absolute("res://data/levels")

	var from_lv := int(_from_spin.value)
	var to_lv := maxi(from_lv, int(_to_spin.value))
	var master_seed := int(_seed_spin.value)

	_log_box.clear()
	_log_box.append_text("Baking levels %d..%d...\n" % [from_lv, to_lv])

	var ok_count := 0
	for lv in range(from_lv, to_lv + 1):
		var data := RoomGenerator.generate_verified_level(
			lv, master_seed, catalog.categories, catalog.items, catalog.room_blueprints
		)
		var path := "res://data/levels/level_%03d.tres" % lv
		ResourceSaver.save(data, path)
		if data.solver_verified:
			ok_count += 1
		_log_box.append_text("Lv %d [%s] items=%d peak=%d DI=%.1f %s\n" % [
			lv, data.get_tier_label(), data.get_total_item_count(),
			data.solver_peak_tray, data.difficulty_index,
			"OK" if data.solver_verified else "FAIL"
		])
	_log_box.append_text("\nDone! Verified solvable: %d/%d\n" % [ok_count, to_lv - from_lv + 1])
	EditorInterface.get_resource_filesystem().scan()


func _on_validate_all_pressed() -> void:
	var catalog := ContentCatalog.new()
	catalog.build_default_catalog()
	_log_box.clear()
	var dir := DirAccess.open("res://data/levels")
	if dir == null:
		_log_box.append_text("No res://data/levels directory found.\n")
		return
	var files: Array[String] = []
	dir.list_dir_begin()
	var fn := dir.get_next()
	while fn != "":
		if not dir.current_is_dir() and fn.ends_with(".tres"):
			files.append(fn)
		fn = dir.get_next()
	dir.list_dir_end()
	files.sort()

	var passed := 0
	for f in files:
		var lv := ResourceLoader.load("res://data/levels/" + f) as LevelData
		if lv == null:
			continue
		var res := LevelSolver.solve(lv, catalog.items)
		if res.solvable:
			passed += 1
		_log_box.append_text("%s: %s (peak=%d, items=%d)\n" % [
			f, "PASS" if res.solvable else "FAIL", res.peak_tray_used, lv.get_total_item_count()
		])
	_log_box.append_text("\nTotal Verified: %d/%d\n" % [passed, files.size()])
