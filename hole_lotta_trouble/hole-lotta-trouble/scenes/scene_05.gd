extends Control

signal respawned


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("pause_game") and visible:
		accept_event()


func show_died_message():
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	show()


func hide_died_message():
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	respawned.emit()
	hide()
