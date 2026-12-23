@tool
class_name LevelData
extends Resource
## Toàn bộ dữ liệu 1 màn chơi đã được Solver kiểm chứng 100% giải được.
## Có thể là file đóng băng sẵn (res://data/levels/level_001.tres .. level_030.tres)
## hoặc được EndlessLevelProvider sinh trước trên WorkerThreadPool và lưu vào user://level_cache/.

enum DifficultyTier {
	ONBOARDING = 0,
	NORMAL = 1,
	HARD = 2,
	SUPER_HARD = 3,
	RELIEF = 4,
}

@export var level_number: int = 1
@export var difficulty_tier: DifficultyTier = DifficultyTier.NORMAL
@export var room_blueprint_id: StringName = &""
@export var room_title: String = ""
@export var generation_seed: int = 0
@export var base_tray_slots: int = 5
@export var max_tray_slots: int = 7
@export var initial_open_baskets: int = 2
@export var max_baskets: int = 3
@export var tutorial_step_type: String = ""

@export var basket_queue: Array[BasketOrderData] = []
@export var placed_items: Array[PlacedItemData] = []

## Chỉ số Playliner được Solver & DifficultyCalculator xác thực.
@export var solver_verified: bool = false
@export var solver_peak_tray: int = 0
@export var difficulty_index: float = 0.0
@export var burial_ratio: float = 0.0
@export var max_layer_depth: int = 1


func get_tier_label() -> String:
	match difficulty_tier:
		DifficultyTier.ONBOARDING:
			return "TUTORIAL"
		DifficultyTier.NORMAL:
			return "NORMAL"
		DifficultyTier.HARD:
			return "HARD"
		DifficultyTier.SUPER_HARD:
			return "SUPER HARD"
		DifficultyTier.RELIEF:
			return "BONUS"
	return "NORMAL"


func get_tier_color() -> Color:
	match difficulty_tier:
		DifficultyTier.ONBOARDING:
			return Color(0.24, 0.76, 0.56)
		DifficultyTier.NORMAL:
			return Color(0.24, 0.58, 0.94)
		DifficultyTier.HARD:
			return Color(0.95, 0.52, 0.16)
		DifficultyTier.SUPER_HARD:
			return Color(0.88, 0.20, 0.28)
		DifficultyTier.RELIEF:
			return Color(0.58, 0.36, 0.92)
	return Color(0.24, 0.58, 0.94)


func get_total_item_count() -> int:
	return placed_items.size()
