extends Tool

const PLACED_LADDER = preload("res://objects/game/tools/placed_ladder.tscn")

# Surfaces flatter than this hold the ladder up, steeper ones are walls to lean on
const FLOOR_MIN_NORMAL_Y = 0.7
const WALL_MAX_NORMAL_Y = 0.3
# How far below a wall hit to look for floor, and the gap kept from the wall
const WALL_FLOOR_SEARCH = 3.0
const WALL_GAP = 0.15
# Placement only stands on the world layer and checks for hazards in the way
const WORLD_MASK = 2
const HAZARD_MASK = 8

# The one ladder the player owns once it is stood up, null while in hand
var _placed: Node3D = null


func use(animation_player: AnimationPlayer) -> void:
	var target: Dictionary = get_parent().get_target()

	if _is_placed_ladder(target):
		_pick_up()
		return

	var spot = _find_spot(target)

	if spot == null:
		return

	# Placing again moves the ladder that is already out
	if _placed == null:
		_placed = PLACED_LADDER.instantiate()
		owner.get_parent().add_child(_placed)

	_placed.global_transform = spot
	$LadderModel.hide()
	_play_sound(spot.origin)


func get_action(target: Dictionary) -> String:
	if _is_placed_ladder(target):
		return "Pick Up"

	if _find_spot(target) == null:
		return ""

	return "Move" if _placed else "Place"


func _pick_up() -> void:
	_play_sound(_placed.global_position)
	_placed.queue_free()
	_placed = null
	$LadderModel.show()


func _is_placed_ladder(target: Dictionary) -> bool:
	return not target.is_empty() and target.collider == _placed and _placed != null


# Where the ladder would stand for this target, or null when it can't go there
func _find_spot(target: Dictionary) -> Variant:
	if target.is_empty() or not target.collider is StaticBody3D:
		return null

	var normal: Vector3 = target.normal
	var spot = null

	if normal.y >= FLOOR_MIN_NORMAL_Y:
		# Standing free, turned to face the player
		var facing: Vector3 = owner.global_position - target.position
		spot = _ladder_transform(target.position, facing)
	elif absf(normal.y) <= WALL_MAX_NORMAL_Y:
		# Leaning on the wall, standing on the floor below the hit
		var out := Vector3(normal.x, 0.0, normal.z).normalized()
		var from: Vector3 = target.position + out * WALL_GAP
		var query := PhysicsRayQueryParameters3D.create(
			from, from + Vector3.DOWN * WALL_FLOOR_SEARCH, WORLD_MASK
		)
		var floor_hit := get_world_3d().direct_space_state.intersect_ray(query)

		if not floor_hit.is_empty() and floor_hit.normal.y >= FLOOR_MIN_NORMAL_Y:
			spot = _ladder_transform(floor_hit.position, out)

	if spot == null or _hits_hazard(spot):
		return null

	return spot


# Upright with its rungs facing the given direction
func _ladder_transform(origin: Vector3, facing: Vector3) -> Transform3D:
	facing.y = 0.0

	if facing.length_squared() < 0.0001:
		facing = Vector3.BACK

	return Transform3D(Basis.looking_at(-facing.normalized()), origin)


# A ladder appearing inside a barrel would shove it hard enough to explode
func _hits_hazard(spot: Transform3D) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = $CollisionShape3D.shape
	query.transform = spot * $CollisionShape3D.transform
	query.collision_mask = HAZARD_MASK

	return not get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _play_sound(at: Vector3) -> void:
	$PlaceSFX.global_position = at
	$PlaceSFX.play()
