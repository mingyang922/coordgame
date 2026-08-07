extends CharacterBody2D

@export var data: NpcData

@onready var movement_system: MovementSystem = get_tree().get_first_node_in_group("movement_system")


func _ready():
	if movement_system:
		movement_system.register_entity(self, &"npc", data)
