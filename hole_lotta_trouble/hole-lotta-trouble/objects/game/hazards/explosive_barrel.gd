extends Hazard

@onready var explosion_radius: Area3D = $ExplosionRadius


func explode():
	$ExplosionSFX.play()

	var in_explosion = explosion_radius.get_overlapping_bodies()

	for node in in_explosion:
		var impulse_direction = (node.position - position).normalized()

		if node is RigidBody3D:
			node.apply_impulse(impulse_direction * 20)

			if node.has_method("set_to_explode"):
				node.set_to_explode()

		if node is CharacterBody3D:
			# TODO: Impulse is not consistent
			node.damage(20)
			node.velocity += impulse_direction * 20

	queue_free()


func set_to_explode():
	await get_tree().create_timer(0.5).timeout
	explode()


func _on_body_entered(body: Node) -> void:
	if body is Tool:
		explode()

	# TODO: Check if body is world and should explode with enough force
