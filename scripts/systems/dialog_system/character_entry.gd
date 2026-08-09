extends DialogEntry
class_name CharacterEntry

enum Action { SHOW, HIDE }
enum Slot { LEFT, RIGHT }

@export var action: Action = Action.SHOW
@export var character: DialogCharacterData
@export var slot: Slot = Slot.LEFT
## Optional expression/pose override; falls back to the character default.
@export var portrait_override: Texture2D


func get_portrait() -> Texture2D:
	if portrait_override != null:
		return portrait_override
	if character != null:
		return character.default_portrait
	return null
