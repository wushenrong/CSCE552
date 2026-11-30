extends MeshInstance3D


@export var scoop_radius: float = 0.6
@export var scoop_depth: float = 0.3


@onready var collision_shape: CollisionShape3D = find_child(
	"Terrain CollisionShape3D",
	true,
	false
) as CollisionShape3D


func _ready() -> void:
	if mesh is ArrayMesh:
		mesh = mesh.duplicate(true)


func dig(world_position: Vector3, world_normal: Vector3) -> void:
	if not mesh is ArrayMesh:
		print("Terrain: Mesh is not an ArrayMesh")
		return

	if collision_shape == null:
		print("Terrain: Could not find CollisionShape3D")
		return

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
	collision_shape.shape = mesh.create_trimesh_shape()

	print("Terrain: Scoop created at ", world_position)
