extends Node3D
## One-shot barrel explosion: fireball, sparks, debris, smoke and a light flash. Frees itself

const FLASH_ENERGY = 10.0
const FLASH_TIME = 0.4
# Longest particle lifetime (the smoke), so nothing is cut off when this frees
const LIFETIME = 3.0


# Called after being added to the tree, pos is the barrel's center
func play(pos: Vector3) -> void:
	global_position = pos

	for child in get_children():
		if child is CPUParticles3D:
			child.restart()

	$Flash.light_energy = FLASH_ENERGY
	create_tween().tween_property($Flash, "light_energy", 0.0, FLASH_TIME)

	# Paused with the game, so the smoke doesn't vanish behind the pause menu
	await get_tree().create_timer(LIFETIME, false).timeout
	queue_free()
