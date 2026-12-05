extends Node3D


@export var slice_spacing: float = 0.1
@export var slice_edge_margin: float = 0.01
@export var intersection_epsilon: float = 0.0001
@export var point_merge_tolerance: float = 0.001

var cave_meshes: Array[MeshInstance3D] = []
var obstacle_meshes: Array[MeshInstance3D] = []
var slice_polygons: Array[Dictionary] = []


func _ready() -> void:
	refresh_slices()


func refresh_slices() -> void:
	find_cave_meshes()
	find_obstacle_meshes()

	if cave_meshes.is_empty():
		push_error("CaveSpace: No cave meshes found")
		return

	generate_slices()

	print("Cave meshes: ", cave_meshes.size())
	print("Obstacle meshes: ", obstacle_meshes.size())
	print("Total slices generated: ", slice_polygons.size())


func find_cave_meshes() -> void:
	cave_meshes.clear()

	var found_meshes = find_children(
		"*",
		"MeshInstance3D",
		true,
		false
	)

	for node in found_meshes:
		if node is MeshInstance3D and node.mesh != null:
			cave_meshes.append(node)


func find_obstacle_meshes() -> void:
	obstacle_meshes.clear()

	var terrain_demo = get_parent().get_node_or_null("TerrainDemo")

	if terrain_demo == null:
		push_error("CaveSpace: Could not find TerrainDemo")
		return

	var found_meshes = terrain_demo.find_children(
		"*",
		"MeshInstance3D",
		true,
		false
	)

	for node in found_meshes:
		if not node is MeshInstance3D:
			continue

		if node.mesh == null:
			continue

		if node.name == "SurfaceRock":
			continue

		obstacle_meshes.append(node)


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


func generate_slices() -> void:
	slice_polygons.clear()

	var bounds = get_world_bounds()

	var lowest_height = bounds.position.y + slice_edge_margin
	var highest_height = bounds.end.y - slice_edge_margin

	if highest_height <= lowest_height:
		push_error("CaveSpace: Invalid vertical bounds")
		return

	var slice_count = int(
		ceil((highest_height - lowest_height) / slice_spacing)
	) + 1

	for slice_index in range(slice_count):
		var height = lowest_height + slice_index * slice_spacing

		if height > highest_height:
			break

		var available = generate_available_polygons(height)

		for polygon in available:
			if polygon.size() < 3:
				continue

			if Geometry2D.triangulate_polygon(polygon).size() < 3:
				continue

			slice_polygons.append({
				"height": height,
				"polygon": polygon
			})

	print("Available fill polygons: ", slice_polygons.size())


func generate_available_polygons(
	height: float
) -> Array[PackedVector2Array]:
	var available: Array[PackedVector2Array] = []

	for cave_mesh in cave_meshes:
		var contours = get_mesh_outlines_at_height(
			cave_mesh,
			height
		)

		var cave_regions = build_cave_regions(contours)

		available = merge_polygon_sets(
			available,
			cave_regions
		)

	var original_cave_regions = available.duplicate()

	for obstacle in obstacle_meshes:
		var contours = get_mesh_outlines_at_height(
			obstacle,
			height
		)

		if obstacle.name == "UndergroundDirt":
			available = apply_underground_dirt_contours(
				available,
				original_cave_regions,
				contours
			)
		else:
			available = apply_obstacle_contours(
				available,
				contours
			)

	return available


func apply_underground_dirt_contours(
	available: Array[PackedVector2Array],
	original_cave: Array[PackedVector2Array],
	contours: Array[PackedVector2Array]
) -> Array[PackedVector2Array]:
	var result = available

	var depths: Array[int] = []
	var maximum_depth = 0

	for i in range(contours.size()):
		var depth = get_contour_depth(contours, i)
		depths.append(depth)
		maximum_depth = max(maximum_depth, depth)

	for depth in range(maximum_depth + 1):
		for i in range(contours.size()):
			if depths[i] != depth:
				continue

			if depth % 2 == 0:
				result = subtract_polygon(
					result,
					contours[i]
				)
			else:
				var restored: Array[PackedVector2Array] = []

				for cave_polygon in original_cave:
					var intersections = Geometry2D.intersect_polygons(
						cave_polygon,
						contours[i]
					)

					restored.append_array(intersections)

				result = merge_polygon_sets(
					result,
					restored
				)

	return result


func apply_obstacle_contours(
	available: Array[PackedVector2Array],
	contours: Array[PackedVector2Array]
) -> Array[PackedVector2Array]:
	var obstacle_regions = build_cave_regions(contours)
	var result = available

	for obstacle_region in obstacle_regions:
		result = subtract_polygon(
			result,
			obstacle_region
		)

	return result


func build_cave_regions(
	contours: Array[PackedVector2Array]
) -> Array[PackedVector2Array]:
	var result: Array[PackedVector2Array] = []

	var depths: Array[int] = []
	var maximum_depth = 0

	for i in range(contours.size()):
		var depth = get_contour_depth(contours, i)
		depths.append(depth)
		maximum_depth = max(maximum_depth, depth)

	for depth in range(maximum_depth + 1):
		for i in range(contours.size()):
			if depths[i] != depth:
				continue

			if depth % 2 == 0:
				result = merge_polygon_sets(
					result,
					[contours[i]]
				)
			else:
				result = subtract_polygon(
					result,
					contours[i]
				)

	return result


func get_contour_depth(
	contours: Array[PackedVector2Array],
	index: int
) -> int:
	var sample = get_interior_sample(contours[index])
	var depth = 0

	for i in range(contours.size()):
		if i == index:
			continue

		if Geometry2D.is_point_in_polygon(
			sample,
			contours[i]
		):
			depth += 1

	return depth


func get_interior_sample(
	polygon: PackedVector2Array
) -> Vector2:
	if polygon.size() < 3:
		return Vector2.ZERO

	var offset = max(point_merge_tolerance * 4.0, 0.01)

	for i in range(polygon.size()):
		var a = polygon[i]
		var b = polygon[(i + 1) % polygon.size()]
		var edge = b - a

		if edge.length_squared() < 0.000001:
			continue

		var normal = Vector2(-edge.y, edge.x).normalized()
		var midpoint = (a + b) * 0.5

		var first_sample = midpoint + normal * offset

		if Geometry2D.is_point_in_polygon(first_sample, polygon):
			return first_sample

		var second_sample = midpoint - normal * offset

		if Geometry2D.is_point_in_polygon(second_sample, polygon):
			return second_sample

	return get_polygon_center(polygon)


func get_polygon_center(
	polygon: PackedVector2Array
) -> Vector2:
	var center = Vector2.ZERO

	for point in polygon:
		center += point

	return center / float(polygon.size())


func merge_polygon_sets(
	first: Array[PackedVector2Array],
	second: Array[PackedVector2Array]
) -> Array[PackedVector2Array]:
	var result = first.duplicate()

	for addition in second:
		var pending: Array[PackedVector2Array] = [addition]
		var updated: Array[PackedVector2Array] = []

		for existing in result:
			var next_pending: Array[PackedVector2Array] = []

			for candidate in pending:
				var merged = Geometry2D.merge_polygons(
					existing,
					candidate
				)

				if merged.is_empty():
					next_pending.append(candidate)
				else:
					updated.append_array(merged)

			if next_pending.is_empty():
				pending = []
				break

			updated.append(existing)
			pending = next_pending

		updated.append_array(pending)
		result = updated

	return result


func subtract_polygon(
	polygons: Array[PackedVector2Array],
	cutter: PackedVector2Array
) -> Array[PackedVector2Array]:
	var result: Array[PackedVector2Array] = []

	for polygon in polygons:
		var clipped = Geometry2D.clip_polygons(
			polygon,
			cutter
		)

		result.append_array(clipped)

	return result


func get_mesh_outlines_at_height(
	mesh_instance: MeshInstance3D,
	slice_height: float
) -> Array[PackedVector2Array]:
	var result: Array[PackedVector2Array] = []

	if mesh_instance.mesh == null:
		return result

	var faces = mesh_instance.mesh.get_faces()
	var points: Array[Vector3] = []
	var segments: Array[Vector2i] = []

	for i in range(0, faces.size(), 3):
		var a = mesh_instance.to_global(faces[i])
		var b = mesh_instance.to_global(faces[i + 1])
		var c = mesh_instance.to_global(faces[i + 2])

		var intersections = intersect_triangle_with_plane(
			a,
			b,
			c,
			slice_height
		)

		if intersections.size() != 2:
			continue

		var point_a = find_or_add_point(
			points,
			intersections[0]
		)

		var point_b = find_or_add_point(
			points,
			intersections[1]
		)

		if point_a == point_b:
			continue

		var segment = Vector2i(
			min(point_a, point_b),
			max(point_a, point_b)
		)

		if not segments.has(segment):
			segments.append(segment)

	return build_outlines(points, segments)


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
	segments: Array[Vector2i]
) -> Array[PackedVector2Array]:
	var result: Array[PackedVector2Array] = []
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

		if not closed:
			continue

		outline.pop_back()

		var polygon := PackedVector2Array()

		for point_index in outline:
			var point = points[point_index]
			polygon.append(Vector2(point.x, point.z))

		if polygon.size() >= 3:
			result.append(polygon)

	return result
