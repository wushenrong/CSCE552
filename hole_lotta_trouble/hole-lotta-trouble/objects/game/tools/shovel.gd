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

	if hit.is_empty():
		print("Shovel: Nothing hit")
	elif hit["collider"].is_in_group("diggable_terrain"):
		print("Shovel hit diggable terrain: ", hit["position"])
		if player_body is CharacterBody3D:
			player_body.pause_movement(0.05)
			print("Player movement paused for 0.05 seconds")

		var terrain = get_tree().get_first_node_in_group("diggable_terrain")

		if terrain is MeshInstance3D:
			terrain.dig(hit["position"], hit["normal"])
		else:
			print("Shovel: Could not find terrain MeshInstance3D")
	else:
		print("Shovel hit object: ", hit["collider"].name)

	super(animation_player)


func _on_animation_finished(_anim_name: String) -> void:
	$CollisionPolygon3D.set_deferred("disabled", true)
