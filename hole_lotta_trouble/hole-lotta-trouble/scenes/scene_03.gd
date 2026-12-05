extends Node3D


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
		$Player.position = $SpawnPoint.position


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("pause_game"):
		$PauseMenu.pause_game()


# Called by the PauseMenu's Save & Exit button and when the window closes
func save_game() -> bool:
	return SaveManager.save_slot("autosave", _make_run(), "Autosave")


# Called by the SavesMenu's save mode
func save_to_slot(slot: String, save_name: String) -> bool:
	return SaveManager.save_slot(slot, _make_run(), save_name)


func _make_run() -> Dictionary:
	# Later systems (hole, inventory) add their key here
	return {
		# Off the map there is no floor to save on, so the spawn is used
		"player": $Player.get_save_data($SpawnPoint.position),
		"hazards": _get_hazards_save_data(),
	}


func load_game(run: Dictionary) -> void:
	# Only a hand-edited save has no player, the fresh start is kept then
	if run.get("player") is Dictionary:
		$Player.load_save_data(run["player"])

	# Saves from before hazards were saved keep every hazard
	if run.get("hazards") is Dictionary:
		_load_hazards(run["hazards"])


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


func _on_died_message_respawned():
	$Player.respawn($SpawnPoint.position)
