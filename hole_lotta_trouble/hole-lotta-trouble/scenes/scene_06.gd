extends Control


# Sent when Back or ESC closes the menu, so the menu under it can refresh its buttons
signal closed


# Set by the PauseMenu before opening save mode, the main menu has no run to save
var game_world: Node = null
var save_mode := false
var selected_slot := "slot_1"

# Lets only one row look selected in save mode
var slot_group := ButtonGroup.new()
var slot_titles := {"autosave": "Autosave", "slot_1": "Save 1", "slot_2": "Save 2"}


@onready var slot_buttons := {
	"autosave": $VBoxContainer/AutosaveButton,
	"slot_1": $VBoxContainer/Slot1Button,
	"slot_2": $VBoxContainer/Slot2Button,
}


func _ready() -> void:
	for slot in slot_buttons:
		slot_buttons[slot].pressed.connect(_on_slot_button_pressed.bind(slot))


# Children get input before the PauseMenu, so ESC closes this menu and not the pause menu
func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("pause_game"):
		_close()
		accept_event()


func open_load() -> void:
	save_mode = false
	$TitleLabel.text = "Load Game"
	_open()


func open_save() -> void:
	save_mode = true
	$TitleLabel.text = "Save Game"

	# Start on the slot this run came from, else the first empty one
	selected_slot = "slot_1"
	if SaveManager.current_slot != "":
		selected_slot = SaveManager.current_slot
	elif not SaveManager.slot_info("slot_1").is_empty() \
			and SaveManager.slot_info("slot_2").is_empty():
		selected_slot = "slot_2"

	_open()
	_select_slot(selected_slot)


func _open() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	$VBoxContainer/StatusLabel.text = ""
	# The autosave is written by Save & Exit and on window close, so it can't be picked here
	$VBoxContainer/AutosaveButton.visible = not save_mode
	$VBoxContainer/NameContainer.visible = save_mode
	$VBoxContainer/StatusLabel.visible = save_mode
	_refresh_rows()
	show()


func _close() -> void:
	hide()
	closed.emit()


func _refresh_rows() -> void:
	for slot in slot_buttons:
		var button: Button = slot_buttons[slot]
		var info: Dictionary = SaveManager.slot_info(slot)

		# In save mode the rows only pick a slot, so empty ones stay usable
		button.button_group = slot_group if save_mode else null
		button.button_pressed = false
		button.toggle_mode = save_mode
		button.disabled = info.is_empty() and not save_mode

		if info.is_empty():
			button.text = "%s: Empty" % slot_titles[slot]
			continue

		# The autosave is always called "Autosave", so its name isn't shown twice
		var title: String = slot_titles[slot]
		if info["name"] != title:
			title += ": " + info["name"]
		button.text = title + "\n" + _format_time(info["saved_at"])


# Saves keep UTC unix time, the player sees their own clock
func _format_time(unix_time: int) -> String:
	var bias: int = Time.get_time_zone_from_system()["bias"]
	var t := Time.get_datetime_dict_from_unix_time(unix_time + bias * 60)

	var hour: int = t["hour"] % 12
	if hour == 0:
		hour = 12

	var am_pm := "AM" if t["hour"] < 12 else "PM"
	return "%d/%d/%d %d:%02d %s" % [t["month"], t["day"], t["year"], hour, t["minute"], am_pm]


func _select_slot(slot: String) -> void:
	selected_slot = slot
	slot_buttons[slot].button_pressed = true

	var info: Dictionary = SaveManager.slot_info(slot)
	if not info.is_empty():
		$VBoxContainer/NameContainer/NameEdit.text = info["name"]
	elif SaveManager.current_name != "":
		$VBoxContainer/NameContainer/NameEdit.text = SaveManager.current_name
	else:
		$VBoxContainer/NameContainer/NameEdit.text = slot_titles[slot]


func _on_slot_button_pressed(slot: String) -> void:
	if save_mode:
		_select_slot(slot)
		return

	SaveManager.set_pending_slot(slot)
	# SceneManager doesn't unpause, the new world would start frozen
	get_tree().paused = false
	SceneManager.change_scene("res://scenes/scene_03.tscn")


func _on_save_button_pressed() -> void:
	var save_name: String = $VBoxContainer/NameContainer/NameEdit.text.strip_edges()
	if save_name == "":
		save_name = slot_titles[selected_slot]

	# Overwriting a filled slot just replaces it
	if game_world != null and game_world.save_to_slot(selected_slot, save_name):
		$VBoxContainer/StatusLabel.text = "Saved"
	else:
		$VBoxContainer/StatusLabel.text = "Save failed"

	_refresh_rows()
	_select_slot(selected_slot)


func _on_name_edit_text_submitted(_new_text: String) -> void:
	_on_save_button_pressed()


func _on_back_button_pressed() -> void:
	_close()
