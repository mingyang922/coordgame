extends Node

# movement
signal player_moved(target_grid: Vector2i)
signal enemy_moved(enemy: Node, target_grid: Vector2i)
signal enemy_encountered(enemy: Node, target_grid: Vector2i)
signal npc_interacted(npc: Node, target_grid: Vector2i)

# dialog
signal dialog_started(scene: DialogScene)
signal line_requested(speaker: StringName, text: String)
signal character_requested(entry: CharacterEntry)
signal event_triggered(event: GameEventData)
signal choice_requested(options: Array[DialogOption])
signal option_selected(option: DialogOption, index: int)
signal scene_changed(from_scene: DialogScene, to_scene: DialogScene)
signal dialog_finished(scene: DialogScene)

signal player_data_changed(new_data: PlayerData)
