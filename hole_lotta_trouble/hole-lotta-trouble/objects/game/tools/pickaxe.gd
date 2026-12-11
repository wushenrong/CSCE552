extends Tool


@onready var camera: Camera3D = get_parent().get_parent()


@export var player_body: CollisionObject3D
@export var hit_range: float = 5.0


func use(animation_player: AnimationPlayer) -> void:
	$CollisionPolygon3D.set_deferred("disabled", false)

	var screen_center = get_viewport().get_visible_rect().size / 2.0
	var ray_origin = camera.project_ray_origin(screen_center)
	var ray_direction = camera.project_ray_normal(screen_center)
	var ray_end = ray_origin + ray_direction * hit_range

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
			var obstacle = collider.get_parent()

			if obstacle.name.begins_with("StoneObst") or obstacle.name == "SurfaceRock":
				print("Pickaxe: Destroying ", obstacle.name)
				obstacle.queue_free()
			else:
				print("Pickaxe: Hit something that is not a stone: ", obstacle.name)
	else:
		print("Pickaxe: Nothing hit")

	super(animation_player)


func _on_animation_finished(_anim_name: String) -> void:
	$CollisionPolygon3D.set_deferred("disabled", true)
