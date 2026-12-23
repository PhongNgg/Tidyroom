@tool
class_name BasketOrderData
extends Resource
## Dữ liệu 1 đơn hàng giỏ chứa trong BasketQueue.

@export var category_id: StringName = &""
@export var display_name: String = ""
@export var required_count: int = 3
@export var wave_index: int = 0
@export var is_choke_order: bool = false
