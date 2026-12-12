extends StaticBody3D
# A ladder stood up by the Ladder tool. The player climbs it while inside
# ClimbArea, and walks through it since the player doesn't collide with tools

# Shown by the HUD's target box
var display_name := "Ladder"


# Top of the ladder in world space, where the player can jump off with Space
func get_top_y() -> float:
	var box: BoxShape3D = $CollisionShape3D.shape
	return $CollisionShape3D.global_position.y + box.size.y / 2.0


func _on_climb_area_body_entered(body: Node3D) -> void:
	if body.has_method("enter_ladder"):
		body.enter_ladder(self)


func _on_climb_area_body_exited(body: Node3D) -> void:
	if body.has_method("exit_ladder"):
		body.exit_ladder(self)
