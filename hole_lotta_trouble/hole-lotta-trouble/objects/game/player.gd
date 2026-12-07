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

var previous_velocity = Vector3.ZERO
var should_regenerate_health = true
var movement_pause: float = 0.0


@onready var head: Node3D = $Head
@onready var walk_sfx: AudioStreamPlayer3D = $SFX/Walk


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

	if (velocity.x != 0 or velocity.z != 0) and is_on_floor():
		if not walk_sfx.playing:
			_randomize_pitch(walk_sfx)
			walk_sfx.play()

	previous_velocity = velocity

	move_and_slide()


func respawn(pos: Vector3):
	position = pos
	# Speed from the death (a fall or a blast) would hurt or launch the new life
	velocity = Vector3.ZERO
	previous_velocity = Vector3.ZERO
	health = MAX_HEALTH
	health_changed.emit(health)


func damage(hit_points):
	$SFX/Hurt.play()
	_randomize_pitch($SFX/Hurt, 0.8, 1.2)

	should_regenerate_health = false
	health = clampi(health - hit_points, 0, MAX_HEALTH)
	health_changed.emit(health)

	if health <= 0:
		died.emit()
		return

	$RegenerationWaitTimer.start()


func _randomize_pitch(audio_player: AudioStreamPlayer3D, low: float = 0.7, high: float = 1.5):
	audio_player.pitch_scale = randf_range(low, high)


# Called by GameWorld.save_game, JSON has no Vector3 so the position is an array
func get_save_data(fallback_position: Vector3) -> Dictionary:
	var pos := _save_position(fallback_position)

	return {
		"position": [pos.x, pos.y, pos.z],
		"yaw": rotation.y,
		"pitch": $Head.rotation.x,
		"health": health,
	}


# Called by GameWorld.load_game when Continue was pressed
func load_save_data(data: Dictionary) -> void:
	# Only a hand-edited save has a bad position, the spawn is kept then
	var pos = data.get("position")
	if pos is Array and pos.size() == 3:
		position = Vector3(pos[0], pos[1], pos[2])

	rotation.y = data.get("yaw", rotation.y)
	$Head.rotation.x = data.get("pitch", $Head.rotation.x)

	# No velocity carries over, so loading never deals fall damage
	velocity = Vector3.ZERO
	previous_velocity = Vector3.ZERO
	reset_physics_interpolation()

	# JSON numbers are floats, and a save made on the death screen comes back alive
	health = int(data.get("health", MAX_HEALTH))
	if health <= 0:
		health = MAX_HEALTH
	health_changed.emit(health)

	# Regeneration resumes the same way it does after damage
	if health < MAX_HEALTH:
		$RegenerationWaitTimer.start()


# Saving mid-air would load mid-air with no velocity, skipping fall damage or
# falling forever after leaving the map, so the save stands on the floor below
func _save_position(fallback_position: Vector3) -> Vector3:
	if is_on_floor():
		return position

	var query := PhysicsRayQueryParameters3D.create(
		position, position + Vector3.DOWN * 1000.0, collision_mask, [get_rid()]
	)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)

	if hit.is_empty():
		return fallback_position

	# The capsule's origin is its middle, a small gap keeps it out of the floor
	return hit.position + Vector3.UP * ($CollisionShape3D.shape.height / 2.0 + 0.05)


func regenerate_health():
	while should_regenerate_health and health < MAX_HEALTH:
		health += 1
		health_changed.emit(health)
		await get_tree().create_timer(1.0).timeout


func _on_regeneration_wait_timer_timeout() -> void:
	should_regenerate_health = true
	regenerate_health()


func _on_animation_player_animation_finished(_anim_name: StringName) -> void:
	_randomize_pitch($SFX/Animation)
