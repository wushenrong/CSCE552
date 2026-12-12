extends Control


@export var game_world: Node


# Kept so pause_game can undo a "Save failed" message
@onready var save_button_text: String = $VBoxContainer/SaveButton.text


func _input(event: InputEvent) -> void:
	# The SavesMenu, ControlsMenu and TutorialMenu handle ESC themselves while open
	if $SavesMenu.visible or $ControlsMenu.visible or $TutorialMenu.visible:
		return

	if event.is_action_pressed("pause_game"):
		_unpause_game()
		accept_event()


func pause_game() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	get_tree().paused = true
	$VBoxContainer/SaveButton.text = save_button_text
	_refresh_load_button()
	$ControlsMenu.hide()
	$TutorialMenu.hide()
	show()


# A new run has nothing to load until it is saved
func _refresh_load_button() -> void:
	$VBoxContainer/LoadSaveButton.disabled = not SaveManager.has_save_file()


func _unpause_game():
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	get_tree().paused = false
	hide()


func _on_settings_button_pressed() -> void:
	SceneManager.show_settings()


func _on_controls_button_pressed() -> void:
	$ControlsMenu.show()


func _on_tutorial_button_pressed() -> void:
	$TutorialMenu.open()


func _on_load_save_button_pressed() -> void:
	$SavesMenu.open_load()


func _on_save_game_button_pressed() -> void:
	$SavesMenu.game_world = game_world
	$SavesMenu.open_save()


# A save made in the SavesMenu can turn the Load button on
func _on_saves_menu_closed() -> void:
	_refresh_load_button()


# Save & Exit writes the autosave, named saves go through Save Game
func _on_save_button_pressed() -> void:
	# Stay paused so the player can retry instead of losing the run
	if not game_world.save_game():
		$VBoxContainer/SaveButton.text = "Save failed"
		return

	get_tree().paused = false

	SceneManager.change_scene("res://scenes/scene_01.tscn")


func _on_back_button_pressed() -> void:
	_unpause_game()
