class_name Tool
extends StaticBody3D

@export var animation_name: String
# Seconds after a use before this tool can be used again, counted by Hand
@export var cooldown_time: float = 0.5
# Holding the use button keeps using it every cooldown. Off for toggles like the
# flashlight and the ladder, which would flick back and forth
@export var repeat_on_hold: bool = true


func use(animation_player: AnimationPlayer) -> void:
	if animation_name and animation_player.has_animation(animation_name):
		if not animation_player.animation_finished.is_connected(_on_animation_finished):
			animation_player.animation_finished.connect(_on_animation_finished.bind())

		animation_player.play(animation_name)


# What using the tool on the target would do, for the HUD ("" means nothing).
# The target is Hand.get_target()'s ray hit, empty when nothing is in reach.
func get_action(_target: Dictionary) -> String:
	return ""


# A readable name for what a ray hit: its display_name, its mesh's material
# ("Dirt", "Stone") or its node name without numbers ("Explosive Barrel")
static func get_target_name(collider: Object) -> String:
	if not collider is Node:
		return ""

	if "display_name" in collider:
		return collider.display_name

	var node: Node = collider
	var mesh: MeshInstance3D = null

	# Terrain bodies sit under their mesh, other objects hold theirs as children
	if node.get_parent() is MeshInstance3D:
		mesh = node.get_parent()
	else:
		var meshes := node.find_children("*", "MeshInstance3D", true, false)
		if not meshes.is_empty():
			mesh = meshes[0]

	# Blender's default names ("Material", "Material.001") say nothing, so those
	# objects use their node name instead
	if mesh and mesh.mesh and mesh.mesh.get_surface_count() > 0:
		var material := mesh.get_active_material(0)
		if material and material.resource_name \
				and not material.resource_name.begins_with("Material"):
			return material.resource_name.capitalize()

	var named: Node = node.get_parent() if node.name.begins_with("StaticBody") else node
	return str(named.name).rstrip("0123456789_").capitalize()


func _on_animation_finished(_anim_name: String):
	pass
