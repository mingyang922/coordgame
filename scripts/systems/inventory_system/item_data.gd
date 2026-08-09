extends Resource
class_name ItemData

enum Category { CONSUMABLE, KEY_ITEM, EQUIPMENT, MISC }

@export var id: StringName
@export var display_name: String
@export_multiline var description: String
@export var category: Category = Category.MISC
@export var icon: Texture2D
@export_range(1, 999, 1) var max_stack: int = 99
@export var consumable: bool = false
## Effects are emitted through EventBus when the item is used.
@export var use_events: Array[GameEventData] = []
