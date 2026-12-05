extends CharacterBody3D

signal died
signal health_changed(health: int)
signal tool_changed(tool_name: String)

const MAX_HEALTH = 100
const FALL_DAMAGE_THRESHOLD = -20

@export var speed = 5.0
@export var jump_velocity = 5.0
@export var health = MAX_HEALTH

# TODO: Move this and FOV to settings
var mouse_sensitivity = 0.003

var movement_pause: float = 0.0
var previous_velocity = Vector3.ZERO
var should_regenerate_health = true

@onready var head: Node3D = $Head


func _ready() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	%Hand.tool_changed = tool_changed


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		rotate_y(-event.relative.x * mouse_sensitivity)

		head.rotate_x(-event.relative.y * mouse_sensitivity)

		head.rotation.x = clamp(head.rotation.x, -PI / 2, PI / 2)


func pause_movement(duration: float) -> void:
	movement_pause = maxf(movement_pause, duration)


func _physics_process(delta: float) -> void:
	if movement_pause > 0.0:
		movement_pause -= delta
		velocity = Vector3.ZERO
		move_and_slide()
		return

	# Add the gravity.
	if not is_on_floor():
		velocity += get_gravity() * delta
	elif previous_velocity.y < FALL_DAMAGE_THRESHOLD:
		# TODO: Proportionate Fall Damage
		damage(10)

	# Handle jump.
	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = jump_velocity

	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	var direction := (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()

	if direction:
		velocity.x = direction.x * speed
		velocity.z = direction.z * speed
	else:
		velocity.x = move_toward(velocity.x, 0, speed)
		velocity.z = move_toward(velocity.z, 0, speed)

	previous_velocity = velocity

	move_and_slide()


func respawn(pos: Vector3):
	position = pos
	health = MAX_HEALTH
	health_changed.emit(health)


func damage(hit_points):
	should_regenerate_health = false
	health = clampi(health - hit_points, 0, MAX_HEALTH)
	health_changed.emit(health)

	if health <= 0:
		died.emit()
		return

	$RegenerationWaitTimer.start()


func regenerate_health():
	while should_regenerate_health and health < MAX_HEALTH:
		health += 1
		health_changed.emit(health)
		await get_tree().create_timer(1.0).timeout


func _on_regeneration_wait_timer_timeout() -> void:
	should_regenerate_health = true
	regenerate_health()
