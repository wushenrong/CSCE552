extends Control

# Sent when Back or ESC closes the menu, so the menu under it can refresh its buttons
signal closed

# Set by the PauseMenu before opening save mode, the main menu has no run to save
var game_world: Node = null
var save_mode := false
var selected_slot := "slot_1"

# Each slot row shows its name over a smaller date, so long names and dates fit
const ROW_HEIGHT = 124
const TITLE_FONT_SIZE = 40
const DATE_FONT_SIZE = 28
# Kenney Bold has no ":", "/" or "-", so the slot and date line uses Kenney Future
const DATE_FONT = preload("res://assets/gui/fonts/kenney_future.ttf")
const DATE_ALPHA = 0.75
# Same as the theme's Button content margins, so the text sits like a label's
const ROW_MARGIN_LEFT = 46
const ROW_MARGIN_TOP = 12
const ROW_MARGIN_RIGHT = 34
const ROW_MARGIN_BOTTOM = 8

# Lets only one row look selected in save mode
var slot_group := ButtonGroup.new()
var slot_titles := {"autosave": "Autosave", "slot_1": "Save 1", "slot_2": "Save 2"}


@onready var slot_buttons := {
	"autosave": $VBoxContainer/AutosaveButton,
	"slot_1": $VBoxContainer/Slot1Button,
	"slot_2": $VBoxContainer/Slot2Button,
}


const MONTH_NAMES = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct",
	"Nov", "Dec"]

# Title and date labels inside each slot row, keyed like slot_buttons
var row_labels := {}


func _ready() -> void:
	for slot in slot_buttons:
		slot_buttons[slot].pressed.connect(_on_slot_button_pressed.bind(slot))
		row_labels[slot] = _make_row_labels(slot_buttons[slot])


# Button text is one font size, so the row gets its own two labels instead
func _make_row_labels(button: Button) -> Dictionary:
	button.text = ""
	button.custom_minimum_size.y = ROW_HEIGHT

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_left = ROW_MARGIN_LEFT
	box.offset_top = ROW_MARGIN_TOP
	box.offset_right = -ROW_MARGIN_RIGHT
	box.offset_bottom = -ROW_MARGIN_BOTTOM
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 0)
	button.add_child(box)

	var labels := {}
	for key in ["title", "date"]:
		var label := Label.new()
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.add_theme_constant_override("outline_size", 0)
		if key == "title":
			label.add_theme_font_size_override("font_size", TITLE_FONT_SIZE)
		else:
			label.add_theme_font_size_override("font_size", DATE_FONT_SIZE)
			label.add_theme_font_override("font", DATE_FONT)
		box.add_child(label)
		labels[key] = label

	button.mouse_entered.connect(_color_row.bind(button, labels))
	button.mouse_exited.connect(_color_row.bind(button, labels))
	button.toggled.connect(func(_on): _color_row(button, labels))
	return labels


# Labels don't follow the button's font colors, so they copy them here
func _color_row(button: Button, labels: Dictionary) -> void:
	var color_name := "font_color"
	if button.disabled:
		color_name = "font_disabled_color"
	elif button.is_hovered():
		color_name = "font_hover_color"
	elif button.button_pressed:
		color_name = "font_pressed_color"

	var color: Color = button.get_theme_color(color_name)
	labels["title"].add_theme_color_override("font_color", color)
	labels["date"].add_theme_color_override("font_color", Color(color, DATE_ALPHA))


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

		var labels: Dictionary = row_labels[slot]
		_color_row(button, labels)

		if info.is_empty():
			labels["title"].text = slot_titles[slot]
			labels["date"].text = "Empty"
			continue

		# The name is the big line, the slot only shows under it when it differs,
		# so "Save 1" in Save 1 or an older "Autosave" isn't shown twice
		labels["title"].text = info["name"]
		var details: String = _format_time(info["saved_at"])
		if info["name"] != slot_titles[slot]:
			details = slot_titles[slot] + " - " + details
		labels["date"].text = details


# Saves keep UTC unix time, the player sees their own clock
func _format_time(unix_time: int) -> String:
	var bias: int = Time.get_time_zone_from_system()["bias"]
	var t := Time.get_datetime_dict_from_unix_time(unix_time + bias * 60)

	var hour: int = t["hour"] % 12
	if hour == 0:
		hour = 12

	var am_pm := "AM" if t["hour"] < 12 else "PM"
	var month: String = MONTH_NAMES[t["month"] - 1]
	return "%s %d, %d  %d:%02d %s" % [month, t["day"], t["year"], hour, t["minute"], am_pm]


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
