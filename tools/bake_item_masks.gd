extends SceneTree
## Regenerate after changing item WebPs: godot --headless --script tools/bake_item_masks.gd
## Verify without writing: append -- --check

const SOURCE := "res://assets/sprites/items"
const OUTPUT := ItemDef.MASK_PATH


func _initialize() -> void:
	var masks := Resource.new()
	var count := 0
	for file in DirAccess.get_files_at(SOURCE):
		if not file.ends_with(".webp"):
			continue
		# Read the original alpha before block compression or padding.
		var img := Image.new()
		if img.load_webp_from_buffer(FileAccess.get_file_as_bytes(SOURCE.path_join(file))) != OK:
			printerr("Cannot read ", file)
			quit(1)
			return
		var mask := BitMap.new()
		mask.create_from_image_alpha(img, ItemDef.DEFAULT_ALPHA_THRESHOLD)
		masks.set_meta(file.get_basename(), mask)
		count += 1
	if count == 0:
		printerr("No item sprites found")
		quit(1)
		return
	if not OS.get_cmdline_user_args().has("--check"):
		var error := ResourceSaver.save(masks, OUTPUT, ResourceSaver.FLAG_COMPRESS)
		if error != OK:
			printerr("Cannot save masks: ", error_string(error))
			quit(1)
			return
	var saved := ResourceLoader.load(OUTPUT, "", ResourceLoader.CACHE_MODE_IGNORE)
	if saved == null or saved.get_meta_list().size() != count:
		printerr("Missing or outdated item masks")
		quit(1)
		return
	for id in masks.get_meta_list():
		var expected: BitMap = masks.get_meta(id)
		var actual := saved.get_meta(id, null) as BitMap
		if actual == null or actual.get_size() != expected.get_size() or \
				actual.convert_to_image().get_data() != expected.convert_to_image().get_data():
			printerr("Incorrect hit mask for ", id)
			quit(1)
			return
	print("Verified ", count, " hit masks against source alpha")
	quit()
