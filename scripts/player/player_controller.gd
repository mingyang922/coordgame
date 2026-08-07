extends CharacterBody2D


enum MoveState {
	IDLE,
	MOVING,
	BLOCKED
}

@export var move_duration: float = 0.12
@export var hold_initial_delay: float = 0.3
@export var hold_step_interval: float = 0.15

var current_state: MoveState = MoveState.IDLE
var facing_direction: Vector2i = Vector2i.DOWN
var grid_position: Vector2i

var held_direction: Vector2i = Vector2i.ZERO
var step_cooldown: float = 0.0

var buffered_direction: Vector2i = Vector2i.ZERO

@onready var tween: Tween
@onready var movement_system: MovementSystem = get_tree().get_first_node_in_group("movement_system")


func _ready():
	if movement_system:
		grid_position = movement_system.world_to_grid(position)
		movement_system.register_entity(self, &"player")


func _physics_process(delta):
	var just_dir = _get_just_pressed_direction()
	var held_dir = _get_held_direction()

	match current_state:
		MoveState.IDLE:
			_process_idle_input(just_dir, held_dir, delta)
		MoveState.MOVING:
			_process_moving_input(just_dir, held_dir)
		MoveState.BLOCKED:
			pass


func _process_idle_input(just_dir: Vector2i, held_dir: Vector2i, delta: float):
	if just_dir != Vector2i.ZERO:
		facing_direction = just_dir
		_try_move(just_dir)
		step_cooldown = hold_initial_delay
		held_direction = just_dir
	elif held_dir != Vector2i.ZERO:
		if held_dir != held_direction:
			facing_direction = held_dir
			_try_move(held_dir)
			step_cooldown = hold_initial_delay
			held_direction = held_dir
		else:
			step_cooldown -= delta
			if step_cooldown <= 0.0:
				_try_move(held_dir)
				step_cooldown = hold_step_interval
	else:
		held_direction = Vector2i.ZERO
		step_cooldown = 0.0


func _process_moving_input(just_dir: Vector2i, held_dir: Vector2i):
	if just_dir != Vector2i.ZERO:
		facing_direction = just_dir
		buffered_direction = just_dir
	elif held_dir != Vector2i.ZERO:
		if held_dir != held_direction:
			facing_direction = held_dir
			held_direction = held_dir
		buffered_direction = held_dir
	else:
		held_direction = Vector2i.ZERO


func _get_just_pressed_direction() -> Vector2i:
	var dir = Vector2i.ZERO
	if Input.is_action_just_pressed("ui_up"):      dir.y = -1
	elif Input.is_action_just_pressed("ui_down"):  dir.y = 1
	elif Input.is_action_just_pressed("ui_left"):  dir.x = -1
	elif Input.is_action_just_pressed("ui_right"): dir.x = 1
	return dir


func _get_held_direction() -> Vector2i:
	var dir = Vector2i.ZERO
	if Input.is_action_pressed("ui_up"):      dir.y = -1
	elif Input.is_action_pressed("ui_down"):  dir.y = 1
	elif Input.is_action_pressed("ui_left"):  dir.x = -1
	elif Input.is_action_pressed("ui_right"): dir.x = 1
	return dir


func _try_move(direction: Vector2i):
	if current_state != MoveState.IDLE or not movement_system:
		return

	var target_grid = grid_position + direction
	var success = movement_system.request_move(self, direction)
	if success:
		grid_position = target_grid
		_start_move_animation(direction)


func _start_move_animation(direction: Vector2i):
	current_state = MoveState.MOVING
	var target = movement_system.grid_to_world(grid_position)

	if tween and tween.is_running():
		tween.kill()

	tween = create_tween()
	tween.tween_property(self, "position", target, move_duration)
	tween.finished.connect(_on_move_finished)


func _on_move_finished():
	current_state = MoveState.IDLE
	position = movement_system.grid_to_world(grid_position)

	if buffered_direction != Vector2i.ZERO:
		facing_direction = buffered_direction
		buffered_direction = Vector2i.ZERO
		_try_move(facing_direction)
		return

	if held_direction != Vector2i.ZERO:
		facing_direction = held_direction
		_try_move(held_direction)


func set_blocked(blocked: bool):
	if blocked:
		current_state = MoveState.BLOCKED
		buffered_direction = Vector2i.ZERO
		held_direction = Vector2i.ZERO
		step_cooldown = 0.0
	else:
		current_state = MoveState.IDLE
