# MovementSystem 文档

## 概述

`MovementSystem` 是网格移动系统的中枢，负责实体注册、格子占用仲裁、世界坐标与网格坐标互转，并在移动成功后通过 `EventBus` 发出信号。它是场景树中的一个普通节点（不是 autoload），通过 `movement_system` 组被玩家和敌人查找。

相关脚本：`scripts/systems/movement_system.gd`。

## 挂载方式

在需要移动系统的场景中添加一个挂载 `movement_system.gd` 的节点即可。例如 `scenes/levels/Level1.tscn`：

```text
Level1 (Node2D)
└── MovementSystem (Node) → movement_system.gd
```

节点挂载后会自动执行：

```gdscript
func _ready():
	add_to_group("movement_system")
```

玩家和敌人通过以下方式找到它：

```gdscript
get_tree().get_first_node_in_group("movement_system")
```

### 节点配置

| 属性 | 类型 | 默认值 | 说明 |
|---|---|---|---|
| `grid_size` | `int` | `16` | 网格边长，须与地图瓦片尺寸一致 |

### 使用前提

- 玩家、敌人和 `MovementSystem` 必须在同一个场景树中。
- 实体初始位置应落在网格对齐坐标上，注册时由 `world_to_grid()` 换算。
- 一个场景通常只挂载一个 `MovementSystem`；多个实例时 `get_first_node_in_group()` 只返回第一个。

## 数据结构

| 字典 | 键 | 值 | 说明 |
|---|---|---|---|
| `entities` | `Node` | `{"kind": StringName, "data": Resource}` | 已注册实体，`kind` 为 `player` / `enemy` / `npc`，`data` 存放对应资源 |
| `occupied_positions` | `Vector2i` | `Node` | 当前占用表，格子坐标 → 实体 |

## 公开 API

| 方法 | 签名 | 说明 |
|---|---|---|
| 注册实体 | `register_entity(entity: Node, kind: StringName = &"entity", data: Resource = null)` | 登记实体并写入当前格子占用，`kind` 取 `player` / `enemy` / `npc` |
| 注销实体 | `unregister_entity(entity: Node)` | 清除占用并移除登记 |
| 移动请求 | `request_move(entity: Node, direction: Vector2i) -> bool` | 仲裁一次移动，成功返回 `true` 并更新占用/发信号 |
| 占用实体查询 | `get_entity_at(grid_pos: Vector2i) -> Node` | 返回目标格上的实体，无占用返回 `null` |
| 实体类型查询 | `get_entity_kind(entity: Node) -> StringName` | 返回实体的 `kind` |
| 格子占用查询 | `is_tile_occupied(grid_pos: Vector2i, exclude: Node) -> bool` | 目标格是否被其他实体占用 |
| 边界检测 | `is_within_bounds(world_pos: Vector2) -> bool` | 当前恒返回 `true`（TODO，待接入真实地图） |
| 世界转网格 | `world_to_grid(world_pos: Vector2) -> Vector2i` | `round(pos / grid_size)` |
| 网格转世界 | `grid_to_world(grid_pos: Vector2i) -> Vector2` | `grid_pos * grid_size` |

## 移动判定流程

`request_move(entity, direction)` 的执行顺序：

1. 实体未注册 → 返回 `false`。
2. 计算当前格 `world_to_grid(position)` 与目标格 `current + direction`。
3. 目标格被其他实体占用（排除自身）时按类型分支：
   - 玩家目标格是 NPC → 发 `EventBus.npc_interacted(npc, target_grid)`，返回 `false`。
   - 玩家/敌人目标格是对方 → 发 `EventBus.enemy_encountered(enemy, target_grid)`，返回 `false`。
   - 其他占用冲突 → 返回 `false`。
4. 目标超出边界 → 返回 `false`。
5. 更新 `occupied_positions`：清除当前格，写入目标格。
6. 发信号：玩家发 `EventBus.player_moved(target_grid)`，敌人发 `EventBus.enemy_moved(entity, target_grid)`。
7. 检查玩家上/下/左/右四邻格，发现 enemy 时发一次 `EventBus.enemy_encountered(enemy, enemy_grid)`。
8. 返回 `true`，由实体自己播放移动动画。

注意：移动失败不会修改占用表，实体原地等待下一次请求。

## 与 PlayerController 协作

`PlayerController`（`scripts/player/player_controller.gd`）负责键盘输入、移动动画和状态切换，移动判定全部交给 `MovementSystem`。

### 注册

`_ready()` 中把自己注册为玩家实体：

```gdscript
grid_position = movement_system.world_to_grid(position)
movement_system.register_entity(self, &"player")
```

### 状态机

```
IDLE ──(输入 + request_move 成功)──> MOVING ──(Tween 完成)──> IDLE
  │                                    │
  └────────── set_blocked(true) ───────┘
                   │
                   ▼
                BLOCKED ── set_blocked(false) ──> IDLE
```

### 调用时序

```
PlayerController 输入
  → _try_move(direction)
  → MovementSystem.request_move(self, direction)
     ├── 失败 → 保持 IDLE，等待下次输入
     └── 成功 → grid_position 更新
              → Tween 移动到 grid_to_world(grid_position)
              → finished → 回到 IDLE
              → 消费 buffered_direction / held_direction
```

`set_blocked(true)` 会清空缓冲方向和冷却并进入 `BLOCKED`；`set_blocked(false)` 恢复 `IDLE`，供对话、战斗等外部流程锁定/解锁玩家。

## 与 EnemyPatrol 协作

`EnemyPatrol`（`scripts/enemies/enemy_patrol.gd`）通过途经点自动巡逻，同样由 `MovementSystem` 仲裁每格移动。

### 注册

`_ready()` 中注册为非玩家实体：

```gdscript
grid_position = movement_system.world_to_grid(position)
movement_system.register_entity(self, &"enemy", enemy_data)
```

### 巡逻逻辑

```
IDLE ──(move_timer >= move_interval)──> 计算到下一途经点的方向
  │                                        │
  │                                        ▼
  │                           距离 > 1 格 → 拆成逐格移动
  │                                        │
  │                                        ▼
  │                            MovementSystem.request_move
  │                              ├── 失败 → 回到 IDLE，下轮重试
  │                              └── 成功 → Tween 移动 → IDLE
  │                                        │
  └──────────────────────到达途经点 → path_index 循环前进
```

关键行为：

- `waypoints` 是网格坐标数组；到达最后一个途经点后通过 `wrap()` 回到数组头部。
- 距离超过 1 格时按 `sign()` 拆解为单步移动，不会跨格瞬移。
- 失败（目标被占用等）时本次不移动，下个 `move_interval` 自动重试。

## 信号

由 `MovementSystem` 在移动判定或移动成功后通过 `EventBus` 发出：

| 信号 | 参数 | 触发条件 |
|---|---|---|
| `player_moved` | `target_grid: Vector2i` | 玩家实体移动成功 |
| `enemy_moved` | `enemy: Node, target_grid: Vector2i` | 非玩家实体移动成功 |
| `npc_interacted` | `npc: Node, target_grid: Vector2i` | 玩家尝试进入 NPC 所在格 |
| `enemy_encountered` | `enemy: Node, target_grid: Vector2i` | 玩家与 enemy 四方向相邻，或玩家/敌人尝试走进对方格 |

订阅示例：

```gdscript
func _ready():
	EventBus.player_moved.connect(_on_player_moved)
	EventBus.enemy_moved.connect(_on_enemy_moved)

func _on_player_moved(target_grid: Vector2i):
	print("玩家移动到 ", target_grid)

func _on_enemy_moved(entity: Node, target_grid: Vector2i):
	print(entity.name, " 移动到 ", target_grid)
```

## 注意事项

- `is_within_bounds()` 目前是 TODO，恒返回 `true`，接入真实地图前移动不会被边界挡住。
- 实体位置应始终对齐网格；动画结束时会用 `grid_to_world(grid_position)` 做吸附校正。
- `register_entity()` 以实体当前 `position` 换算格子，重复注册会覆盖原占用；`unregister_entity()` 以当前 `position` 清除占用。
- `request_move()` 成功即更新占用表，实体再自行播放动画；动画期间 `occupied_positions` 已指向目标格，因此同一格不会被其他实体再占。
