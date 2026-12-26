@tool
class_name ItemDef
extends Resource
## Định nghĩa 1 biến thể vật phẩm cụ thể trong thư viện đồ vật.
## Khi texture != null (sprite WebP trong res://assets/sprites/items/),
## vật phẩm tự co giãn giữ đúng tỷ lệ gốc khớp size_px và dùng BitMap alpha hit-test chính xác từng pixel.

enum PlaceholderShape {
	BOTTLE,
	BURGER,
	BOX_CARTON,
	RING_BASKET,
	MUG_CUP,
	BOOK_FLAT,
	LAPTOP_CANOPY,
	PLUSH_ROUND,
	LONG_TOOL,
	BAG_PILLOW,
	GLASSES,
	BALL_SPHERE,
}

## Hệ số kích thước hiển thị trực quan cho sprite thật trên sàn phòng isometric.
const SPRITE_VISUAL_BOOST := 1.00
const DEFAULT_ALPHA_THRESHOLD := 0.2
const MASK_PATH := "res://data/item_hit_masks.res"

# Shared CPU masks avoid a GPU readback and preserve the uncompressed tap outline.
# The offline baker must also be able to run before the resource exists.
static var _masks: Resource = load(MASK_PATH) if ResourceLoader.exists(MASK_PATH) else null

@export var id: StringName = &""
@export var category_id: StringName = &""
@export var display_label: String = ""
@export var texture: Texture2D = null
@export var size_px: Vector2 = Vector2(96.0, 96.0)
@export var is_large_blocker: bool = false
@export var shape_kind: PlaceholderShape = PlaceholderShape.BOX_CARTON
@export var base_color: Color = Color(0.95, 0.55, 0.35)
@export var detail_color: Color = Color(1.0, 0.92, 0.78)
@export var accent_color: Color = Color(0.22, 0.16, 0.14)
@export var alpha_threshold: float = DEFAULT_ALPHA_THRESHOLD

var _cached_bitmap: BitMap = null


func get_hit_bitmap() -> BitMap:
	if texture == null:
		return null
	if _cached_bitmap != null:
		return _cached_bitmap
	if _masks != null and _masks.has_meta(id) and alpha_threshold == DEFAULT_ALPHA_THRESHOLD \
			and texture.resource_path == "res://assets/sprites/items/%s.webp" % id:
		var mask := _masks.get_meta(id) as BitMap
		if mask != null and mask.get_size() == Vector2i(texture.get_size()):
			_cached_bitmap = mask
			return _cached_bitmap
	# Custom textures and thresholds still use their own alpha.
	var img := texture.get_image()
	if img == null or img.is_empty() or (img.is_compressed() and img.decompress() != OK):
		return null
	_cached_bitmap = BitMap.new()
	_cached_bitmap.create_from_image_alpha(img, alpha_threshold)
	return _cached_bitmap


func get_occlusion_size() -> Vector2:
	## Kích thước logic cố định dùng đồng nhất giữa Python Baker, RoomGenerator và OcclusionGraph.
	return size_px


func get_sprite_scale() -> Vector2:
	## Tính tỷ lệ scale đồng nhất cho Sprite2D để giữ đúng tỷ lệ gốc (không bị méo hình)
	## và vừa khớp kích thước logic size_px * SPRITE_VISUAL_BOOST.
	if texture == null:
		return Vector2.ONE
	var tex_sz := texture.get_size()
	if tex_sz.x <= 0.0 or tex_sz.y <= 0.0:
		return Vector2.ONE
	var target_max := maxf(size_px.x, size_px.y) * SPRITE_VISUAL_BOOST
	var s := target_max / maxf(tex_sz.x, tex_sz.y)
	return Vector2(s, s)


func get_effective_size() -> Vector2:
	if texture != null:
		return texture.get_size() * get_sprite_scale()
	return size_px


func get_half_extents() -> Vector2:
	return get_effective_size() * 0.5
