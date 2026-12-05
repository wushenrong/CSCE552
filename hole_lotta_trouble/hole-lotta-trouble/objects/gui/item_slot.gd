class_name ItemSlot
extends PanelContainer
# One hotbar slot: tool icon, or the tool name when there is no icon

const NORMAL_SIZE := Vector2(96, 96)
const SELECTED_SIZE := Vector2(116, 116)
const DIM_COLOR := Color(0.6, 0.6, 0.6)

@export var normal_style: StyleBox
@export var selected_style: StyleBox

var item_name := ""

@onready var _icon: TextureRect = $Icon
@onready var _name_label: Label = $NameLabel


func _ready() -> void:
	set_selected(false)


func set_item(new_item_name: String, icon: Texture2D = null) -> void:
	item_name = new_item_name
	_icon.texture = icon
	# Extra tools without an icon still need to be told apart
	_name_label.text = new_item_name if icon == null else ""


func clear_item() -> void:
	set_item("")


func is_empty() -> bool:
	return item_name.is_empty()


func set_selected(selected: bool) -> void:
	add_theme_stylebox_override("panel", selected_style if selected else normal_style)
	# Containers reset scale, so the selected slot grows through its min size
	custom_minimum_size = SELECTED_SIZE if selected else NORMAL_SIZE
	modulate = Color.WHITE if selected else DIM_COLOR
