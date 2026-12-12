extends MeshInstance3D


@export var scoop_radius: float = 0.6
@export var scoop_depth: float = 0.3

# Every scoop as world position and normal, in order. Digging always starts from
# the imported mesh, so a save replays these to get the same shape back
var dig_history: Array = []


func _ready() -> void:
	if mesh is ArrayMesh:
		mesh = mesh.duplicate(true)

	update_collision()


func update_collision() -> void:
	var collision_shape = get_node_or_null("StaticBody3D/CollisionShape3D")

	if collision_shape == null:
		print("Terrain: Could not find CollisionShape3D at ", get_path())
		return

	if mesh == null:
		print("Terrain: Mesh is missing")
		return

	collision_shape.shape = mesh.create_trimesh_shape()

	if collision_shape.shape == null:
		print("Terrain: Failed to create collision shape")
	else:
		print("Terrain: Collision generated successfully")


func dig(world_position: Vector3, world_normal: Vector3) -> void:
	if not mesh is ArrayMesh:
		print("Terrain: Mesh is not an ArrayMesh")
		return

	var collision_shape = get_node_or_null("StaticBody3D/CollisionShape3D")

	if collision_shape == null:
		print("Terrain: Could not find CollisionShape3D at ", get_path())
		return

	_scoop(world_position, world_normal)
	dig_history.append([world_position, world_normal])
	update_collision()

	print("Terrain: Scoop created at ", world_position)


# Pushes the vertices around the hit inward. Collision is left to the caller,
# so a save can replay many scoops and build it once
func _scoop(world_position: Vector3, world_normal: Vector3) -> void:
	var local_position = to_local(world_position)
	var local_normal = global_transform.basis.inverse() * world_normal
	local_normal = local_normal.normalized()

	var source_mesh: ArrayMesh = mesh
	var updated_mesh = ArrayMesh.new()

	for surface_index in range(source_mesh.get_surface_count()):
		var arrays = source_mesh.surface_get_arrays(surface_index)
		var vertices = arrays[Mesh.ARRAY_VERTEX]

		for i in range(vertices.size()):
			var offset = vertices[i] - local_position
			var tangent_offset = offset - local_normal * offset.dot(local_normal)
			var distance = tangent_offset.length()

			if distance < scoop_radius:
				var influence = 1.0 - distance / scoop_radius
				var displacement = scoop_depth * influence * influence
				vertices[i] -= local_normal * displacement

		arrays[Mesh.ARRAY_VERTEX] = vertices

		updated_mesh.add_surface_from_arrays(
			source_mesh.surface_get_primitive_type(surface_index),
			arrays
		)

		updated_mesh.surface_set_material(
			surface_index,
			source_mesh.surface_get_material(surface_index)
		)

	mesh = updated_mesh


# Flat numbers per scoop (position xyz, normal xyz) so the save stays plain JSON
func get_save_data() -> Array:
	var data := []

	for scoop in dig_history:
		var pos: Vector3 = scoop[0]
		var normal: Vector3 = scoop[1]
		data.append_array([pos.x, pos.y, pos.z, normal.x, normal.y, normal.z])

	return data


# Replays a saved dig history on the untouched mesh, then builds collision once
func load_save_data(data: Array) -> void:
	if not mesh is ArrayMesh:
		return

	for i in range(0, data.size() - 5, 6):
		var pos := Vector3(float(data[i]), float(data[i + 1]), float(data[i + 2]))
		var normal := Vector3(float(data[i + 3]), float(data[i + 4]), float(data[i + 5]))
		_scoop(pos, normal)
		dig_history.append([pos, normal])

	update_collision()
