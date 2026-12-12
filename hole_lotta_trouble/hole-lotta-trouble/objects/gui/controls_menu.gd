extends Control
## Controls page opened from the pause menu, lists every key and mouse input

# Sent when Back or ESC closes the page
signal closed


# Children get input before the PauseMenu, so ESC closes this page and not the pause menu
func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("pause_game"):
		close()
		accept_event()


func close() -> void:
	hide()
	closed.emit()
