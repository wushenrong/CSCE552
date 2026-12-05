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

	if !hit.is_empty():
		print("Shovel: Hit something")

		var collider = hit["collider"]
		print("Shovel: Collider name: ", collider.name)
		print("Shovel: Collider type: ", collider.get_class())

		if collider is StaticBody3D:
			var terrain = collider.get_parent()

			print("Shovel: Parent name: ", terrain.name)
			print("Shovel: Parent type: ", terrain.get_class())
			print("Shovel: Parent path: ", terrain.get_path())
			print("Shovel: Has dig method: ", terrain.has_method("dig"))

			if terrain is MeshInstance3D and terrain.has_method("dig"):
				print("Shovel: Digging at position: ", hit["position"])
				terrain.dig(hit["position"], hit["normal"])
			else:
				print("Shovel: Parent is not a diggable terrain mesh")
		else:
			print("Shovel: Collider is not a StaticBody3D")

	else:
		print("Shovel: Nothing hit")

	super(animation_player)


func _on_animation_finished(_anim_name: String) -> void:
	$CollisionPolygon3D.set_deferred("disabled", true)
