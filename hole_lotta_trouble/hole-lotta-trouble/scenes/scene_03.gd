extends Node3D

# Main menu, opened from the victory screen
const MAIN_MENU_SCENE = "res://scenes/scene_01.tscn"

# The victory screen shows once per run, saved so a loaded run doesn't show it again
var has_won := false


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_game()


# Called after every child is ready, so the saved run can be put back on top of them
func _ready() -> void:
	var run: Dictionary = SaveManager.take_pending_run()

	# New Game clears the pending run, so a run here means Continue or Load was pressed
	if not run.is_empty():
		load_game(run)
	else:
		# A new game starts where respawns do, standing on the ground
		$Player.respawn(_spawn_position())
		_show_intro_tutorial()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("pause_game"):
		$PauseMenu.pause_game()

	# R gets a stuck player out of a soft lock. Health is kept so it is no free
	# heal, and the death screen has its own respawn
	elif event.is_action_pressed("reset_position") and $Player.health > 0:
		$Player.reset_position(_spawn_position())


# Called by the PauseMenu's Save & Exit button and when the window closes
func save_game() -> bool:
	return SaveManager.save_slot("autosave", _make_run(), SaveManager.run_name())


# Called by the SavesMenu's save mode
func save_to_slot(slot: String, save_name: String) -> bool:
	return SaveManager.save_slot(slot, _make_run(), save_name)


func _make_run() -> Dictionary:
	# Later systems (hole, inventory) add their key here
	return {
		# Off the map there is no floor to save on, so the spawn is used
		"player": $Player.get_save_data(_spawn_position()),
		"hazards": _get_hazards_save_data(),
		"fill": $World/FillManager.get_save_data(),
		"terrain": _get_terrain_save_data(),
		"won": has_won,
	}


func load_game(run: Dictionary) -> void:
	# Before the fill loads, since loading a filled hole reaches the goal again
	has_won = run.get("won", false) == true

	# Only a hand-edited save has no player, the fresh start is kept then
	if run.get("player") is Dictionary:
		$Player.load_save_data(run["player"])

	# Saves from before hazards were saved keep every hazard
	if run.get("hazards") is Dictionary:
		_load_hazards(run["hazards"])

	# Saves from before the fill was saved start with an empty hole
	if run.get("fill") is Array:
		$World/FillManager.load_save_data(run["fill"])

	# Saves from before digging was saved start with untouched terrain
	if run.get("terrain") is Dictionary:
		_load_terrain(run["terrain"])


# Diggable terrain meshes (World gives them terrain.gd), keyed by node name
func _get_terrains() -> Array:
	return $World/TerrainDemo.get_children().filter(
		func(node): return node.has_method("get_save_data") and node is MeshInstance3D
	)


func _get_terrain_save_data() -> Dictionary:
	var data := {}

	for terrain in _get_terrains():
		var history: Array = terrain.get_save_data()
		if not history.is_empty():
			data[str(terrain.name)] = history

	return data


func _load_terrain(saved: Dictionary) -> void:
	for terrain in _get_terrains():
		var history = saved.get(str(terrain.name))
		if history is Array:
			terrain.load_save_data(history)


# Hazards placed in the level, found again on load by their path from here
func _get_hazards() -> Array:
	return find_children("*", "RigidBody3D", true, false).filter(
		func(node): return node is Hazard
	)


# JSON has no Transform3D, so each one is stored as a string
func _get_hazards_save_data() -> Dictionary:
	var data := {}

	for hazard in _get_hazards():
		data[str(get_path_to(hazard))] = var_to_str(hazard.global_transform)

	return data


# Runs in _ready, before the first physics frame, so moving a barrel back
# never counts as an impact and sets it off
func _load_hazards(saved: Dictionary) -> void:
	for hazard in _get_hazards():
		var key := str(get_path_to(hazard))

		# An exploded hazard frees itself, so it is missing from the save
		if not saved.has(key):
			hazard.queue_free()
			continue

		var saved_transform = str_to_var(saved[key])
		if saved_transform is Transform3D:
			hazard.global_transform = saved_transform


func _on_player_died() -> void:
	$DiedMessage.show_died_message()


# New games open on the tutorial, paused so nothing happens behind it
func _show_intro_tutorial() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	get_tree().paused = true
	$IntroTutorial.open()


func _on_intro_tutorial_closed() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	get_tree().paused = false


func _on_hud_fill_goal_reached(fill_percent: int) -> void:
	if has_won:
		return

	has_won = true
	$VictoryMessage.show_victory_message(fill_percent)


# Same as the pause menu's Save & Exit, so the won run can be continued
func _on_victory_main_menu() -> void:
	save_game()
	get_tree().paused = false
	SceneManager.change_scene(MAIN_MENU_SCENE)


func _on_died_message_respawned():
	$Player.respawn(_spawn_position())


# The terrain keeps changing, so the player is dropped onto whatever ground is
# under the SpawnPoint instead of using its fixed height
func _spawn_position() -> Vector3:
	return $Player.get_ground_position($SpawnPoint.position, $SpawnPoint.position)
