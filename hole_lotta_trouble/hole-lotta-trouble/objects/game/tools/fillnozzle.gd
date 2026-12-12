extends Tool

signal deposit_requested(origin: Vector3, target: Vector3)

@export var camera: Camera3D
@export var player_body: CollisionObject3D
@export var deposit_range: float = 5.0

@onready var nozzle_tip: Marker3D = $NozzleTip


func _ready() -> void:
	name = "Fill Nozzle"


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
