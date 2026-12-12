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
# Dark cover that drains from top to bottom while the tool cools down
@onready var _cooldown_cover: Control = $Cooldown/Cover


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


# 1 covers the whole icon, 0 hides the cover
func set_cooldown(ratio: float) -> void:
	_cooldown_cover.visible = ratio > 0.0
	_cooldown_cover.anchor_top = 1.0 - clampf(ratio, 0.0, 1.0)
