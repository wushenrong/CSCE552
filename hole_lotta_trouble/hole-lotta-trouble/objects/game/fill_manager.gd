extends Node3D


@export var initial_radius: float = 0.5
@export var initial_height: float = 0.15
@export var circle_segments: int = 32
@export var slice_spacing: float = 0.1
@export var height_tolerance: float = 0.2

var deposits: Array[Vector3] = []
var fill_regions: Array[Dictionary] = []

var cave_space: Node
var fill_mesh_instance: MeshInstance3D
var fill_body: StaticBody3D
var fill_collision: CollisionShape3D


func _ready() -> void:
	fill_mesh_instance = MeshInstance3D.new()
	fill_mesh_instance.name = "ContinuousFillMesh"
	add_child(fill_mesh_instance)

	fill_body = StaticBody3D.new()
	fill_body.name = "ContinuousFillCollision"
	add_child(fill_body)

	fill_collision = CollisionShape3D.new()
	fill_body.add_child(fill_collision)

	var material = StandardMaterial3D.new()
	material.albedo_color = Color(0.36, 0.20, 0.09)
	material.roughness = 1.0
	material.cull_mode = BaseMaterial3D.CULL_DISABLED

	fill_mesh_instance.material_override = material


func add_deposit(target: Vector3) -> void:
	if cave_space == null:
		cave_space = get_tree().root.find_child(
			"Cavespace",
			true,
			false
		)

	if cave_space == null:
		push_error("FillManager: Could not find Cavespace")
		return

	var center = Vector2(target.x, target.z)

	for i in range(fill_regions.size()):
		var region: Dictionary = fill_regions[i]
		var polygons: Array = region["polygons"]
		var top_height: float = region["top_height"]

		if abs(target.y - top_height) > height_tolerance:
			continue

		var inside_region = false

		for polygon in polygons:
			if Geometry2D.is_point_in_polygon(center, polygon):
				inside_region = true
				break

		if inside_region:
			fill_regions[i]["top_height"] = top_height + initial_height
			deposits.append(target)
			print("FillManager: Raised existing fill")
			rebuild_fill()
			return

	var available_polygon = find_available_polygon(
		center,
		target.y + initial_height
	)

	if available_polygon.is_empty():
		print("FillManager: No available space at deposit location")
		return

	var circle = create_circle_polygon(center, initial_radius)

	var clipped_polygons = Geometry2D.intersect_polygons(
		circle,
		available_polygon
	)

	if clipped_polygons.is_empty():
		print("FillManager: Deposit is outside available space")
		return

	deposits.append(target)

	var matching_region = -1

	for i in range(fill_regions.size()):
		var base_height: float = fill_regions[i]["base_height"]

		if abs(base_height - target.y) <= height_tolerance:
			matching_region = i
			break

	if matching_region == -1:
		fill_regions.append({
			"base_height": target.y,
			"top_height": target.y + initial_height,
			"polygons": clipped_polygons
		})
	else:
		var polygons: Array = fill_regions[matching_region]["polygons"]
		polygons.append_array(clipped_polygons)

		fill_regions[matching_region]["polygons"] = merge_all_polygons(
			polygons
		)

	rebuild_fill()


func merge_all_polygons(polygons: Array) -> Array:
	var merged = polygons.duplicate()

	var changed = true

	while changed:
		changed = false

		for i in range(merged.size()):
			for j in range(i + 1, merged.size()):
				var result = Geometry2D.merge_polygons(
					merged[i],
					merged[j]
				)

				if result.size() == 1:
					merged[i] = result[0]
					merged.remove_at(j)
					changed = true
					break

			if changed:
				break

	return merged


func rebuild_fill() -> void:
	var vertices := PackedVector3Array()

	for region in fill_regions:
		var base_height: float = region["base_height"]
		var top_height: float = region["top_height"]
		var polygons: Array = region["polygons"]

		for polygon in polygons:
			if polygon.size() < 3:
				continue

			append_extruded_polygon(
				vertices,
				polygon,
				base_height,
				top_height
			)

	if vertices.is_empty():
		fill_mesh_instance.mesh = null
		fill_collision.shape = null
		return

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices

	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(
		Mesh.PRIMITIVE_TRIANGLES,
		arrays
	)

	fill_mesh_instance.mesh = mesh
	fill_collision.shape = null
	fill_collision.shape = mesh.create_trimesh_shape()

	print("FillManager: Rebuilt merged fill geometry")


func find_available_polygon(
	center: Vector2,
	height: float
) -> PackedVector2Array:
	var best_polygon := PackedVector2Array()
	var best_distance = INF

	for slice in cave_space.slice_polygons:
		var polygon: PackedVector2Array = slice["polygon"]
		var slice_height: float = slice["height"]

		if not Geometry2D.is_point_in_polygon(center, polygon):
			continue

		var distance = abs(slice_height - height)

		if distance < best_distance:
			best_distance = distance
			best_polygon = polygon

	if best_distance > slice_spacing:
		return PackedVector2Array()

	return best_polygon


func create_circle_polygon(
	center: Vector2,
	radius: float
) -> PackedVector2Array:
	var polygon := PackedVector2Array()

	for i in range(circle_segments):
		var angle = TAU * float(i) / float(circle_segments)
		polygon.append(
			center + Vector2(cos(angle), sin(angle)) * radius
		)

	return polygon


func append_extruded_polygon(
	vertices: PackedVector3Array,
	polygon: PackedVector2Array,
	bottom_height: float,
	top_height: float
) -> void:
	var triangle_indices = Geometry2D.triangulate_polygon(polygon)

	if triangle_indices.is_empty():
		return

	for i in range(0, triangle_indices.size(), 3):
		var a = polygon[triangle_indices[i]]
		var b = polygon[triangle_indices[i + 1]]
		var c = polygon[triangle_indices[i + 2]]

		add_horizontal_triangle(vertices, a, b, c, top_height)
		add_horizontal_triangle(vertices, c, b, a, bottom_height)

	for i in range(polygon.size()):
		var next_i = (i + 1) % polygon.size()

		var a = polygon[i]
		var b = polygon[next_i]

		var bottom_a = to_local(Vector3(a.x, bottom_height, a.y))
		var bottom_b = to_local(Vector3(b.x, bottom_height, b.y))
		var top_a = to_local(Vector3(a.x, top_height, a.y))
		var top_b = to_local(Vector3(b.x, top_height, b.y))

		vertices.append(bottom_a)
		vertices.append(bottom_b)
		vertices.append(top_b)

		vertices.append(bottom_a)
		vertices.append(top_b)
		vertices.append(top_a)


func add_horizontal_triangle(
	vertices: PackedVector3Array,
	a: Vector2,
	b: Vector2,
	c: Vector2,
	height: float
) -> void:
	vertices.append(to_local(Vector3(a.x, height, a.y)))
	vertices.append(to_local(Vector3(b.x, height, b.y)))
	vertices.append(to_local(Vector3(c.x, height, c.y)))
