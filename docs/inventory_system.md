# InventorySystem

## 职责

`InventoryManager` 只负责物品注册、数量变化、使用消耗品和发布快照。它不持有 UI、玩家、属性或其他业务模块的引用。

相关脚本位于 `scripts/systems/inventory_system/`，组件场景位于 `scenes/components/inventory_manager.tscn`，并挂载在 `game.tscn` 根节点下。

## 数据模型

### ItemData

| 字段 | 说明 |
|---|---|
| `id` | 稳定的物品 ID |
| `display_name` / `description` | 展示资料 |
| `category` / `icon` | 分类与图标 |
| `max_stack` | 最大堆叠数量 |
| `consumable` | 是否可使用并消耗 |
| `use_events` | 使用成功后依次发出的预定义 `GameEventData` |

### InventoryStackData

只读快照条目，包含 `item: ItemData` 与 `amount: int`。订阅者收到快照后自行展示，不需要查找 `InventoryManager`。

## EventBus 契约

请求：

- `inventory_add_requested(item_id, amount)`
- `inventory_remove_requested(item_id, amount)`
- `inventory_use_requested(item_id)`
- `inventory_snapshot_requested`

更新：

- `inventory_changed(item, current_amount, delta)`
- `inventory_snapshot_updated(stacks)`
- `inventory_operation_rejected(item_id, reason)`

使用物品时，库存先扣除一件，再将 `ItemData.use_events` 逐条转发为 `event_triggered(game_event)`。属性、任务、音频等模块只处理自己认识的 `event_name`。

## 边界规则

- UI 只订阅更新并发请求，不持有 InventoryManager。
- DialogSystem 不读取背包；需要增减物品时只触发预定义 GameEventData。
- InventoryManager 不解释 GameEventData 的业务入参。
- 正式物品作为 `.tres` 配置到组件的 `item_catalog`；不提交硬编码占位测试资源。
