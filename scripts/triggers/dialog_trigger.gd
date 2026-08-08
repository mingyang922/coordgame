extends Node
class_name DialogTrigger
 
 
 func _ready() -> void:
 	EventBus.npc_interacted.connect(_on_npc_interacted)
 
 
 func _on_npc_interacted(npc: Node, _grid: Vector2i) -> void:
 	if GameManager.game_state != GameManager.GameState.EXPLORE:
 		return
 
 	var npc_data: NpcData = npc.get("data") as NpcData
 	if npc_data == null or npc_data.dialog_scene_id.is_empty():
 		return
 
 	var ds := get_tree().get_first_node_in_group("dialog_system") as DialogSystem
 	if ds == null:
 		return
 
 	ds.open_by_id(npc_data.dialog_scene_id)
