extends Node
class_name InventoryManager

const REASON_INVALID_AMOUNT: StringName = &"invalid_amount"
const REASON_UNKNOWN_ITEM: StringName = &"unknown_item"
const REASON_STACK_LIMIT: StringName = &"stack_limit"
const REASON_INSUFFICIENT_ITEMS: StringName = &"insufficient_items"
const REASON_NOT_CONSUMABLE: StringName = &"not_consumable"

@export var item_catalog: Array[ItemData] = []

var _items_by_id: Dictionary = {}
var _amounts_by_id: Dictionary = {}


func _ready() -> void:
	EventBus.inventory_add_requested.connect(add_item)
	EventBus.inventory_remove_requested.connect(remove_item)
	EventBus.inventory_use_requested.connect(use_item)
	EventBus.inventory_snapshot_requested.connect(publish_snapshot)
	for item in item_catalog:
		register_item(item)


func register_item(item: ItemData) -> bool:
	if item == null or item.id.is_empty():
		push_warning("InventoryManager: 忽略无效物品资料")
		return false
	if _items_by_id.has(item.id) and _items_by_id[item.id] != item:
		push_warning("InventoryManager: 物品 id 重复 %s" % item.id)
		return false
	_items_by_id[item.id] = item
	return true


func add_item(item_id: StringName, amount: int = 1) -> bool:
	if amount <= 0:
		return _reject(item_id, REASON_INVALID_AMOUNT)
	var item := _items_by_id.get(item_id) as ItemData
	if item == null:
		return _reject(item_id, REASON_UNKNOWN_ITEM)
	var current: int = _amounts_by_id.get(item_id, 0)
	if current + amount > item.max_stack:
		return _reject(item_id, REASON_STACK_LIMIT)
	var updated := current + amount
	_amounts_by_id[item_id] = updated
	EventBus.inventory_changed.emit(item, updated, amount)
	return true


func remove_item(item_id: StringName, amount: int = 1) -> bool:
	if amount <= 0:
		return _reject(item_id, REASON_INVALID_AMOUNT)
	var item := _items_by_id.get(item_id) as ItemData
	if item == null:
		return _reject(item_id, REASON_UNKNOWN_ITEM)
	var current: int = _amounts_by_id.get(item_id, 0)
	if current < amount:
		return _reject(item_id, REASON_INSUFFICIENT_ITEMS)
	var updated := current - amount
	if updated == 0:
		_amounts_by_id.erase(item_id)
	else:
		_amounts_by_id[item_id] = updated
	EventBus.inventory_changed.emit(item, updated, -amount)
	return true


func use_item(item_id: StringName) -> bool:
	var item := _items_by_id.get(item_id) as ItemData
	if item == null:
		return _reject(item_id, REASON_UNKNOWN_ITEM)
	if not item.consumable:
		return _reject(item_id, REASON_NOT_CONSUMABLE)
	if not remove_item(item_id, 1):
		return false
	for game_event in item.use_events:
		if game_event == null or game_event.event_name.is_empty():
			push_warning("InventoryManager: 忽略未命名的 GameEventData")
			continue
		EventBus.event_triggered.emit(game_event)
	return true


func get_item_count(item_id: StringName) -> int:
	return _amounts_by_id.get(item_id, 0)


func get_snapshot() -> Array[InventoryStackData]:
	var stacks: Array[InventoryStackData] = []
	var item_ids := _amounts_by_id.keys()
	item_ids.sort()
	for item_id in item_ids:
		var item := _items_by_id.get(item_id) as ItemData
		if item != null:
			stacks.append(InventoryStackData.create(item, _amounts_by_id[item_id]))
	return stacks


func publish_snapshot() -> void:
	EventBus.inventory_snapshot_updated.emit(get_snapshot())


func _reject(item_id: StringName, reason: StringName) -> bool:
	EventBus.inventory_operation_rejected.emit(item_id, reason)
	return false
