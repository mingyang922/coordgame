extends DialogEntry
class_name CharacterEntry

enum Action { SHOW, HIDE }

@export var action: Action = Action.SHOW
@export var character: StringName
@export var slot: int = 0
