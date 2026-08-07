extends Node

enum GameState { EXPLORE, BATTLE, DIALOG }

var game_state: GameState = GameState.EXPLORE


func _ready() -> void:
	EventBus.dialog_started.connect(_on_dialog_started)
	EventBus.dialog_finished.connect(_on_dialog_finished)


func _on_dialog_started(_scene: DialogScene) -> void:
	game_state = GameState.DIALOG


func _on_dialog_finished(_scene: DialogScene) -> void:
	game_state = GameState.EXPLORE
