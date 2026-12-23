@tool
class_name ContentCatalog
extends RefCounted
## Thư viện trung tâm quản lý 40 Danh mục (CategoryDef), 120 Biến thể đồ vật (ItemDef)
## và 10 Phòng mẫu (RoomBlueprint) với các vùng Polygon2D SpawnZones góc nhìn 45° oblique.
## Hỗ trợ tự động nạp ghi đè bằng file .tres/.webp thật trong res://data/ khi có asset cuối.

const MAX_AUTO_VARIANTS := 8

## Kích thước size_px riêng cho các biến thể v4/v5 khác biệt rõ với kích thước gốc của category.
## Bắt buộc đồng bộ 1-1 với VARIANT_SIZE_OVERRIDES trong tools/bake_starter_levels.py.
const VARIANT_SIZE_OVERRIDES := {
	&"bottled_drink_v4": Vector2(64, 120),
	&"bottled_drink_v5": Vector2(76, 102),
	&"pizza_box_v4": Vector2(148, 124),
	&"pizza_box_v5": Vector2(134, 112),
	&"speaker_v4": Vector2(114, 76),
	&"towel_v4": Vector2(112, 86),
	&"wrench_v4": Vector2(124, 58),
	&"screwdriver_v4": Vector2(96, 48),
}

var categories: Dictionary = {}          # StringName -> CategoryDef
var items: Dictionary = {}               # StringName -> ItemDef
var room_blueprints: Array[RoomBlueprint] = []
var room_by_id: Dictionary = {}          # StringName -> RoomBlueprint


func build_default_catalog() -> void:
	categories.clear()
	items.clear()
	room_blueprints.clear()
	room_by_id.clear()

	_register_all_categories_and_items()
	_register_all_room_blueprints()
	_load_optional_resource_overrides()


func get_category(cat_id: StringName) -> CategoryDef:
	return categories.get(cat_id, null)


func get_item(item_id: StringName) -> ItemDef:
	return items.get(item_id, null)


func get_room(room_id: StringName) -> RoomBlueprint:
	return room_by_id.get(room_id, room_blueprints[0] if not room_blueprints.is_empty() else null)


func _register_all_categories_and_items() -> void:
	# [id, display_name, silhouette, confusion_partners, shape_kind, size, is_canopy, palette_variants]
	var specs: Array = [
		# --- Nhóm 1: Đồ ăn & Nước uống (Cinema / Kitchen / Cafe) ---
		[&"bottled_drink", "Bottled Drink", CategoryDef.SilhouetteGroup.TALL_BOTTLE, [&"sauce_bottle", &"shampoo_bottle"], ItemDef.PlaceholderShape.BOTTLE, Vector2(68, 114), false, [Color("#39B54A"), Color("#FF9800"), Color("#8E44AD")]],
		[&"sauce_bottle", "Sauce Bottle", CategoryDef.SilhouetteGroup.TALL_BOTTLE, [&"bottled_drink"], ItemDef.PlaceholderShape.BOTTLE, Vector2(64, 108), false, [Color("#E53935"), Color("#FBC02D"), Color("#D84315")]],
		[&"onion_rings", "Onion Rings", CategoryDef.SilhouetteGroup.ROUND, [&"popcorn", &"fries"], ItemDef.PlaceholderShape.RING_BASKET, Vector2(96, 86), false, [Color("#F5A623"), Color("#E69517"), Color("#FFB74D")]],
		[&"burger", "Burger", CategoryDef.SilhouetteGroup.ROUND, [&"croissant", &"sandwich"], ItemDef.PlaceholderShape.BURGER, Vector2(96, 88), false, [Color("#D9822B"), Color("#C9701F"), Color("#E3963E")]],
		[&"fries", "French Fries", CategoryDef.SilhouetteGroup.BOX_RECT, [&"popcorn", &"onion_rings"], ItemDef.PlaceholderShape.BOX_CARTON, Vector2(82, 98), false, [Color("#E53935"), Color("#D32F2F"), Color("#F44336")]],
		[&"popcorn", "Popcorn", CategoryDef.SilhouetteGroup.BOX_RECT, [&"fries", &"onion_rings"], ItemDef.PlaceholderShape.BOX_CARTON, Vector2(90, 104), false, [Color("#FF5252"), Color("#1E88E5"), Color("#FFCA28")]],
		[&"coffee_cup", "Coffee Cup", CategoryDef.SilhouetteGroup.ROUND, [&"ceramic_mug", &"milkshake"], ItemDef.PlaceholderShape.MUG_CUP, Vector2(74, 96), false, [Color("#8D6E63"), Color("#6D4C41"), Color("#A1887F")]],
		[&"ceramic_mug", "Ceramic Mug", CategoryDef.SilhouetteGroup.ROUND, [&"coffee_cup", &"milkshake"], ItemDef.PlaceholderShape.MUG_CUP, Vector2(78, 88), false, [Color("#42A5F5"), Color("#EC407A"), Color("#66BB6A")]],
		[&"milkshake", "Milkshake", CategoryDef.SilhouetteGroup.TALL_BOTTLE, [&"coffee_cup", &"bottled_drink"], ItemDef.PlaceholderShape.MUG_CUP, Vector2(70, 112), false, [Color("#F48FB1"), Color("#CE93D8"), Color("#FFE082")]],
		[&"croissant", "Croissant", CategoryDef.SilhouetteGroup.ROUND, [&"burger", &"sandwich"], ItemDef.PlaceholderShape.RING_BASKET, Vector2(94, 74), false, [Color("#D48A3B"), Color("#C67A2E"), Color("#E09F50")]],
		[&"sandwich", "Sandwich", CategoryDef.SilhouetteGroup.BOX_RECT, [&"burger", &"croissant"], ItemDef.PlaceholderShape.BURGER, Vector2(96, 80), false, [Color("#E8C07D"), Color("#D9AF6B"), Color("#F0CF8E")]],
		[&"pizza_box", "Pizza Box", CategoryDef.SilhouetteGroup.FLAT_CANOPY, [&"laptop", &"sketch_frame"], ItemDef.PlaceholderShape.LAPTOP_CANOPY, Vector2(142, 118), true, [Color("#EFE0C8"), Color("#F3D5B5"), Color("#E8C5A0")]],

		# --- Nhóm 2: Văn phòng phẩm & Nghệ thuật (Study / Art Studio) ---
		[&"notebook", "Notebook", CategoryDef.SilhouetteGroup.BOX_RECT, [&"textbook", &"comic_book"], ItemDef.PlaceholderShape.BOOK_FLAT, Vector2(96, 112), false, [Color("#29B6F6"), Color("#AB47BC"), Color("#66BB6A")]],
		[&"textbook", "Textbook", CategoryDef.SilhouetteGroup.BOX_RECT, [&"notebook", &"comic_book"], ItemDef.PlaceholderShape.BOOK_FLAT, Vector2(104, 118), false, [Color("#3949AB"), Color("#C62828"), Color("#2E7D32")]],
		[&"comic_book", "Comic Book", CategoryDef.SilhouetteGroup.BOX_RECT, [&"notebook", &"textbook"], ItemDef.PlaceholderShape.BOOK_FLAT, Vector2(98, 114), false, [Color("#FF7043"), Color("#FFCA28"), Color("#26C6DA")]],
		[&"paint_brush", "Paint Brush", CategoryDef.SilhouetteGroup.LONG_THIN, [&"pencil", &"screwdriver"], ItemDef.PlaceholderShape.LONG_TOOL, Vector2(114, 48), false, [Color("#8D6E63"), Color("#5D4037"), Color("#FF7043")]],
		[&"pencil", "Pencil", CategoryDef.SilhouetteGroup.LONG_THIN, [&"paint_brush", &"toothbrush"], ItemDef.PlaceholderShape.LONG_TOOL, Vector2(108, 42), false, [Color("#FFD54F"), Color("#4FC3F7"), Color("#FF8A65")]],
		[&"paint_jar", "Paint Jar", CategoryDef.SilhouetteGroup.ROUND, [&"ceramic_mug", &"spray_can"], ItemDef.PlaceholderShape.MUG_CUP, Vector2(72, 84), false, [Color("#EC407A"), Color("#29B6F6"), Color("#9CCC65")]],
		[&"sketch_frame", "Art Frame", CategoryDef.SilhouetteGroup.FLAT_CANOPY, [&"pizza_box", &"laptop"], ItemDef.PlaceholderShape.LAPTOP_CANOPY, Vector2(138, 116), true, [Color("#C59B6D"), Color("#A67C52"), Color("#D7B58C")]],
		[&"scissors", "Scissors", CategoryDef.SilhouetteGroup.LONG_THIN, [&"wrench", &"screwdriver"], ItemDef.PlaceholderShape.LONG_TOOL, Vector2(106, 56), false, [Color("#42A5F5"), Color("#EF5350"), Color("#66BB6A")]],

		# --- Nhóm 3: Điện tử & Giải trí (Cinema / Living / Bedroom) ---
		[&"laptop", "Laptop", CategoryDef.SilhouetteGroup.FLAT_CANOPY, [&"pizza_box", &"sketch_frame"], ItemDef.PlaceholderShape.LAPTOP_CANOPY, Vector2(146, 116), true, [Color("#90A4AE"), Color("#78909C"), Color("#B0BEC5")]],
		[&"clapperboard", "Clapperboard", CategoryDef.SilhouetteGroup.BOX_RECT, [&"speaker", &"notebook"], ItemDef.PlaceholderShape.BOX_CARTON, Vector2(104, 92), false, [Color("#37474F"), Color("#263238"), Color("#455A64")]],
		[&"cinema_glasses", "3D Glasses", CategoryDef.SilhouetteGroup.LONG_THIN, [&"eyeglasses"], ItemDef.PlaceholderShape.GLASSES, Vector2(106, 56), false, [Color("#EF5350"), Color("#42A5F5"), Color("#263238")]],
		[&"eyeglasses", "Eyeglasses", CategoryDef.SilhouetteGroup.LONG_THIN, [&"cinema_glasses"], ItemDef.PlaceholderShape.GLASSES, Vector2(102, 52), false, [Color("#5D4037"), Color("#263238"), Color("#FFB300")]],
		[&"speaker", "Speaker", CategoryDef.SilhouetteGroup.BOX_RECT, [&"clapperboard", &"toy_block"], ItemDef.PlaceholderShape.BOX_CARTON, Vector2(94, 106), false, [Color("#455A64"), Color("#37474F"), Color("#546E7A")]],
		[&"headphones", "Headphones", CategoryDef.SilhouetteGroup.ROUND, [&"eyeglasses", &"bowling_ball"], ItemDef.PlaceholderShape.RING_BASKET, Vector2(96, 94), false, [Color("#7E57C2"), Color("#EC407A"), Color("#26A69A")]],

		# --- Nhóm 4: Đồ chơi, Thú bông & Phòng ngủ ---
		[&"plush_toy", "Plush Toy", CategoryDef.SilhouetteGroup.PLUSH_ORGANIC, [&"dino_toy", &"rubber_duck"], ItemDef.PlaceholderShape.PLUSH_ROUND, Vector2(102, 102), false, [Color("#F48FB1"), Color("#A1887F"), Color("#80DEEA")]],
		[&"dino_toy", "Dino Toy", CategoryDef.SilhouetteGroup.PLUSH_ORGANIC, [&"plush_toy", &"rubber_duck"], ItemDef.PlaceholderShape.PLUSH_ROUND, Vector2(104, 98), false, [Color("#4DB6AC"), Color("#81C784"), Color("#FFB74D")]],
		[&"bowling_ball", "Bowling Ball", CategoryDef.SilhouetteGroup.ROUND, [&"rubber_duck", &"headphones"], ItemDef.PlaceholderShape.BALL_SPHERE, Vector2(96, 96), false, [Color("#00897B"), Color("#3949AB"), Color("#8E24AA")]],
		[&"pillow", "Pillow", CategoryDef.SilhouetteGroup.FLAT_CANOPY, [&"tshirt", &"backpack"], ItemDef.PlaceholderShape.BAG_PILLOW, Vector2(138, 114), true, [Color("#FFCC80"), Color("#CE93D8"), Color("#80CBC4")]],
		[&"tshirt", "T-Shirt", CategoryDef.SilhouetteGroup.FLAT_CANOPY, [&"pillow", &"towel"], ItemDef.PlaceholderShape.BAG_PILLOW, Vector2(126, 112), true, [Color("#4FC3F7"), Color("#FF8A65"), Color("#AED581")]],
		[&"backpack", "Backpack", CategoryDef.SilhouetteGroup.FLAT_CANOPY, [&"pillow", &"tshirt"], ItemDef.PlaceholderShape.BAG_PILLOW, Vector2(132, 122), true, [Color("#EF5350"), Color("#5C6BC0"), Color("#26A69A")]],

		# --- Nhóm 5: Nhà tắm & Dụng cụ xưởng (Bathroom / Garage) ---
		[&"shampoo_bottle", "Shampoo", CategoryDef.SilhouetteGroup.TALL_BOTTLE, [&"bottled_drink", &"spray_can"], ItemDef.PlaceholderShape.BOTTLE, Vector2(70, 114), false, [Color("#26C6DA"), Color("#AB47BC"), Color("#66BB6A")]],
		[&"towel", "Rolled Towel", CategoryDef.SilhouetteGroup.ROUND, [&"tshirt", &"pillow"], ItemDef.PlaceholderShape.RING_BASKET, Vector2(106, 78), false, [Color("#FFF59D"), Color("#B2DFDB"), Color("#F8BBD0")]],
		[&"rubber_duck", "Rubber Duck", CategoryDef.SilhouetteGroup.PLUSH_ORGANIC, [&"plush_toy", &"dino_toy"], ItemDef.PlaceholderShape.PLUSH_ROUND, Vector2(84, 84), false, [Color("#FFD54F"), Color("#FFEE58"), Color("#FFCA28")]],
		[&"toothbrush", "Toothbrush", CategoryDef.SilhouetteGroup.LONG_THIN, [&"pencil", &"screwdriver"], ItemDef.PlaceholderShape.LONG_TOOL, Vector2(106, 40), false, [Color("#29B6F6"), Color("#EC407A"), Color("#66BB6A")]],
		[&"wrench", "Wrench", CategoryDef.SilhouetteGroup.LONG_THIN, [&"screwdriver", &"scissors"], ItemDef.PlaceholderShape.LONG_TOOL, Vector2(118, 52), false, [Color("#90A4AE"), Color("#78909C"), Color("#B0BEC5")]],
		[&"screwdriver", "Screwdriver", CategoryDef.SilhouetteGroup.LONG_THIN, [&"wrench", &"paint_brush"], ItemDef.PlaceholderShape.LONG_TOOL, Vector2(114, 44), false, [Color("#FF7043"), Color("#FFA726"), Color("#42A5F5")]],
		[&"spray_can", "Spray Can", CategoryDef.SilhouetteGroup.TALL_BOTTLE, [&"shampoo_bottle", &"paint_jar"], ItemDef.PlaceholderShape.BOTTLE, Vector2(68, 110), false, [Color("#EF5350"), Color("#42A5F5"), Color("#FFEE58")]],
		[&"toy_block", "Toy Block", CategoryDef.SilhouetteGroup.BOX_RECT, [&"speaker", &"fries"], ItemDef.PlaceholderShape.BOX_CARTON, Vector2(84, 84), false, [Color("#EF5350"), Color("#42A5F5"), Color("#FFCA28")]],
	]

	for spec in specs:
		var cdef := CategoryDef.new()
		cdef.id = spec[0]
		cdef.display_name = spec[1]
		cdef.silhouette_group = spec[2]
		var partners: Array[StringName] = []
		for p in spec[3]:
			partners.append(p)
		cdef.confusion_partner_ids = partners
		cdef.is_canopy_category = spec[6]
		var colors: Array = spec[7]
		cdef.accent_color = colors[0]
		categories[cdef.id] = cdef

		# 1. Luôn đăng ký 3 biến thể cơ sở v1..v3 từ mảng colors
		for v in range(1, colors.size() + 1):
			var idef := ItemDef.new()
			idef.id = StringName("%s_v%d" % [String(cdef.id), v])
			idef.category_id = cdef.id
			idef.display_label = cdef.display_name
			idef.shape_kind = spec[4]
			idef.size_px = VARIANT_SIZE_OVERRIDES.get(idef.id, spec[5])
			idef.is_large_blocker = spec[6]
			var base_col: Color = colors[(v - 1) % colors.size()]
			idef.base_color = base_col
			idef.detail_color = base_col.lightened(0.42)
			idef.accent_color = base_col.darkened(0.45)
			var item_tex_path := "res://assets/sprites/items/%s.webp" % String(idef.id)
			if ResourceLoader.exists(item_tex_path):
				idef.texture = ResourceLoader.load(item_tex_path) as Texture2D
			items[idef.id] = idef

		# 2. Tự động đăng ký thêm các biến thể mở rộng v4..MAX_AUTO_VARIANTS khi texture tồn tại thật
		for v in range(colors.size() + 1, MAX_AUTO_VARIANTS + 1):
			var item_tex_path := "res://assets/sprites/items/%s_v%d.webp" % [String(cdef.id), v]
			if not ResourceLoader.exists(item_tex_path):
				continue
			var idef := ItemDef.new()
			idef.id = StringName("%s_v%d" % [String(cdef.id), v])
			idef.category_id = cdef.id
			idef.display_label = cdef.display_name
			idef.shape_kind = spec[4]
			idef.size_px = VARIANT_SIZE_OVERRIDES.get(idef.id, spec[5])
			idef.is_large_blocker = spec[6]
			var base_col: Color = colors[(v - 1) % colors.size()]
			idef.base_color = base_col
			idef.detail_color = base_col.lightened(0.42)
			idef.accent_color = base_col.darkened(0.45)
			idef.texture = ResourceLoader.load(item_tex_path) as Texture2D
			items[idef.id] = idef


func _register_all_room_blueprints() -> void:
	# 10 phòng nền 45° oblique (gồm đúng Art Studio & Cinema Lobby từ ảnh tham chiếu!)
	var room_specs: Array = [
		[&"study_desk", "Study Desk", "study", Color("#D8B48A"), Color("#F2DFC8"), Color("#7B5A42"), [&"notebook", &"textbook", &"pencil", &"scissors", &"coffee_cup", &"eyeglasses", &"laptop", &"backpack"]],
		[&"cozy_kitchen", "Cozy Kitchen", "kitchen", Color("#DFC49C"), Color("#F4E7D3"), Color("#8C5E3C"), [&"ceramic_mug", &"bottled_drink", &"sauce_bottle", &"croissant", &"sandwich", &"pizza_box", &"coffee_cup", &"burger"]],
		[&"living_room", "Living Room", "living", Color("#C9A27E"), Color("#EED7C5"), Color("#6E503E"), [&"pillow", &"headphones", &"comic_book", &"ceramic_mug", &"plush_toy", &"laptop", &"eyeglasses", &"popcorn"]],
		[&"mini_cafe", "Coffee Bar", "cafe", Color("#BA8F68"), Color("#E8D3BD"), Color("#5C3D2E"), [&"coffee_cup", &"croissant", &"milkshake", &"sandwich", &"ceramic_mug", &"bottled_drink", &"burger", &"fries"]],
		[&"bedroom_nook", "Cozy Bedroom", "bedroom", Color("#D2AE8D"), Color("#EED4DE"), Color("#7C5668"), [&"tshirt", &"pillow", &"backpack", &"eyeglasses", &"plush_toy", &"notebook", &"headphones", &"laptop"]],
		[&"art_studio", "Art Studio", "art", Color("#D8A670"), Color("#E6B8C8"), Color("#846249"), [&"paint_brush", &"paint_jar", &"sketch_frame", &"pencil", &"scissors", &"notebook", &"ceramic_mug", &"pillow", &"backpack", &"tshirt"]],
		[&"cinema_lobby", "Cinema Lobby", "cinema", Color("#6E2440"), Color("#4A182D"), Color("#D4A238"), [&"bottled_drink", &"onion_rings", &"burger", &"fries", &"popcorn", &"clapperboard", &"cinema_glasses", &"plush_toy", &"dino_toy", &"laptop", &"speaker", &"bowling_ball", &"milkshake", &"pizza_box"]],
		[&"bathroom_vanity", "Bathroom Vanity", "bath", Color("#A9D6D2"), Color("#D9F0EE"), Color("#488885"), [&"towel", &"shampoo_bottle", &"toothbrush", &"rubber_duck", &"spray_can", &"ceramic_mug", &"eyeglasses", &"tshirt"]],
		[&"kids_playroom", "Kids Playroom", "kids", Color("#E4C389"), Color("#FCE4B8"), Color("#C97B4B"), [&"toy_block", &"dino_toy", &"plush_toy", &"comic_book", &"bowling_ball", &"pillow", &"backpack", &"pencil", &"rubber_duck", &"headphones"]],
		[&"retro_garage", "Retro Workshop", "garage", Color("#9CA3A8"), Color("#6F7880"), Color("#D97724"), [&"wrench", &"screwdriver", &"spray_can", &"scissors", &"paint_jar", &"speaker", &"backpack", &"bottled_drink", &"pizza_box", &"laptop"]],
	]

	for r in room_specs:
		var bp := RoomBlueprint.new()
		bp.id = r[0]
		bp.display_name = r[1]
		bp.theme_tag = r[2]
		bp.floor_color = r[3]
		bp.wall_color = r[4]
		bp.accent_color = r[5]
		bp.room_bounds = Rect2(Vector2(-1000.0, -740.0), Vector2(2000.0, 2140.0))

		var room_tex_path := "res://assets/sprites/rooms/%s.webp" % String(bp.id)
		if ResourceLoader.exists(room_tex_path):
			bp.background_texture = ResourceLoader.load(room_tex_path) as Texture2D

		# Đa vùng thả đồ chuẩn Tidy Room!: Zone 0 = sàn chính, Zone 1..K = bề mặt nội thất (bàn, ghế, giường, kệ, quầy, bồn tắm...)
		# Bắt buộc đồng bộ 1-1 với ROOM_ZONES trong tools/bake_starter_levels.py.
		var main_floor: PackedVector2Array
		if bp.id == &"cinema_lobby":
			main_floor = PackedVector2Array([
				Vector2(-28.0, -141.0),
				Vector2(430.0, 106.0),
				Vector2(507.0, 331.0),
				Vector2(-14.0, 690.0),
				Vector2(-542.0, 331.0),
				Vector2(-486.0, 77.0),
			])
		else:
			main_floor = PackedVector2Array([
				Vector2(0.0, -127.0),
				Vector2(542.0, 148.0),
				Vector2(556.0, 458.0),
				Vector2(0.0, 845.0),
				Vector2(-556.0, 458.0),
				Vector2(-542.0, 148.0),
			])
		var zones: Array[PackedVector2Array] = [main_floor]
		var weights := PackedFloat32Array([0.70])
		match bp.id:
			&"study_desk":
				zones.append(PackedVector2Array([Vector2(-220.0, -165.0), Vector2(-110.0, -95.0), Vector2(-430.0, 90.0), Vector2(-540.0, 20.0)]))
				weights = PackedFloat32Array([0.74, 0.26])
			&"cozy_kitchen":
				zones.append(PackedVector2Array([Vector2(-630.0, -10.0), Vector2(-30.0, -355.0), Vector2(65.0, -300.0), Vector2(-535.0, 50.0)]))
				zones.append(PackedVector2Array([Vector2(65.0, -300.0), Vector2(560.0, -10.0), Vector2(465.0, 50.0), Vector2(-35.0, -240.0)]))
				zones.append(PackedVector2Array([Vector2(555.0, -10.0), Vector2(635.0, 40.0), Vector2(490.0, 135.0), Vector2(410.0, 85.0)]))
				weights = PackedFloat32Array([0.66, 0.14, 0.14, 0.06])
			&"living_room":
				zones.append(PackedVector2Array([Vector2(-570.0, 35.0), Vector2(-270.0, -140.0), Vector2(-200.0, -100.0), Vector2(-500.0, 75.0)]))
				zones.append(PackedVector2Array([Vector2(195.0, -95.0), Vector2(515.0, 90.0), Vector2(440.0, 135.0), Vector2(120.0, -50.0)]))
				weights = PackedFloat32Array([0.68, 0.18, 0.14])
			&"mini_cafe":
				zones.append(PackedVector2Array([Vector2(0.0, -250.0), Vector2(450.0, 10.0), Vector2(340.0, 75.0), Vector2(-110.0, -185.0)]))
				zones.append(PackedVector2Array([Vector2(475.0, -60.0), Vector2(625.0, 25.0), Vector2(565.0, 60.0), Vector2(415.0, -25.0)]))
				weights = PackedFloat32Array([0.68, 0.22, 0.10])
			&"bedroom_nook":
				zones.append(PackedVector2Array([Vector2(30.0, -165.0), Vector2(170.0, -85.0), Vector2(-230.0, 145.0), Vector2(-370.0, 65.0)]))
				zones.append(PackedVector2Array([Vector2(320.0, -60.0), Vector2(430.0, 5.0), Vector2(330.0, 65.0), Vector2(220.0, 0.0)]))
				weights = PackedFloat32Array([0.66, 0.26, 0.08])
			&"art_studio":
				zones.append(PackedVector2Array([Vector2(-110.0, -230.0), Vector2(130.0, -95.0), Vector2(-120.0, 45.0), Vector2(-360.0, -85.0)]))
				zones.append(PackedVector2Array([Vector2(555.0, -470.0), Vector2(805.0, -325.0), Vector2(730.0, -275.0), Vector2(475.0, -420.0)]))
				weights = PackedFloat32Array([0.74, 0.18, 0.08])
			&"cinema_lobby":
				zones.append(PackedVector2Array([Vector2(185.0, -350.0), Vector2(685.0, -95.0), Vector2(610.0, -25.0), Vector2(115.0, -285.0)]))
				zones.append(PackedVector2Array([Vector2(-85.0, -420.0), Vector2(-85.0, -335.0), Vector2(-760.0, 45.0), Vector2(-795.0, -25.0)]))
				zones.append(PackedVector2Array([Vector2(705.0, -45.0), Vector2(860.0, 45.0), Vector2(790.0, 140.0), Vector2(600.0, 35.0)]))
				weights = PackedFloat32Array([0.62, 0.18, 0.12, 0.08])
			&"bathroom_vanity":
				zones.append(PackedVector2Array([Vector2(-360.0, -220.0), Vector2(-245.0, -150.0), Vector2(-610.0, 60.0), Vector2(-725.0, -10.0)]))
				zones.append(PackedVector2Array([Vector2(140.0, -155.0), Vector2(540.0, 75.0), Vector2(415.0, 180.0), Vector2(25.0, -55.0)]))
				weights = PackedFloat32Array([0.66, 0.16, 0.18])
			&"kids_playroom":
				zones.append(PackedVector2Array([Vector2(-430.0, -170.0), Vector2(-360.0, -125.0), Vector2(-765.0, 110.0), Vector2(-835.0, 65.0)]))
				zones.append(PackedVector2Array([Vector2(430.0, -165.0), Vector2(835.0, 70.0), Vector2(765.0, 115.0), Vector2(360.0, -120.0)]))
				zones.append(PackedVector2Array([Vector2(0.0, -240.0), Vector2(175.0, -130.0), Vector2(0.0, -25.0), Vector2(-175.0, -130.0)]))
				weights = PackedFloat32Array([0.64, 0.12, 0.12, 0.12])
			&"retro_garage":
				zones.append(PackedVector2Array([Vector2(125.0, -215.0), Vector2(775.0, 145.0), Vector2(690.0, 195.0), Vector2(40.0, -165.0)]))
				weights = PackedFloat32Array([0.72, 0.28])
		bp.spawn_zones = zones
		bp.spawn_zone_weights = weights
		bp.static_furniture_rects = [
			Rect2(Vector2(-470.0, -430.0), Vector2(220.0, 160.0)),
			Rect2(Vector2(240.0, -420.0), Vector2(220.0, 150.0)),
		]
		var pref: Array[StringName] = []
		for cid in r[6]:
			pref.append(cid)
		bp.preferred_categories = pref

		room_blueprints.append(bp)
		room_by_id[bp.id] = bp


func _load_optional_resource_overrides() -> void:
	## Nếu đội Art đã đặt file .tres thật vào res://data/items/ hoặc res://data/rooms/, tự động nạp đè!
	_scan_override_dir("res://data/categories", func(res: Resource) -> void:
		if res is CategoryDef and res.id != &"":
			categories[res.id] = res
	)
	_scan_override_dir("res://data/items", func(res: Resource) -> void:
		if res is ItemDef and res.id != &"":
			items[res.id] = res
	)
	_scan_override_dir("res://data/rooms", func(res: Resource) -> void:
		if res is RoomBlueprint and res.id != &"":
			room_by_id[res.id] = res
			var replaced := false
			for i in range(room_blueprints.size()):
				if room_blueprints[i].id == res.id:
					room_blueprints[i] = res
					replaced = true
					break
			if not replaced:
				room_blueprints.append(res)
	)


func _scan_override_dir(dir_path: String, callback: Callable) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	var seen: Dictionary = {}
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		if not dir.current_is_dir():
			var clean_name := fname.trim_suffix(".remap")
			if clean_name.ends_with(".tres") and not seen.has(clean_name):
				seen[clean_name] = true
				var res := ResourceLoader.load(dir_path.path_join(clean_name))
				if res != null:
					callback.call(res)
		fname = dir.get_next()
	dir.list_dir_end()
