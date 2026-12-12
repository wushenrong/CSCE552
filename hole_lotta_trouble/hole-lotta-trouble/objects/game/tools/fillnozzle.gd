extends Tool

signal deposit_requested(origin: Vector3, target: Vector3)

# How long a dirt clump takes to fly from the nozzle to the surface
const FLIGHT_TIME: float = 0.3

@export var camera: Camera3D
@export var player_body: CollisionObject3D
@export var deposit_range: float = 5.0

@onready var nozzle_tip: Marker3D = $NozzleTip


func _ready() -> void:
	name = "Fill Nozzle"


# Same check as use(): any surface in range gets a deposit request
func get_action(target: Dictionary) -> String:
	return "" if target.is_empty() else "Fill"


func use(animation_player: AnimationPlayer) -> void:
	if camera == null:
		push_warning("Fill Nozzle: Camera is not assigned.")
		return

	var screen_center = get_viewport().get_visible_rect().size / 2.0
	var ray_origin = camera.project_ray_origin(screen_center)
	var ray_direction = camera.project_ray_normal(screen_center)
	var ray_end = ray_origin + ray_direction * deposit_range

	var query = PhysicsRayQueryParameters3D.create(
		ray_origin,
		ray_end
	)

	if player_body != null:
		query.exclude = [player_body.get_rid()]

	var hit = get_world_3d().direct_space_state.intersect_ray(query)

	if hit.is_empty():
		push_warning("Fill Nozzle: Nothing was hit by the raycast.")
		return

	var target_position: Vector3 = hit["position"]

	var fill_manager = get_tree().root.find_child(
		"FillManager",
		true,
		false
	)

	if fill_manager == null:
		push_error("Fill Nozzle: FillManager was not found.")
		return

	fill_manager.add_deposit(target_position)

	# Dirt landing where the nozzle points
	$FillSFX.global_position = target_position
	$FillSFX.play()
	_spray_dirt(nozzle_tip.global_position, target_position)


# Clumps fly from the tip in an arc that lands on the target, then puff there
func _spray_dirt(origin: Vector3, target: Vector3) -> void:
	var spray: CPUParticles3D = $SprayParticles
	# Launch speed that cancels gravity over the flight, so the arc ends on target
	var velocity: Vector3 = (target - origin) / FLIGHT_TIME - spray.gravity * FLIGHT_TIME / 2.0
	spray.global_position = origin
	spray.direction = velocity.normalized()
	spray.initial_velocity_min = velocity.length()
	spray.initial_velocity_max = velocity.length()
	spray.lifetime = FLIGHT_TIME
	spray.restart()

	await get_tree().create_timer(FLIGHT_TIME, false).timeout
	$ImpactParticles.global_position = target
	$ImpactParticles.restart()
