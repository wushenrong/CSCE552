extends Control
## Tutorial pages on the goal, each tool, the dangers and where to find the
## controls. Shown when a new game starts and from the pause menu's Tutorial button

# Sent when the last page is finished, Skip is pressed or ESC closes it
signal closed

# Kenney Bold has no colon, slash, dash or percent sign, so the text avoids them
const ICON_SIZE := Vector2(96, 96)
const ROW_ICON_SIZE := Vector2(48, 48)
const ROW_NAME_WIDTH = 300
const ROW_FONT_SIZE = 28
# Room for five lines of text on icon pages, so every page's frame is the same
# size. A tool list page is about as tall already, so its text takes what it needs
const BODY_MIN_HEIGHT = 252
# Each page has a big icon row or a list of icon rows, then the text under it
const PAGES = [
	{
		"title": "Your Goal",
		"icons": [preload("res://assets/gui/icons/hole_fill.png")],
		"text": "A giant cave has opened under the ground. Fill it with dirt! "
			+ "The Hole Filled bar shows your progress. Reach the star to win.",
	},
	{
		"title": "Your Tools",
		"rows": [
			[preload("res://assets/gui/icons/fill_nozzle.png"), "Fill Nozzle", "Sprays dirt"],
			[preload("res://assets/gui/icons/shovel.png"), "Shovel", "Digs dirt back out"],
			[preload("res://assets/gui/icons/pickaxe.png"), "Pickaxe", "Smashes rocks"],
			[preload("res://assets/gui/icons/flashlight.png"), "Flashlight", "Lights the dark"],
			[preload("res://assets/gui/icons/ladder.png"), "Ladder", "Place it and climb"],
		],
		"text": "Switch with F, G or the wheel. Click or hold to use.",
	},
	{
		"title": "Stay Safe",
		"icons": [preload("res://assets/gui/icons/heart.png")],
		"text": "Barrels explode when hit hard. Long falls hurt, but health comes "
			+ "back over time. Stuck? Press R to return to the start.",
	},
	{
		"title": "Controls",
		"icons": [preload("res://assets/gui/prompts/key_escape.png")],
		"text": "Press ESC at any time to pause. Pick Controls to see every key, "
			+ "or Tutorial to read this again.",
	},
]

# Next becomes this on the last page
@export var finish_text := "Done"

var page := 0

@onready var _title_label: Label = $TitleLabel
@onready var _icons: HBoxContainer = $VBoxContainer/Icons
@onready var _rows: VBoxContainer = $VBoxContainer/Rows
@onready var _body_label: Label = $VBoxContainer/BodyLabel
@onready var _page_label: Label = $VBoxContainer/PageLabel
@onready var _back_button: Button = $VBoxContainer/Buttons/BackButton
@onready var _skip_button: Button = $VBoxContainer/Buttons/SkipButton
@onready var _next_button: Button = $VBoxContainer/Buttons/NextButton


# Children get input before the PauseMenu, so ESC closes this and not the pause menu
func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("pause_game"):
		close()
		accept_event()


func open() -> void:
	page = 0
	_show_page()
	show()


func close() -> void:
	hide()
	closed.emit()


func _show_page() -> void:
	var info: Dictionary = PAGES[page]
	var last := page == PAGES.size() - 1

	_title_label.text = info["title"]
	for old in _icons.get_children() + _rows.get_children():
		old.queue_free()

	for texture in info.get("icons", []):
		_icons.add_child(_make_icon(texture, ICON_SIZE))

	# Icon, tool name, then what it does, lined up in columns
	for row in info.get("rows", []):
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 24)
		line.add_child(_make_icon(row[0], ROW_ICON_SIZE))
		var tool_name := _make_label(row[1])
		tool_name.custom_minimum_size.x = ROW_NAME_WIDTH
		line.add_child(tool_name)
		line.add_child(_make_label(row[2]))
		_rows.add_child(line)

	_icons.visible = info.has("icons")
	_rows.visible = info.has("rows")
	_body_label.custom_minimum_size.y = 0.0 if info.has("rows") else BODY_MIN_HEIGHT
	_body_label.text = info["text"]
	_page_label.text = "Page %d of %d" % [page + 1, PAGES.size()]
	_back_button.disabled = page == 0
	_skip_button.visible = not last
	_next_button.text = finish_text if last else "Next"


func _make_icon(texture: Texture2D, icon_size: Vector2) -> TextureRect:
	var icon := TextureRect.new()
	icon.texture = texture
	icon.custom_minimum_size = icon_size
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	return icon


func _make_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", ROW_FONT_SIZE)
	return label


func _on_back_button_pressed() -> void:
	page = maxi(page - 1, 0)
	_show_page()


func _on_next_button_pressed() -> void:
	if page == PAGES.size() - 1:
		close()
		return

	page += 1
	_show_page()
