@tool
class_name PlacedItemData
extends Resource
## Dữ liệu vị trí & tầng sâu của 1 vật phẩm đặt trong phòng chơi.

@export var instance_id: int = 0
@export var item_id: StringName = &""
@export var category_id: StringName = &""
@export var position: Vector2 = Vector2.ZERO
@export var rotation_deg: float = 0.0
@export var scale: Vector2 = Vector2.ONE
@export var layer_index: int = 0
@export var z_order: int = 0
@export var target_wave_index: int = 0
