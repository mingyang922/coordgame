extends Node

signal player_moved(target_grid: Vector2i)
signal enemy_moved(entity: Node, target_grid: Vector2i)

signal player_data_changed(new_data: PlayerData)
