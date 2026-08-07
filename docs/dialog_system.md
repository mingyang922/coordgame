# DialogSystem

## 概述

对话采用“指令数组”视觉小说式模型：一个 `DialogScene` 是一段可复用的演出场景，内部按顺序存放 `DialogEntry` 指令。数据全部以 Godot Resource 形式定义，可在 `.tres` 中编辑；运行时由 `DialogSystem` 逐条解释执行，通过 `EventBus` 发出展示信号。

相关脚本位于 `scripts/systems/dialog_system/`。

## 类结构总览

```
DialogScene (Resource)
└── entries: Array[DialogEntry]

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
| `speaker` | `StringName` | 说话者标识 |
| `text` | `String` | 台词文本 |

### CharacterEntry

| 字段 | 类型 | 默认值 | 说明 |
|---|---|---|---|
| `action` | `CharacterEntry.Action` | `SHOW` | `SHOW` 显示立绘 / `HIDE` 隐藏立绘 |
| `character` | `StringName` | - | 角色标识 |
| `slot` | `int` | `0` | 立绘槽位（0 左 / 1 右） |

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
| `event` | `GameEventData` | 选中时触发的事件；当前仅发出 `event_triggered` 信号 |
| `next_entry_id` | `StringName` | 选中后跳到本场景某条指令 |
| `next_scene_id` | `StringName` | 选中后跳到另一个场景 |

跳转优先级：`next_entry_id` → `next_scene_id` → 结束对话。`event` 与跳转互不冲突，可同时配置。

## 引用与跳转规则

- 指令在 `.tres` 里作为 `SubResource` 内嵌在 `DialogScene.entries` 中。
- `next_entry_id` / `next_scene_id` 是运行时按 id 查找，不直接引用其他 `.tres`，因此支持循环跳转且不会造成资源循环加载。
- `CharacterEntry.action` 决定立绘显示或隐藏，系统统一发出 `character_requested` 信号。
- 事件只通过 `DialogOption.event` 触发，引用共享的 `GameEventData` 资源文件。

## 序列化示例

```text
[gd_resource type="Resource" script_class="DialogScene" format=3]

[ext_resource type="Script" path="res://scripts/systems/dialog_system/dialog_scene.gd" id="1"]
[ext_resource type="Script" path="res://scripts/systems/dialog_system/say_entry.gd" id="2"]
[ext_resource type="Script" path="res://scripts/systems/dialog_system/character_entry.gd" id="3"]
[ext_resource type="Script" path="res://scripts/systems/dialog_system/choice_entry.gd" id="4"]
[ext_resource type="Script" path="res://scripts/systems/dialog_system/dialog_option.gd" id="5"]

[sub_resource type="Resource" id="show_1"]
script = ExtResource("3")
action = 0
character = &"npc_a"
slot = 0

[sub_resource type="Resource" id="say_1"]
script = ExtResource("2")
id = &"intro"
speaker = &"npc_a"
text = "你好。"

[sub_resource type="Resource" id="opt_1"]
script = ExtResource("5")
text = "继续"
next_entry_id = &"ending"

[sub_resource type="Resource" id="choice_1"]
script = ExtResource("4")
id = &"choice"
options = Array[DialogOption]([SubResource("opt_1")])

[resource]
script = ExtResource("1")
id = &"scene_a"
entries = Array[DialogEntry]([SubResource("show_1"), SubResource("say_1"), SubResource("choice_1")])
```

## 运行时对应关系

`DialogSystem` 内部状态：`IDLE` → `PLAYING` → `WAITING_LINE` / `WAITING_CHOICE` → `IDLE`。

- `SayEntry` / `ChoiceEntry` 是阻塞指令：发出 `line_requested` / `choice_requested` 后等待 `advance()` / `select_option()`。
- `CharacterEntry`、`JumpEntry` 是非阻塞指令：发出对应信号后立即继续。
- `GameManager` 订阅 `dialog_started` / `dialog_finished`，自行把 `game_state` 切换为 `DIALOG` / `EXPLORE`。

EventBus 信号：`dialog_started`、`line_requested`、`character_requested`、`event_triggered`、`choice_requested`、`option_selected`、`scene_changed`、`dialog_finished`。

## UI 层协调全流程

### 职责划分

- `DialogSystem`：导演，只负责按 `entries` 推进流程并发信号，不感知按钮、打字机、立绘节点。
- `DialogBox`（CanvasLayer）：演员，订阅 EventBus 信号做展示，处理输入后通过 `advance()` / `select_option()` 回报“演完了”。
- `GameManager.game_state`：由 `GameManager` 根据 EventBus 信号维护；对话期间为 `DIALOG`，用于后续玩家锁定、暂停移动等流程判断，UI 和 `DialogSystem` 都不需要自己管。

### 连接方式

`DialogBox` 在 `_ready()` 中订阅 EventBus 信号，并随时通过组查找 `DialogSystem`：

```gdscript
func _ready() -> void:
	EventBus.dialog_started.connect(_on_dialog_started)
	EventBus.line_requested.connect(_on_line_requested)
	EventBus.character_requested.connect(_on_character_requested)
	EventBus.choice_requested.connect(_on_choice_requested)
	EventBus.scene_changed.connect(_on_scene_changed)
	EventBus.dialog_finished.connect(_on_dialog_finished)

func _dialog_system() -> DialogSystem:
	return get_tree().get_first_node_in_group("dialog_system")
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
| `event_triggered(event)` | UI 不处理，留给后续 GameEvent/HUD 系统 |
| `dialog_finished` | 隐藏 UI，清空文本、选项、立绘 |

### UI 内部状态机

```
HIDDEN → TYPING → AWAITING_ADVANCE → HIDDEN
				  ↘ CHOICE → HIDDEN
```

关键行为：

- `line_requested` 进入 `TYPING`，打字机期间点击只“补全文本”，不调 `advance()`；完整后进入 `AWAITING_ADVANCE`，点击/空格才调 `DialogSystem.advance()`，防止快速连点跳行。
- `choice_requested` 进入 `CHOICE`：隐藏“点击继续”指示，生成按钮，支持上下键选中 + 回车/点击确认；按钮回调 `DialogSystem.select_option(index)`，UI 不决定跳转目标。
- `dialog_finished` 回到 `HIDDEN`，清空全部状态。
- `scene_changed` 清场，让新场景从干净状态开始。

### 推进调用

```gdscript
_dialog_system().advance()            # 台词看完
_dialog_system().select_option(i)     # 玩家选了第 i 个选项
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
