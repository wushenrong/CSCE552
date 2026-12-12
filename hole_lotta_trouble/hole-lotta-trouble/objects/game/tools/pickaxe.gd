extends Tool

# Times in the "mine" animation: the downswing starts, then the head lands
const SWING_SOUND_TIME = 0.3
const IMPACT_TIME = 0.75


@onready var camera: Camera3D = get_parent().get_parent()


@export var player_body: CollisionObject3D
@export var hit_range: float = 5.0


func use(animation_player: AnimationPlayer) -> void:
	# A click mid-swing would restart the swing and hit a second time
	if animation_player.is_playing() and animation_player.current_animation == animation_name:
		return

	$CollisionPolygon3D.set_deferred("disabled", false)
	super(animation_player)

	# Paused timers, so the swing waits while the pause menu is open
	await get_tree().create_timer(SWING_SOUND_TIME, false).timeout
	$SwingSFX.play()

	await get_tree().create_timer(IMPACT_TIME - SWING_SOUND_TIME, false).timeout
	_hit()


# Checked when the swing lands, so the stone breaks with the sound
func _hit() -> void:
	var hit = _raycast()

	if hit.is_empty():
		print("Pickaxe: Nothing hit")
		return

	var collider = hit["collider"]

	if not collider is StaticBody3D:
		return

	var obstacle = collider.get_parent()
	var breakable: bool = _is_breakable(obstacle)

	# Every stone clinks, only the obstacles break
	if breakable or Tool.get_target_name(collider) == "Stone":
		$HitSFX.global_position = hit["position"]
		$HitSFX.play()

	if breakable:
		print("Pickaxe: Destroying ", obstacle.name)
		obstacle.queue_free()
	else:
		print("Pickaxe: Hit something that is not a stone: ", obstacle.name)


# Stone obstacles and the rock on the surface
func _is_breakable(obstacle: Node) -> bool:
	return obstacle.name.begins_with("StoneObst") or obstacle.name == "SurfaceRock"


func _raycast() -> Dictionary:
	var screen_center = get_viewport().get_visible_rect().size / 2.0
	var ray_origin = camera.project_ray_origin(screen_center)
	var ray_direction = camera.project_ray_normal(screen_center)
	var ray_end = ray_origin + ray_direction * hit_range

	var query = PhysicsRayQueryParameters3D.create(
		ray_origin,
		ray_end
	)

	if player_body != null:
		query.exclude = [player_body.get_rid()]

	return get_world_3d().direct_space_state.intersect_ray(query)


# Same check as the swing: only stone obstacles break
func get_action(target: Dictionary) -> String:
	if target.is_empty() or not target.collider is StaticBody3D:
		return ""

	if _is_breakable(target.collider.get_parent()):
		return "Break"

	return ""


func _on_animation_finished(_anim_name: String) -> void:
	$CollisionPolygon3D.set_deferred("disabled", true)
