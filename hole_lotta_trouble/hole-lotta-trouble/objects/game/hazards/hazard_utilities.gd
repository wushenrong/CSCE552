class_name HazardUtilities

static func get_point_velocity(
	point: Vector3,
	linear_velocity: Vector3,
	angular_velocity: Vector3,
	relative_body_position: Vector3
) -> Vector3:
	return linear_velocity + angular_velocity.cross(point - relative_body_position)
