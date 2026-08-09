extends Node

# movement
signal player_moved(target_grid: Vector2i)
signal enemy_moved(enemy: Node, target_grid: Vector2i)
signal enemy_encountered(enemy: Node, target_grid: Vector2i)
signal npc_interacted(npc: Node, target_grid: Vector2i)

# dialog
signal dialog_open_requested(scene_id: StringName)
signal dialog_advance_requested
signal dialog_option_selection_requested(index: int)
signal dialog_close_requested
signal dialog_started(scene: DialogScene)
signal line_requested(speaker: DialogCharacterData, text: String)
signal character_requested(entry: CharacterEntry)
signal event_triggered(game_event: GameEventData)
signal choice_requested(options: Array[DialogOption])
signal option_selected(option: DialogOption, index: int)
signal scene_changed(from_scene: DialogScene, to_scene: DialogScene)
signal dialog_finished(scene: DialogScene)

# inventory requests
signal inventory_add_requested(item_id: StringName, amount: int)
signal inventory_remove_requested(item_id: StringName, amount: int)
signal inventory_use_requested(item_id: StringName)
signal inventory_snapshot_requested

# inventory updates
signal inventory_changed(item: ItemData, current_amount: int, delta: int)
signal inventory_snapshot_updated(stacks: Array[InventoryStackData])
signal inventory_operation_rejected(item_id: StringName, reason: StringName)

signal player_data_changed(new_data: PlayerData)
