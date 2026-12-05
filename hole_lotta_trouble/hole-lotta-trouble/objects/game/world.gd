extends Node3D

const terrain_script_path = preload("res://objects/game/terrain.gd")


func _ready() -> void:
	var terrain_demo = $TerrainDemo

	_set_terrain_script(terrain_demo, "FirstDirtFill")
	_set_terrain_script(terrain_demo, "SecondDirtFill")
	_set_terrain_script(terrain_demo, "SurfaceDirt")
	_set_terrain_script(terrain_demo, "UndergroundDirt")

func _set_terrain_script(parent: Node, mesh_name: String) -> void:
	var terrain = parent.get_node(mesh_name)

	var collision_shape = terrain.get_node_or_null(
		"StaticBody3D/CollisionShape3D"
	)

	if terrain is MeshInstance3D and collision_shape is CollisionShape3D:
		terrain.set_script(terrain_script_path)
