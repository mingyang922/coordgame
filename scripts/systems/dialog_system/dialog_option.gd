extends Resource
class_name DialogOption

@export var text: String
## Predefined game events emitted in order after this option is selected.
@export var game_events: Array[GameEventData] = []
@export var next_entry_id: StringName
@export var next_scene_id: StringName
