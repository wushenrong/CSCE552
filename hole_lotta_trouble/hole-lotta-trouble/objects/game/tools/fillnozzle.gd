extends Tool

@export var camera: Camera3D
@export var player_body: CollisionObject3D
@export var deposit_range: float = 5.0
@export var support_search_distance: float = 100.0

func _ready() -> void:
	name = "Fill Nozzle"


func use(animation_player: AnimationPlayer) -> void:
	if camera == null:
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

	var space_state = get_world_3d().direct_space_state
	var hit = space_state.intersect_ray(query)

	if hit.is_empty():
		return

	var target_position: Vector3 = hit["position"]
	var target_normal: Vector3 = hit["normal"]

	var support_origin = target_position - Vector3.UP * 0.05
	var support_end = target_position + Vector3.DOWN * support_search_distance

	var support_query = PhysicsRayQueryParameters3D.create(
		support_origin,
		support_end
	)

	if player_body != null:
		support_query.exclude = [player_body.get_rid()]

	var support_hit = space_state.intersect_ray(support_query)

	var support_position: Vector3

	if not support_hit.is_empty():
		support_position = support_hit["position"]
	elif target_normal.dot(Vector3.UP) > 0.5:
		support_position = target_position
	else:
		return

	var fill_manager = get_tree().root.find_child("FillManager", true, false)

	if fill_manager == null:
		return

	fill_manager.add_deposit(support_position)
