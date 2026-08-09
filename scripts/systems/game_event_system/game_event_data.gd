extends Resource
class_name GameEventData

## Stable event name consumed by EventBus subscribers.
@export var event_name: StringName

## Named input arguments for the event. Event producers do not interpret them.
@export var arguments: Dictionary = {}
