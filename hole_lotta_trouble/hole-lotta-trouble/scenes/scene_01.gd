extends Control


func _ready() -> void:
	var has_save: bool = SaveManager.has_save_file()
	$VBoxContainer/ContinueButton.disabled = not has_save
	%LoadButton.disabled = not has_save


# Named saves and the autosave are kept, the new run only overwrites them when saved
func _on_new_game_button_pressed() -> void:
	SaveManager.clear_pending()
	SceneManager.change_scene("res://scenes/scene_03.tscn")


func _on_continue_button_pressed() -> void:
	var slot: String = SaveManager.latest_slot()
	if slot == "":
		return

	SaveManager.set_pending_slot(slot)
	SceneManager.change_scene("res://scenes/scene_03.tscn")


func _on_load_button_pressed() -> void:
	$SavesMenu.open_load()


func _on_settings_button_pressed() -> void:
	SceneManager.show_settings()


func _on_quit_game_button_pressed() -> void:
	get_tree().root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST)
	get_tree().quit()
