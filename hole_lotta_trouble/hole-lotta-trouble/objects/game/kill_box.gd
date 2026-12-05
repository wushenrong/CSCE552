extends Area3D
# Sits under the map: the player dies and respawns, hazards are removed


func _on_body_entered(body: Node3D) -> void:
	# The player is the only body that takes damage, like the barrel blast checks
	if body.has_method("damage"):
		# A dead player still falls, so only the first entry kills
		if body.health > 0:
			body.damage(body.health)
	elif body is Hazard:
		# Gone for good, so a save afterward treats it like an exploded barrel
		body.queue_free()
