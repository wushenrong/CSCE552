extends Control


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("pause_game"):
		accept_event()


func _on_back_button_pressed() -> void:
	SettingsManager.save_settings()
	get_tree().root.remove_child(self)
