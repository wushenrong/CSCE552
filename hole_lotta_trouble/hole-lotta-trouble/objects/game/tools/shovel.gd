extends Tool

@onready var camera: Camera3D = get_parent().get_parent()

@export var player_body: CollisionObject3D
@export var dig_range: float = 5.0


func use(animation_player: AnimationPlayer) -> void:
	$CollisionPolygon3D.set_deferred("disabled", false)

	var screen_center = get_viewport().get_visible_rect().size / 2.0
	var ray_origin = camera.project_ray_origin(screen_center)
	var ray_direction = camera.project_ray_normal(screen_center)
	var ray_end = ray_origin + ray_direction * dig_range

	var query = PhysicsRayQueryParameters3D.create(
		ray_origin,
		ray_end
	)

	if player_body != null:
		query.exclude = [player_body.get_rid()]

	var hit = get_world_3d().direct_space_state.intersect_ray(query)

	if not hit.is_empty():
		var collider = hit["collider"]

		if collider is StaticBody3D:
			var terrain = collider.get_parent()

			if terrain is MeshInstance3D and terrain.has_method("dig"):
				terrain.dig(hit["position"], hit["normal"])
			elif collider.name == "ContinuousFillCollision":
				var fill_manager = collider.get_parent()

				if fill_manager != null and fill_manager.has_method("dig"):
					fill_manager.dig(hit["position"], hit["normal"])

	super(animation_player)


# Same check as use(): only terrain meshes with a dig method can be dug
func get_action(target: Dictionary) -> String:
	if target.is_empty() or not target.collider is StaticBody3D:
		return ""

	var terrain = target.collider.get_parent()

	if terrain is MeshInstance3D and terrain.has_method("dig"):
		return "Dig"

	# Dirt the fill nozzle placed can be dug back out
	if target.collider.name == "ContinuousFillCollision" and terrain.has_method("dig"):
		return "Dig"

	return ""


func _on_animation_finished(_anim_name: String) -> void:
	$CollisionPolygon3D.set_deferred("disabled", true)
