extends Node
class_name MovementSystem

const ADJACENT_DIRECTIONS: Array[Vector2i] = [
	Vector2i.UP,
	Vector2i.DOWN,
	Vector2i.LEFT,
	Vector2i.RIGHT,
]

const KIND_PLAYER: StringName = &"player"
const KIND_ENEMY: StringName = &"enemy"
const KIND_NPC: StringName = &"npc"


@export var grid_size: int = 16

var entities: Dictionary = {}       # entity -> {"kind": StringName, "data": Resource}
var occupied_positions: Dictionary = {}  # Vector2i -> entity

var _player: Node
var _player_grid: Vector2i


func _ready():
	add_to_group("movement_system")


func register_entity(entity: Node, kind: StringName = &"entity", data: Resource = null):
	entities[entity] = {"kind": kind, "data": data}
	var grid_pos = world_to_grid(entity.position)
	occupied_positions[grid_pos] = entity
	if kind == KIND_PLAYER:
		_player = entity
		_player_grid = grid_pos


func unregister_entity(entity: Node):
	var grid_pos = world_to_grid(entity.position)
	occupied_positions.erase(grid_pos)
	entities.erase(entity)
	if entity == _player:
		_player = null
		_player_grid = Vector2i.ZERO


func request_move(entity: Node, direction: Vector2i) -> bool:
	if not entities.has(entity):
		return false
	
	var current_grid = world_to_grid(entity.position)
	var target_grid = current_grid + direction
	var target_world = grid_to_world(target_grid)
	var blocker = get_entity_at(target_grid)
	
	# collision detection with interaction branches
	if blocker != null and blocker != entity:
		var entity_kind: StringName = get_entity_kind(entity)
		var blocker_kind: StringName = get_entity_kind(blocker)
		if entity_kind == KIND_PLAYER and blocker_kind == KIND_NPC:
			EventBus.npc_interacted.emit(blocker, target_grid)
			return false
		if (entity_kind == KIND_PLAYER and blocker_kind == KIND_ENEMY) \
				or (entity_kind == KIND_ENEMY and blocker_kind == KIND_PLAYER):
			var enemy: Node = blocker if blocker_kind == KIND_ENEMY else entity
			EventBus.enemy_encountered.emit(enemy, world_to_grid(enemy.position))
			return false
		return false
	
	# edge detection
	if not is_within_bounds(target_world):
		return false
	
	# update occupied grid table
	occupied_positions.erase(current_grid)
	occupied_positions[target_grid] = entity
	if entity == _player:
		_player_grid = target_grid
	
	# notify if moved successfully
	if get_entity_kind(entity) == KIND_PLAYER:
		EventBus.player_moved.emit(target_grid)
	else:
		EventBus.enemy_moved.emit(entity, target_grid)
	
	_check_player_enemy_adjacency()
	return true


func get_entity_at(grid_pos: Vector2i) -> Node:
	return occupied_positions.get(grid_pos) as Node


func get_entity_kind(entity: Node) -> StringName:
	if not entities.has(entity):
		return &""
	return entities[entity]["kind"]


func is_tile_occupied(grid_pos: Vector2i, exclude: Node) -> bool:
	return occupied_positions.has(grid_pos) and occupied_positions[grid_pos] != exclude


func _check_player_enemy_adjacency() -> void:
	if _player == null or not entities.has(_player):
		return
	var player_grid := _player_grid
	for direction in ADJACENT_DIRECTIONS:
		var neighbor_grid := player_grid + direction
		var neighbor: Node = occupied_positions.get(neighbor_grid) as Node
		if neighbor != null and get_entity_kind(neighbor) == KIND_ENEMY:
			EventBus.enemy_encountered.emit(neighbor, neighbor_grid)
			return


func is_within_bounds(world_pos: Vector2) -> bool:
	# TODO: should be implemented with a real map
	return true


func world_to_grid(world_pos: Vector2) -> Vector2i:
	return Vector2i(round(world_pos.x / grid_size), round(world_pos.y / grid_size))


func grid_to_world(grid_pos: Vector2i) -> Vector2:
	return Vector2(grid_pos.x * grid_size, grid_pos.y * grid_size)
