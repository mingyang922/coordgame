# DialogSystem

## 概述

对话采用“指令数组”视觉小说式模型：一个 `DialogScene` 是一段可复用的演出场景，内部按顺序存放 `DialogEntry` 指令。数据全部以 Godot Resource 形式定义，可在 `.tres` 中编辑；运行时由 `DialogSystem` 逐条解释执行，通过 `EventBus` 发出展示信号。

相关脚本位于 `scripts/systems/dialog_system/`。

## 类结构总览

```
DialogScene (Resource)
└── entries: Array[DialogEntry]

DialogCharacterData (Resource)
├── id / display_name
└── default_portrait

DialogEntry (Resource, 基类)
├── SayEntry        说话台词
├── CharacterEntry  显示/隐藏立绘
├── ChoiceEntry     选项分支
│    └── options: Array[DialogOption]
└── JumpEntry       跳转到其他场景
```

## DialogScene

| 字段 | 类型 | 说明 |
|---|---|---|
| `id` | `StringName` | 场景唯一 id，作为 `next_scene_id` 的跳转目标 |
| `entries` | `Array[DialogEntry]` | 按顺序执行的演出指令 |

## DialogEntry（基类）

| 字段 | 类型 | 说明 |
|---|---|---|
| `id` | `StringName` | 指令唯一 id，作为 `next_entry_id` 的跳转目标 |
| `next_entry_id` | `StringName` | 下一条指令 id；留空则按数组顺序继续 |

## 指令子类字段

### SayEntry

| 字段 | 类型 | 说明 |
|---|---|---|
| `speaker` | `DialogCharacterData` | 说话者资料；留空可表示旁白 |
| `text` | `String` | 台词文本 |

### CharacterEntry

| 字段 | 类型 | 默认值 | 说明 |
|---|---|---|---|
| `action` | `CharacterEntry.Action` | `SHOW` | `SHOW` 显示立绘 / `HIDE` 隐藏立绘 |
| `character` | `DialogCharacterData` | - | 角色资料 |
| `slot` | `CharacterEntry.Slot` | `LEFT` | 左侧或右侧立绘槽 |
| `portrait_override` | `Texture2D` | - | 当前表情/姿态；留空使用角色默认头像 |

### ChoiceEntry

| 字段 | 类型 | 说明 |
|---|---|---|
| `options` | `Array[DialogOption]` | 选项列表 |

### JumpEntry

| 字段 | 类型 | 说明 |
|---|---|---|
| `target_scene_id` | `StringName` | 跳转目标场景 id |

## DialogOption

| 字段 | 类型 | 说明 |
|---|---|---|
| `text` | `String` | 按钮显示文本 |
| `game_events` | `Array[GameEventData]` | 选中时按顺序触发的预定义事件 |
| `next_entry_id` | `StringName` | 选中后跳到本场景某条指令 |
| `next_scene_id` | `StringName` | 选中后跳到另一个场景 |

跳转优先级：`next_entry_id` → `next_scene_id` → 结束对话。`game_events` 与跳转互不冲突，可同时配置。

## GameEventData

| 字段 | 类型 | 说明 |
|---|---|---|
| `event_name` | `StringName` | 稳定事件名，由订阅者决定是否处理 |
| `arguments` | `Dictionary` | 具名入参；生产者和 DialogSystem 不解释内容 |

背包、属性、音频等模块订阅 `event_triggered(game_event)`，按 `event_name` 处理自己负责的事件；对话模块不持有这些模块的引用。

## 引用与跳转规则

- 指令在 `.tres` 里作为 `SubResource` 内嵌在 `DialogScene.entries` 中。
- `next_entry_id` / `next_scene_id` 是运行时按 id 查找，不直接引用其他 `.tres`，因此支持循环跳转且不会造成资源循环加载。
- `CharacterEntry.action` 决定立绘显示或隐藏，系统统一发出 `character_requested` 信号。
- 事件只通过 `DialogOption.game_events` 触发，引用共享的 `GameEventData` 资源文件。

## 资源组织

- 角色资料和可复用 `GameEventData` 保存为独立 `.tres`。
- Entry、Option 可作为 `DialogScene` 的 SubResource，保持一段对话自包含。
- `CharacterEntry.slot` 分别配置 `LEFT` / `RIGHT`，两边头像可以同时存在。
- 表情差分使用 `portrait_override`，不需要复制角色资料。
- 正式对话资源放在专用资源目录；不提交硬编码占位测试场景。

## 运行时对应关系

`DialogSystem` 内部状态：`IDLE` → `PLAYING` → `WAITING_LINE` / `WAITING_CHOICE` → `IDLE`。

- `SayEntry` / `ChoiceEntry` 是阻塞指令：发出 `line_requested` / `choice_requested` 后等待 `advance()` / `select_option()`。
- `CharacterEntry`、`JumpEntry` 是非阻塞指令：发出对应信号后立即继续。
- `GameManager` 订阅 `dialog_started` / `dialog_finished`，自行把 `game_state` 切换为 `DIALOG` / `EXPLORE`。

请求信号：`dialog_open_requested`、`dialog_advance_requested`、`dialog_option_selection_requested`、`dialog_close_requested`。

输出信号：`dialog_started`、`line_requested`、`character_requested`、`event_triggered`、`choice_requested`、`option_selected`、`scene_changed`、`dialog_finished`。

## UI 层协调全流程

### 职责划分

- `DialogSystem`：导演，只负责按 `entries` 推进流程并发信号，不感知按钮、打字机、立绘节点。
- `DialogBox`（CanvasLayer）：演员，订阅 EventBus 信号做展示，处理输入后发出请求信号回报“演完了”。
- `GameManager.game_state`：由 `GameManager` 根据 EventBus 信号维护；对话期间为 `DIALOG`，用于后续玩家锁定、暂停移动等流程判断，UI 和 `DialogSystem` 都不需要自己管。

### 连接方式

`DialogBox` 在 `_ready()` 中订阅 EventBus 输出信号，不查找或持有 `DialogSystem`：

```gdscript
func _ready() -> void:
	EventBus.dialog_started.connect(_on_dialog_started)
	EventBus.line_requested.connect(_on_line_requested)
	EventBus.character_requested.connect(_on_character_requested)
	EventBus.choice_requested.connect(_on_choice_requested)
	EventBus.scene_changed.connect(_on_scene_changed)
	EventBus.dialog_finished.connect(_on_dialog_finished)
```

### 信号与 UI 动作

| EventBus 信号 | DialogBox 应该做什么 |
|---|---|
| `dialog_started` | 显示整个 UI，清空上一场状态 |
| `line_requested(speaker, text)` | 设置姓名条、开始打字机；文本完整后显示“点击继续”指示 |
| `character_requested(entry)` | 按 `entry.action` 显示或隐藏 `entry.slot` 槽位立绘，纯动画不回调系统 |
| `choice_requested(options)` | 隐藏推进指示，根据 options 生成按钮，进入选择模式 |
| `option_selected(option, index)` | 可做选中反馈；跳转由 DialogSystem 自己处理 |
| `scene_changed(from, to)` | 清空立绘槽和选择层，准备新场景 |
| `event_triggered(game_event)` | UI 不处理，留给订阅该事件名的业务模块 |
| `dialog_finished` | 隐藏 UI，清空文本、选项、立绘 |

### UI 内部状态机

```
HIDDEN → TYPING → AWAITING_ADVANCE → HIDDEN
				  ↘ CHOICE → HIDDEN
```

关键行为：

- `line_requested` 进入 `TYPING`，打字机期间点击只“补全文本”；完整后进入 `AWAITING_ADVANCE`，点击/空格才发出 `dialog_advance_requested`，防止快速连点跳行。
- `choice_requested` 进入 `CHOICE`：隐藏“点击继续”指示，生成按钮，支持上下键选中 + 回车/点击确认；按钮发出 `dialog_option_selection_requested(index)`，UI 不决定跳转目标。
- `dialog_finished` 回到 `HIDDEN`，清空全部状态。
- `scene_changed` 清场，让新场景从干净状态开始。

### 推进调用

```gdscript
EventBus.dialog_advance_requested.emit()             # 台词看完
EventBus.dialog_option_selection_requested.emit(i)  # 玩家选了第 i 个选项
```

### 建议节点结构

```
DialogBox (CanvasLayer)          # dialog_box.gd，默认 visible = false
├── DialoguePanel (Panel)
│   ├── SpeakerLabel
│   └── TextLabel
├── PortraitLayer (Control)      # 左右两个立绘槽位
│   ├── PortraitSlotLeft
│   └── PortraitSlotRight
├── ChoiceLayer (VBoxContainer)  # 默认隐藏，动态生成按钮
└── AdvanceIndicator             # “▼”闪烁提示
```

### 注意事项

- `event_triggered` 不是 UI 的职责，别在信号里调 `advance()`。
- `CharacterEntry` 是非阻塞指令，UI 做显示/隐藏动画即可，系统已自动走到下一条。
- `DialogBox` 在场景树中只保留一份，否则多个实例都会响应全局信号。
