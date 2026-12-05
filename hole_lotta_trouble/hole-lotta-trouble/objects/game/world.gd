extends Node3D

const terrain_script_path = preload("res://objects/game/terrain.gd")


func _ready() -> void:
	var terrain_demo = $TerrainDemo

	print("TerrainDemo found: ", terrain_demo.name)
	print("Node path: ", terrain_demo.get_path())

	_set_terrain_script(terrain_demo, "FirstDirtFill")
	_set_terrain_script(terrain_demo, "SecondDirtFill")
	_set_terrain_script(terrain_demo, "SurfaceDirt")
	_set_terrain_script(terrain_demo, "UndergroundDirt")

func _set_terrain_script(parent: Node, mesh_name: String) -> void:
	print("Checking terrain mesh: ", mesh_name)

	var terrain = parent.get_node(mesh_name)

	print("Mesh node: ", terrain.get_path())
	print("Mesh type: ", terrain.get_class())

	if terrain is MeshInstance3D:
		if terrain.mesh == null:
			print("Mesh has no assigned resource.")
		else:
			print("Mesh resource: ", terrain.mesh.resource_name)
			print("Mesh type: ", terrain.mesh.get_class())
			print("Surface count: ", terrain.mesh.get_surface_count())
			print("Mesh bounds: ", terrain.mesh.get_aabb())

	var collision_shape = terrain.get_node("StaticBody3D/CollisionShape3D")

	print("Collision shape found: ", collision_shape.get_path())
	print("Collision shape type: ", collision_shape.get_class())

	if collision_shape is CollisionShape3D:
		terrain.set_script(terrain_script_path)
		print("SUCCESS: Terrain script assigned to ", terrain.name)
	else:
		print("ERROR: Invalid collision shape on ", terrain.name)
