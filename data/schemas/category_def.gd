@tool
class_name CategoryDef
extends Resource
## Định nghĩa 1 danh mục giỏ chứa (ví dụ: Bottled Drink, Onion Rings).
## Thiết kế thuần chữ trên giỏ đúng chuẩn Tidy Room gốc, nhưng vẫn lưu metadata
## màu sắc & nhóm hình dáng để Playliner Generator tính độ tương đồng.

enum SilhouetteGroup {
	ROUND,
	TALL_BOTTLE,
	BOX_RECT,
	FLAT_CANOPY,
	LONG_THIN,
	PLUSH_ORGANIC,
}

@export var id: StringName = &""
@export var display_name: String = ""
@export var theme_tags: PackedStringArray = PackedStringArray()
@export var silhouette_group: SilhouetteGroup = SilhouetteGroup.ROUND
@export var confusion_partner_ids: Array[StringName] = []
@export var accent_color: Color = Color(0.25, 0.62, 0.96)
@export var is_canopy_category: bool = false
