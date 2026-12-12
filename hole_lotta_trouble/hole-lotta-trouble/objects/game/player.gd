extends CharacterBody3D

signal died
signal health_changed(health: int)
signal tool_changed(tool_name: String)

const MAX_HEALTH = 100
# Falls up to SAFE_FALL_HEIGHT meters are free, each meter past it costs
# FALL_DAMAGE_PER_METER, so about 18 m is deadly from full health
const SAFE_FALL_HEIGHT = 4.0
const FALL_DAMAGE_PER_METER = 7.0
# On a ladder forward climbs and back goes down, sideways movement is slowed
# so walking forward doesn't carry the player off the ladder
const LADDER_CLIMB_SPEED = 3.0
const LADDER_MOVE_SCALE = 0.3
# Feet this close to the ladder's top can jump off it with Space
const LADDER_TOP_REACH = 0.6
# After jumping off, ladders are ignored this long so the jump isn't caught
const LADDER_RELEASE_TIME = 0.4
# Gap kept between the capsule's bottom and the floor when placed on it
const FLOOR_GAP = 0.05

@export var speed = 5.0
@export var jump_velocity = 5.0
@export var health = MAX_HEALTH

# TODO: Move this and FOV to settings
var mouse_sensitivity = 0.003

# Ladder climb areas the player is inside, counted by enter/exit_ladder
var ladder_count := 0
# Placed ladders the player is on, for finding the top to jump off from
var ladders: Array[Node3D] = []
var ladder_release: float = 0.0
# Highest point since leaving the floor, so a fall is measured from its top
var fall_peak_y: float = 0.0
var should_regenerate_health = true
var movement_pause: float = 0.0


@onready var head: Node3D = $Head
@onready var walk_sfx: AudioStreamPlayer3D = $SFX/Walk


func _ready() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	fall_peak_y = position.y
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

	# The death screen leaves the game running, so a dead player only falls
	var alive: bool = health > 0

	var input_dir := Vector2.ZERO
	if alive:
		input_dir = Input.get_vector("move_left", "move_right", "move_forward", "move_backward")

	ladder_release = maxf(ladder_release - delta, 0.0)
	var on_ladder := alive and ladder_count > 0 and ladder_release == 0.0
	var holding_jump := alive and Input.is_action_pressed("jump")

	# Add the gravity.
	if on_ladder and holding_jump and _at_ladder_top():
		# Space at the top jumps off, so holding it climbs up and over in one go
		velocity.y = jump_velocity
		ladder_release = LADDER_RELEASE_TIME
		on_ladder = false
	elif on_ladder:
		# No gravity on a ladder, so letting go of the keys holds on. Holding on
		# counts as standing, so climbing down never adds up to a fall.
		# Holding Space climbs up the same as forward
		var climb: float = 1.0 if holding_jump else -input_dir.y
		velocity.y = climb * LADDER_CLIMB_SPEED
		fall_peak_y = position.y
	elif not is_on_floor():
		velocity += get_gravity() * delta
		fall_peak_y = maxf(fall_peak_y, position.y)
	else:
		_land(fall_peak_y - position.y)
		fall_peak_y = position.y

	# Handle jump.
	if alive and Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = jump_velocity

	var direction := (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()

	var move_speed: float = speed * (LADDER_MOVE_SCALE if on_ladder else 1.0)

	if direction:
		velocity.x = direction.x * move_speed
		velocity.z = direction.z * move_speed
	else:
		velocity.x = move_toward(velocity.x, 0, speed)
		velocity.z = move_toward(velocity.z, 0, speed)

	if (velocity.x != 0 or velocity.z != 0) and is_on_floor():
		if not walk_sfx.playing:
			_randomize_pitch(walk_sfx)
			walk_sfx.play()


	move_and_slide()


func respawn(pos: Vector3):
	reset_position(pos)
	health = MAX_HEALTH
	health_changed.emit(health)


func enter_ladder(ladder: Node3D = null) -> void:
	ladder_count += 1
	if ladder != null and not ladders.has(ladder):
		ladders.append(ladder)


func exit_ladder(ladder: Node3D = null) -> void:
	# Never below zero, even if a ladder is picked up while being climbed
	ladder_count = maxi(ladder_count - 1, 0)
	ladders.erase(ladder)


# Feet near the top of any ladder the player is on
func _at_ladder_top() -> bool:
	var feet_y: float = position.y - $CollisionShape3D.shape.height / 2.0

	for ladder in ladders:
		if is_instance_valid(ladder) and feet_y >= ladder.get_top_y() - LADDER_TOP_REACH:
			return true

	return false


# Moves the player without healing, used by respawns and the R key that gets
# a stuck player out of a soft lock
func reset_position(pos: Vector3) -> void:
	position = pos
	# Speed from the death (a fall or a blast) would hurt or launch the new life
	velocity = Vector3.ZERO
	fall_peak_y = pos.y
	reset_physics_interpolation()


# Damage grows with the height fallen, short drops and jumps are free
func _land(fall_height: float) -> void:
	var extra_height: float = fall_height - SAFE_FALL_HEIGHT
	if extra_height > 0.0:
		damage(roundi(extra_height * FALL_DAMAGE_PER_METER))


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
	fall_peak_y = position.y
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

	return get_ground_position(position, fallback_position)


# Where the player would stand on the floor below `from`, used for saves and
# spawns. Returns `fallback` when there is no floor below
func get_ground_position(from: Vector3, fallback: Vector3) -> Vector3:
	var query := PhysicsRayQueryParameters3D.create(
		from, from + Vector3.DOWN * 1000.0, collision_mask, [get_rid()]
	)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)

	if hit.is_empty():
		return fallback

	# The capsule's origin is its middle, a small gap keeps it out of the floor
	return hit.position + Vector3.UP * ($CollisionShape3D.shape.height / 2.0 + FLOOR_GAP)


func regenerate_health():
	while should_regenerate_health and health < MAX_HEALTH:
		health += 1
		health_changed.emit(health)
		# Not processed while paused, so health doesn't regenerate in the pause menu
		await get_tree().create_timer(1.0, false).timeout


func _on_regeneration_wait_timer_timeout() -> void:
	should_regenerate_health = true
	regenerate_health()


func _on_animation_player_animation_finished(_anim_name: StringName) -> void:
	_randomize_pitch($SFX/Animation)
