extends Control
## Victory screen shown once the hole is filled to the HUD's goal. The game stays
## paused under it until the player keeps digging or leaves for the main menu

signal keep_digging
signal main_menu


func _input(event: InputEvent) -> void:
	# ESC would open the pause menu on top
	if event.is_action_pressed("pause_game") and visible:
		accept_event()


func show_victory_message(fill_percent: int) -> void:
	# Kenney Bold has no percent sign, so it is spelled out
	$FillLabel.text = "The hole is %d percent filled" % fill_percent
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	get_tree().paused = true
	show()


func _on_keep_digging_button_pressed() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	get_tree().paused = false
	hide()
	keep_digging.emit()


func _on_main_menu_button_pressed() -> void:
	main_menu.emit()
