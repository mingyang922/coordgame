extends Node
class_name DialogSystem

enum DialogState { IDLE, PLAYING, WAITING_LINE, WAITING_CHOICE }

@export var scenes: Array[DialogScene] = []

var _scenes_by_id: Dictionary = {}
var _state: DialogState = DialogState.IDLE
var _current_scene: DialogScene
var _current_index: int = 0


func _ready() -> void:
	add_to_group("dialog_system")
	EventBus.dialog_open_requested.connect(open_by_id)
	EventBus.dialog_advance_requested.connect(advance)
	EventBus.dialog_option_selection_requested.connect(select_option)
	EventBus.dialog_close_requested.connect(close)
	for scene in scenes:
		register_scene(scene)


func register_scene(scene: DialogScene) -> void:
	if scene == null or scene.id.is_empty():
		push_warning("DialogSystem: 忽略无效场景")
		return
	if _scenes_by_id.has(scene.id) and _scenes_by_id[scene.id] != scene:
		push_warning("DialogSystem: 场景 id 重复 %s" % scene.id)
		return
	_scenes_by_id[scene.id] = scene


func unregister_scene(id: StringName) -> void:
	_scenes_by_id.erase(id)


func open_by_id(id: StringName) -> void:
	if _scenes_by_id.has(id):
		open(_scenes_by_id[id])
	else:
		push_warning("DialogSystem: 找不到场景 %s" % id)


func open(scene: DialogScene) -> void:
	if scene == null:
		push_warning("DialogSystem: 不能打开空场景")
		return
	if _state != DialogState.IDLE:
		push_warning("DialogSystem: 对话正在进行中，无法打开新场景")
		return
	register_scene(scene)
	_current_scene = scene
	_current_index = 0
	_state = DialogState.PLAYING
	EventBus.dialog_started.emit(scene)
	_process_current_entry()


func advance() -> void:
	if _state != DialogState.WAITING_LINE:
		return
	_state = DialogState.PLAYING
	_advance_to_next(_current_scene.entries[_current_index])


func select_option(index: int) -> void:
	if _state != DialogState.WAITING_CHOICE:
		return
	var choice := _current_scene.entries[_current_index] as ChoiceEntry
	if choice == null or index < 0 or index >= choice.options.size():
		push_warning("DialogSystem: 非法选项索引 %d" % index)
		return
	var option := choice.options[index]
	if option == null:
		push_warning("DialogSystem: 选项资源为空")
		return
	EventBus.option_selected.emit(option, index)
	for game_event in option.game_events:
		if game_event == null or game_event.event_name.is_empty():
			push_warning("DialogSystem: 忽略未命名的 GameEventData")
			continue
		EventBus.event_triggered.emit(game_event)
	if not option.next_entry_id.is_empty():
		_jump_to_entry(option.next_entry_id)
	elif not option.next_scene_id.is_empty():
		_switch_to_scene(_scenes_by_id.get(option.next_scene_id) as DialogScene)
	else:
		_finish()


func close() -> void:
	if _state != DialogState.IDLE:
		_finish()


func is_playing() -> bool:
	return _state != DialogState.IDLE


func _process_current_entry() -> void:
	if _state == DialogState.IDLE or _current_scene == null:
		return
	if _current_index >= _current_scene.entries.size():
		_finish()
		return

	var entry := _current_scene.entries[_current_index]
	if entry == null:
		push_warning("DialogSystem: 忽略空指令")
		_current_index += 1
		_process_current_entry()
		return
	match entry:
		SayEntry:
			_state = DialogState.WAITING_LINE
			EventBus.line_requested.emit(entry.speaker, entry.text)
		ChoiceEntry:
			if entry.options.is_empty():
				push_warning("DialogSystem: 选项指令不能为空")
				_finish()
				return
			_state = DialogState.WAITING_CHOICE
			EventBus.choice_requested.emit(entry.options)
		CharacterEntry:
			EventBus.character_requested.emit(entry)
			_advance_to_next(entry)
		JumpEntry:
			_switch_to_scene(_scenes_by_id.get(entry.target_scene_id) as DialogScene)
		_:
			_advance_to_next(entry)


func _advance_to_next(entry: DialogEntry) -> void:
	var next_index: int = -1
	if not entry.next_entry_id.is_empty():
		next_index = _find_entry_index(entry.next_entry_id)
		if next_index == -1:
			push_warning("DialogSystem: 找不到指令 id %s" % entry.next_entry_id)
			_finish()
			return
	else:
		next_index = _current_index + 1

	if next_index >= _current_scene.entries.size():
		_finish()
		return

	_current_index = next_index
	_process_current_entry()


func _jump_to_entry(entry_id: StringName) -> void:
	var next_index := _find_entry_index(entry_id)
	if next_index == -1:
		push_warning("DialogSystem: 找不到指令 id %s" % entry_id)
		_finish()
		return
	_state = DialogState.PLAYING
	_current_index = next_index
	_process_current_entry()


func _switch_to_scene(scene: DialogScene) -> void:
	if scene == null:
		push_warning("DialogSystem: 找不到目标场景")
		_finish()
		return
	var previous := _current_scene
	_current_scene = scene
	_current_index = 0
	_state = DialogState.PLAYING
	EventBus.scene_changed.emit(previous, scene)
	_process_current_entry()


func _find_entry_index(entry_id: StringName) -> int:
	for i in _current_scene.entries.size():
		if _current_scene.entries[i].id == entry_id:
			return i
	return -1


func _finish() -> void:
	var finished := _current_scene
	_current_scene = null
	_current_index = 0
	_state = DialogState.IDLE
	EventBus.dialog_finished.emit(finished)
