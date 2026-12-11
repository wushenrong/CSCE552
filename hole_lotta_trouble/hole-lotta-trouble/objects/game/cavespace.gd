extends Node3D

@export var slice_spacing: float = 0.1
@export var slice_edge_margin: float = 0.01
@export var intersection_epsilon: float = 0.0001
@export var point_merge_tolerance: float = 0.001

var cave_meshes: Array[MeshInstance3D] = []


func _ready() -> void:
	print("CAVESPACE READY")
	find_cave_meshes()

	if cave_meshes.is_empty():
		push_error("Could not find any Cave Space MeshInstance3D nodes")
		return

	if slice_spacing <= 0.0:
		push_error("Slice spacing must be greater than zero")
		return

	for cave_mesh in cave_meshes:
		if cave_mesh.mesh == null:
			push_warning("Mesh has no resource: " + cave_mesh.name)

	generate_all_slices()

	print("CaveSpace: Initialization complete.")


func find_cave_meshes() -> void:
	cave_meshes.clear()

	var found_meshes = find_children(
		"*",
		"MeshInstance3D",
		true,
		false
	)

	for node in found_meshes:
		if node is MeshInstance3D:
			if node.mesh != null:
				cave_meshes.append(node)


func get_triangle_count(mesh: Mesh) -> int:
	return floori(mesh.get_faces().size() / 3.0)


func get_world_bounds() -> AABB:
	var first_bounds = true
	var combined_bounds = AABB()

	for cave_mesh in cave_meshes:
		var local_bounds = cave_mesh.get_aabb()
		var transform = cave_mesh.global_transform

		for x in [local_bounds.position.x, local_bounds.end.x]:
			for y in [local_bounds.position.y, local_bounds.end.y]:
				for z in [local_bounds.position.z, local_bounds.end.z]:
					var world_point = transform * Vector3(x, y, z)

					if first_bounds:
						combined_bounds = AABB(world_point, Vector3.ZERO)
						first_bounds = false
					else:
						combined_bounds = combined_bounds.expand(world_point)

	return combined_bounds


func generate_all_slices() -> void:
	var bounds = get_world_bounds()

	var min_height = bounds.position.y + slice_edge_margin
	var max_height = bounds.end.y - slice_edge_margin

	var height = min_height
	var slice_number = 0

	while height <= max_height:
		print_horizontal_slice(height, slice_number)

		height += slice_spacing
		slice_number += 1

	print("CaveSpace: Generated ", slice_number, " slices.")


func print_horizontal_slice(
	slice_height: float,
	slice_number: int
) -> void:
	var plane_y = slice_height

	var points: Array[Vector3] = []
	var segments: Array[Vector2i] = []

	for cave_mesh in cave_meshes:
		var faces = cave_mesh.mesh.get_faces()

		for i in range(0, faces.size(), 3):
			var a = cave_mesh.to_global(faces[i])
			var b = cave_mesh.to_global(faces[i + 1])
			var c = cave_mesh.to_global(faces[i + 2])

			var intersections = intersect_triangle_with_plane(
				a, b, c, plane_y
			)

			if intersections.size() == 2:
				var point_a = find_or_add_point(points, intersections[0])
				var point_b = find_or_add_point(points, intersections[1])

				if point_a == point_b:
					continue

				var segment = Vector2i(
					min(point_a, point_b),
					max(point_a, point_b)
				)

				if not segments.has(segment):
					segments.append(segment)

	build_outlines(points, segments, slice_height, slice_number)


func intersect_triangle_with_plane(
	a: Vector3,
	b: Vector3,
	c: Vector3,
	plane_y: float
) -> Array[Vector3]:
	var vertices = [a, b, c]
	var points: Array[Vector3] = []

	for i in range(3):
		var start: Vector3 = vertices[i]
		var end: Vector3 = vertices[(i + 1) % 3]

		var start_distance = start.y - plane_y
		var end_distance = end.y - plane_y

		if (
			abs(start_distance) <= intersection_epsilon
			and abs(end_distance) <= intersection_epsilon
		):
			continue

		if abs(start_distance) <= intersection_epsilon:
			add_unique_point(points, start)

		elif (
			(start_distance < -intersection_epsilon
				and end_distance > intersection_epsilon)
			or
			(start_distance > intersection_epsilon
				and end_distance < -intersection_epsilon)
		):
			var weight = start_distance / (
				start_distance - end_distance
			)

			var intersection = start.lerp(end, weight)
			add_unique_point(points, intersection)

	if points.size() != 2:
		points.clear()

	return points


func add_unique_point(
	points: Array[Vector3],
	new_point: Vector3
) -> void:
	for existing_point in points:
		if existing_point.distance_to(new_point) <= intersection_epsilon:
			return

	points.append(new_point)


func find_or_add_point(
	points: Array[Vector3],
	new_point: Vector3
) -> int:
	for i in range(points.size()):
		if points[i].distance_to(new_point) <= point_merge_tolerance:
			return i

	points.append(new_point)
	return points.size() - 1


func build_outlines(
	points: Array[Vector3],
	segments: Array[Vector2i],
	slice_height: float,
	slice_number: int
) -> void:
	var connections: Array = []

	for i in range(points.size()):
		connections.append([])

	for i in range(segments.size()):
		var segment = segments[i]
		connections[segment.x].append(i)
		connections[segment.y].append(i)

	var used_segments: Array[bool] = []

	for i in range(segments.size()):
		used_segments.append(false)

	var outline_number = 0

	for i in range(segments.size()):
		if used_segments[i]:
			continue

		var first_segment = segments[i]
		var start_point = first_segment.x
		var current_point = first_segment.y

		var outline: Array[int] = [
			start_point,
			current_point
		]

		used_segments[i] = true
		var closed = false

		while true:
			if current_point == start_point:
				closed = true
				break

			var next_segment_index = -1

			for connected_segment in connections[current_point]:
				if not used_segments[connected_segment]:
					next_segment_index = connected_segment
					break

			if next_segment_index == -1:
				break

			used_segments[next_segment_index] = true
			var next_segment = segments[next_segment_index]

			if next_segment.x == current_point:
				current_point = next_segment.y
			else:
				current_point = next_segment.x

			outline.append(current_point)

		outline_number += 1

		if closed:
			outline.pop_back()

			triangulate_outline(
				points,
				outline,
				slice_height,
				slice_number
			)


func triangulate_outline(
	points: Array[Vector3],
	outline: Array[int],
	slice_height: float,
	slice_number: int
) -> void:
	if outline.size() < 3:
		push_warning("Not enough points to triangulate slice " + str(slice_number))
		return

	var polygon := PackedVector2Array()

	for point_index in outline:
		var point = points[point_index]
		polygon.append(Vector2(point.x, point.z))

	var triangle_indices = Geometry2D.triangulate_polygon(polygon)

	if triangle_indices.is_empty():
		push_warning("Polygon triangulation failed for slice " + str(slice_number))
		return

	create_slice_visualization(
		polygon,
		triangle_indices,
		slice_height,
		slice_number
	)


func create_slice_visualization(
	polygon: PackedVector2Array,
	triangle_indices: PackedInt32Array,
	slice_height: float,
	slice_number: int
) -> void:
	var vertices := PackedVector3Array()

	for index in triangle_indices:
		var point = polygon[index]

		vertices.append(
			Vector3(
				point.x - global_position.x,
				0.0,
				point.y - global_position.z
			)
		)

	var mesh := ArrayMesh.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices

	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	var visual := MeshInstance3D.new()
	visual.name = "SliceVisualization_" + str(slice_number)
	visual.mesh = mesh
	visual.top_level = false

	var material := StandardMaterial3D.new()
	material.albedo_color = Color(1.0, 0.0, 0.0, 1.0)
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.no_depth_test = true

	visual.material_override = material

	add_child(visual)

	visual.visible = false

	visual.position.y = (
		slice_height
		- global_position.y
	)
