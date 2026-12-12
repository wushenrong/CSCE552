extends Hazard

const MINIMUM_IMPULSE_SQUARED = 16
# Origin is at the barrel's base, the blast starts from its middle
const CENTER_HEIGHT = 0.75

@onready var explosion_radius: Area3D = $ExplosionRadius

var previous_linear_velocity: Vector3
var previous_angular_velocity: Vector3
var previous_position: Vector3


func _physics_process(_delta: float) -> void:
	previous_linear_velocity = linear_velocity
	previous_angular_velocity = angular_velocity
	previous_position = position


func explode():
	var explosion_sfx = preload("res://objects/game/hazards/explosion_sfx.tscn").instantiate()
	get_tree().root.add_child(explosion_sfx)
	explosion_sfx.play_sfx(position)

	var explosion_vfx = preload("res://objects/game/hazards/explosion_vfx.tscn").instantiate()
	get_tree().root.add_child(explosion_vfx)
	explosion_vfx.play(global_position + Vector3.UP * CENTER_HEIGHT)

	var in_explosion = explosion_radius.get_overlapping_bodies()

	for node in in_explosion:
		var impulse_direction = (node.position - position).normalized()

		if node is RigidBody3D:
			node.apply_impulse(impulse_direction * 20)

			if node.has_method("set_to_explode"):
				node.set_to_explode()

		if node is CharacterBody3D:
			# TODO: Impulse is not accurate
			if node.has_method("damage"):
				node.damage(20)

			node.velocity += impulse_direction * 50

	queue_free()


func set_to_explode():
	await get_tree().create_timer(1.0).timeout
	explode()


func _on_body_entered(body: Node) -> void:
	# https://github.com/godotengine/godot-proposals/issues/487#issuecomment-2926362304
	var state = PhysicsServer3D.body_get_direct_state(get_rid())

	for i in state.get_contact_count():
		var contact_point = state.get_contact_collider_position(i)

		var current_point_velocity = HazardUtilities.get_point_velocity(contact_point, linear_velocity, angular_velocity, position)

		var previous_point_velocity = HazardUtilities.get_point_velocity(contact_point, previous_linear_velocity, previous_angular_velocity, previous_position)

		var impulse = current_point_velocity - previous_point_velocity

		if body is StaticBody3D and impulse.length_squared() > MINIMUM_IMPULSE_SQUARED:
			explode()
			break


func _on_explosion_sfx_finished() -> void:
	queue_free()
