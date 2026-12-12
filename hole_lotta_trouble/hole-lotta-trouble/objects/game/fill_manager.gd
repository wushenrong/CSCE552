extends Node3D

@export var initial_radius: float = 0.5
@export var growth_per_deposit: float = 0.15
@export var circle_segments: int = 32
@export var scoop_radius: float = 0.6
@export var scoop_depth: float = 0.3
# The HUD shows the filled share of the cave times this, so the goal is reachable
@export var fill_score_multiplier: float = 2.5

var cave_space: Node3D
var hud: Node

var fill_regions: Array[Dictionary] = []

var fill_mesh_instance: MeshInstance3D
var fill_body: StaticBody3D
var fill_collision: CollisionShape3D

var fill_material: StandardMaterial3D


func _ready() -> void:
	cave_space = get_tree().root.find_child("Cavespace", true, false)
	hud = get_tree().root.find_child("HUD", true, false)

	create_fill_nodes()

	if cave_space == null:
		push_error("FillManager: Could not find Cavespace.")
		return

	if not cave_space.is_node_ready():
		await cave_space.ready

	if hud != null and not hud.is_node_ready():
		await hud.ready

	update_fill_percentage()


func create_fill_nodes() -> void:
	fill_mesh_instance = MeshInstance3D.new()
	fill_mesh_instance.name = "ContinuousFillMesh"
	add_child(fill_mesh_instance)

	fill_body = StaticBody3D.new()
	fill_body.name = "ContinuousFillCollision"
	fill_body.collision_layer = 2
	fill_body.collision_mask = 1
	add_child(fill_body)

	fill_collision = CollisionShape3D.new()
	fill_collision.disabled = false
	fill_body.add_child(fill_collision)

	fill_material = StandardMaterial3D.new()
	fill_material.albedo_color = Color(0.36, 0.20, 0.09)
	fill_material.roughness = 1.0
	fill_material.cull_mode = BaseMaterial3D.CULL_DISABLED

	fill_mesh_instance.material_override = fill_material


func add_deposit(target: Vector3) -> void:
	if cave_space == null:
		return

	var center := Vector2(target.x, target.z)

	var region_index := find_fill_region(center, target.y)

	if region_index >= 0:
		grow_fill_region(region_index)
	else:
		create_fill_region(center, target.y)

	rebuild_fill()
	update_fill_percentage()


func create_fill_region(center: Vector2, target_height: float) -> void:
	var slice_index := find_nearest_available_slice(center, target_height)

	if slice_index == -1:
		print("FillManager: No available space at deposit location.")
		return

	var slice: Dictionary = cave_space.slice_polygons[slice_index]
	var boundary: PackedVector2Array = slice["polygon"]

	var circle := create_circle_polygon(center, initial_radius)
	var clipped := Geometry2D.intersect_polygons(circle, boundary)

	if clipped.is_empty():
		return

	var spacing: float = cave_space.slice_spacing
	var base_height: float = float(slice["height"]) - spacing * 0.5

	fill_regions.append({
		"base_height": base_height,
		"top_height": base_height + growth_per_deposit,
		"boundary": boundary,
		"polygons": clipped
	})


func grow_fill_region(region_index: int) -> void:
	var region: Dictionary = fill_regions[region_index]

	var boundary: PackedVector2Array = region["boundary"]
	var polygons: Array = region["polygons"]

	var expanded: Array = []

	for polygon in polygons:
		var offset_polygons = Geometry2D.offset_polygon(
			polygon,
			growth_per_deposit
		)

		for offset_polygon in offset_polygons:
			var clipped = Geometry2D.intersect_polygons(
				offset_polygon,
				boundary
			)

			expanded.append_array(clipped)

	region["polygons"] = merge_all_polygons(expanded)
	region["top_height"] = float(region["top_height"]) + growth_per_deposit

	fill_regions[region_index] = region


func find_nearest_available_slice(center: Vector2, target_height: float) -> int:
	var best_index := -1
	var best_distance := INF
	var max_distance: float = cave_space.slice_spacing * 1.5

	for i in range(cave_space.slice_polygons.size()):
		var slice: Dictionary = cave_space.slice_polygons[i]
		var polygon: PackedVector2Array = slice["polygon"]
		var height: float = slice["height"]

		if not Geometry2D.is_point_in_polygon(center, polygon):
			continue

		var distance := absf(height - target_height)

		if distance < best_distance:
			best_distance = distance
			best_index = i

	if best_distance > max_distance:
		return -1

	return best_index


func find_fill_region(center: Vector2, target_height: float) -> int:
	var best_index := -1
	var best_distance := INF
	var max_distance: float = cave_space.slice_spacing * 1.5

	for i in range(fill_regions.size()):
		var region: Dictionary = fill_regions[i]

		var base_height: float = region["base_height"]
		var top_height: float = region["top_height"]

		var distance := 0.0

		if target_height < base_height:
			distance = base_height - target_height
		elif target_height > top_height:
			distance = target_height - top_height

		if distance > max_distance:
			continue

		for polygon in region["polygons"]:
			if Geometry2D.is_point_in_polygon(center, polygon):
				if distance < best_distance:
					best_distance = distance
					best_index = i

	return best_index


func create_circle_polygon(center: Vector2, radius: float) -> PackedVector2Array:
	var polygon := PackedVector2Array()

	for i in range(circle_segments):
		var angle := TAU * float(i) / float(circle_segments)
		polygon.append(
			center + Vector2(cos(angle), sin(angle)) * radius
		)

	return polygon


func merge_all_polygons(polygons: Array) -> Array:
	var merged := polygons.duplicate()

	var changed := true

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


func dig(world_position: Vector3, _world_normal: Vector3) -> void:
	var center := Vector2(world_position.x, world_position.z)
	var scoop := create_circle_polygon(center, scoop_radius)

	var updated_regions: Array[Dictionary] = []

	for region in fill_regions:
		var base_height: float = region["base_height"]
		var top_height: float = region["top_height"]
		var polygons: Array = region["polygons"]

		if world_position.y < base_height or world_position.y > top_height + 0.1:
			updated_regions.append(region)
			continue

		var outside_polygons: Array = []
		var inside_polygons: Array = []

		for polygon in polygons:
			outside_polygons.append_array(
				Geometry2D.clip_polygons(polygon, scoop)
			)

			inside_polygons.append_array(
				Geometry2D.intersect_polygons(polygon, scoop)
			)

		if not outside_polygons.is_empty():
			updated_regions.append({
				"base_height": base_height,
				"top_height": top_height,
				"boundary": region["boundary"],
				"polygons": outside_polygons
			})

		var lowered_top := maxf(
			base_height,
			top_height - scoop_depth
		)

		if lowered_top > base_height and not inside_polygons.is_empty():
			updated_regions.append({
				"base_height": base_height,
				"top_height": lowered_top,
				"boundary": region["boundary"],
				"polygons": inside_polygons
			})

	fill_regions = updated_regions

	rebuild_fill()
	update_fill_percentage()

	print("FillManager: Dug fill at ", world_position)


func rebuild_fill() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)

	for region in fill_regions:
		var base_height: float = region["base_height"]
		var top_height: float = region["top_height"]
		var footprint_polygons: Array = region["polygons"]

		for slice in cave_space.slice_polygons:
			var slice_height: float = slice["height"]
			var boundary: PackedVector2Array = slice["polygon"]

			var spacing: float = cave_space.slice_spacing

			var layer_bottom := maxf(
				slice_height - spacing * 0.5,
				base_height
			)

			var layer_top := minf(
				slice_height + spacing * 0.5,
				top_height
			)

			if layer_top <= layer_bottom:
				continue

			for footprint in footprint_polygons:
				var clipped_polygons = Geometry2D.intersect_polygons(
					footprint,
					boundary
				)

				for polygon in clipped_polygons:
					append_layer_geometry(
						surface,
						polygon,
						layer_bottom,
						layer_top,
						is_equal_approx(layer_bottom, base_height),
						is_equal_approx(layer_top, top_height)
					)

	surface.generate_normals()

	var mesh := surface.commit()

	if mesh == null or mesh.get_surface_count() == 0:
		fill_mesh_instance.mesh = null
		fill_collision.shape = null
		return

	fill_mesh_instance.mesh = mesh

	var collision_shape := mesh.create_trimesh_shape()
	fill_collision.shape = collision_shape


func append_layer_geometry(
	surface: SurfaceTool,
	polygon: PackedVector2Array,
	bottom: float,
	top: float,
	include_bottom: bool,
	include_top: bool
) -> void:
	if polygon.size() < 3:
		return

	var indices := Geometry2D.triangulate_polygon(polygon)

	if indices.is_empty():
		return

	if include_top:
		for i in range(0, indices.size(), 3):
			add_triangle(
				surface,
				Vector3(polygon[indices[i]].x, top, polygon[indices[i]].y),
				Vector3(polygon[indices[i + 1]].x, top, polygon[indices[i + 1]].y),
				Vector3(polygon[indices[i + 2]].x, top, polygon[indices[i + 2]].y)
			)

	if include_bottom:
		for i in range(0, indices.size(), 3):
			add_triangle(
				surface,
				Vector3(polygon[indices[i + 2]].x, bottom, polygon[indices[i + 2]].y),
				Vector3(polygon[indices[i + 1]].x, bottom, polygon[indices[i + 1]].y),
				Vector3(polygon[indices[i]].x, bottom, polygon[indices[i]].y)
			)

	for i in range(polygon.size()):
		var next := (i + 1) % polygon.size()

		var a := Vector3(polygon[i].x, bottom, polygon[i].y)
		var b := Vector3(polygon[next].x, bottom, polygon[next].y)
		var c := Vector3(polygon[next].x, top, polygon[next].y)
		var d := Vector3(polygon[i].x, top, polygon[i].y)

		add_triangle(surface, a, b, c)
		add_triangle(surface, a, c, d)


func add_triangle(
	surface: SurfaceTool,
	a: Vector3,
	b: Vector3,
	c: Vector3
) -> void:
	surface.add_vertex(to_local(a))
	surface.add_vertex(to_local(b))
	surface.add_vertex(to_local(c))


func calculate_fill_percentage() -> int:
	var total_area := 0.0
	var filled_area := 0.0

	var spacing: float = cave_space.slice_spacing

	for slice in cave_space.target_slice_polygons:
		var polygon: PackedVector2Array = slice["polygon"]
		total_area += polygon_area(polygon) * spacing

	for region in fill_regions:
		var base_height: float = region["base_height"]
		var top_height: float = region["top_height"]

		for slice in cave_space.target_slice_polygons:
			var height: float = slice["height"]

			if height < base_height or height > top_height:
				continue

			var boundary: PackedVector2Array = slice["polygon"]

			for footprint in region["polygons"]:
				var clipped = Geometry2D.intersect_polygons(
					footprint,
					boundary
				)

				for polygon in clipped:
					filled_area += polygon_area(polygon) * spacing

	if total_area <= 0.0:
		return 0

	return clampi(
		floori((filled_area / total_area) * 100.0),
		0,
		100
	)


# Same as calculate_fill_percentage but not rounded down, so a multiplied score
# moves one percent at a time instead of jumping by the multiplier
func calculate_fill_fraction() -> float:
	var total_area := 0.0
	var filled_area := 0.0
	var spacing: float = cave_space.slice_spacing

	for slice in cave_space.target_slice_polygons:
		total_area += polygon_area(slice["polygon"]) * spacing

	for region in fill_regions:
		var base_height: float = region["base_height"]
		var top_height: float = region["top_height"]

		for slice in cave_space.target_slice_polygons:
			var height: float = slice["height"]

			if height < base_height or height > top_height:
				continue

			for footprint in region["polygons"]:
				for polygon in Geometry2D.intersect_polygons(footprint, slice["polygon"]):
					filled_area += polygon_area(polygon) * spacing

	if total_area <= 0.0:
		return 0.0

	return clampf(filled_area / total_area, 0.0, 1.0)


func polygon_area(polygon: PackedVector2Array) -> float:
	var area := 0.0

	for i in range(polygon.size()):
		var next := (i + 1) % polygon.size()
		area += polygon[i].x * polygon[next].y
		area -= polygon[next].x * polygon[i].y

	return absf(area) * 0.5


func update_fill_percentage() -> void:
	if hud != null and hud.has_method("set_hole_fill_percent_label"):
		var displayed_percent := calculate_fill_fraction() * 100.0 * fill_score_multiplier
		hud.set_hole_fill_percent_label(minf(displayed_percent, 100.0))


func get_save_data() -> Array:
	var data := []

	for region in fill_regions:
		var polygons := []
		for polygon in region["polygons"]:
			polygons.append(_flatten(polygon))

		data.append({
			"base_height": region["base_height"],
			"top_height": region["top_height"],
			"boundary": _flatten(region["boundary"]),
			"polygons": polygons,
		})

	return data


func load_save_data(data: Array) -> void:
	fill_regions.clear()

	for entry in data:
		if not entry is Dictionary or not entry.get("polygons") is Array:
			continue

		var polygons := []
		for flat in entry["polygons"]:
			if flat is Array:
				polygons.append(_unflatten(flat))

		fill_regions.append({
			"base_height": float(entry.get("base_height", 0.0)),
			"top_height": float(entry.get("top_height", 0.0)),
			"boundary": _unflatten(entry.get("boundary", [])),
			"polygons": polygons,
		})

	rebuild_fill()
	update_fill_percentage()


func _flatten(polygon: PackedVector2Array) -> Array:
	var flat := []
	for point in polygon:
		flat.append(point.x)
		flat.append(point.y)
	return flat


func _unflatten(flat: Array) -> PackedVector2Array:
	var polygon := PackedVector2Array()
	for i in range(0, flat.size() - 1, 2):
		polygon.append(Vector2(float(flat[i]), float(flat[i + 1])))
	return polygon
