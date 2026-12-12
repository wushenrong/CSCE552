class_name HUD
extends CanvasLayer
# Player HUD: health, hole fill, target info, tool hotbar and damage flash
# (the controls list lives in the pause menu)

# The fill reached win_fill_percentage, sent each time it climbs back over it
signal fill_goal_reached(fill_percent: int)

const HEALTH_HIGH_COLOR := Color(0.45, 0.8, 0.3)
const HEALTH_MEDIUM_COLOR := Color(0.95, 0.75, 0.2)
const HEALTH_LOW_COLOR := Color(0.9, 0.25, 0.2)
const HEALTH_MEDIUM_RATIO = 0.6
const HEALTH_LOW_RATIO = 0.3
const DEFAULT_MAX_HEALTH = 100

const FILL_COLOR := Color(0.85, 0.6, 0.35)
const FILL_WIN_COLOR := Color(1, 0.8, 0.3)
const TEXT_COLOR := Color(1, 0.96, 0.88)

# Target box: whether the tool in hand works on what the player looks at
const USABLE_COLOR := Color(0.55, 0.9, 0.4)
const UNUSABLE_COLOR := Color(0.95, 0.45, 0.35)
const NO_TARGET_COLOR := Color(1, 0.96, 0.88, 0.6)

const FLASH_ALPHA = 1.0
const FLASH_TIME = 0.5

# Keyed by Hand's tool names, lowercase with no spaces ("Fill Nozzle" -> "fillnozzle")
const TOOL_ICONS := {
	"fillnozzle": preload("res://assets/gui/icons/fill_nozzle.png"),
	"flashlight": preload("res://assets/gui/icons/flashlight.png"),
	"shovel": preload("res://assets/gui/icons/shovel.png"),
	"pickaxe": preload("res://assets/gui/icons/pickaxe.png"),
	"ladder": preload("res://assets/gui/icons/ladder.png"),
}

@export var player: Node
@export var slot_count := 5
@export_range(0.0, 100.0) var win_fill_percentage := 90.0

var selected_slot := -1
var max_health: int = DEFAULT_MAX_HEALTH

var _slots: Array[ItemSlot] = []
var _tools: Array = []
var _hand: Node = null
var _last_health := -1.0
var _flash_enabled := false
var _flash_tween: Tween
var _goal_reached := false

@onready var _health_bar: ProgressBar = %HealthBar
@onready var _health_label: Label = %HealthLabel
@onready var _fill_bar: ProgressBar = %FillBar
@onready var _fill_label: Label = %FillLabel
@onready var _win_marker: Control = %WinMarker
@onready var _item_slots: HBoxContainer = %ItemSlots
@onready var _selected_item_label: Label = %SelectedItemLabel
@onready var _damage_flash: Control = %DamageFlash
@onready var _target_label: Label = %TargetLabel
@onready var _action_label: Label = %ActionLabel


func _ready() -> void:
	# Own copies so tinting never edits a shared resource
	for bar in [_health_bar, _fill_bar]:
		var fill := bar.get_theme_stylebox("fill").duplicate() as StyleBox
		bar.add_theme_stylebox_override("fill", fill)

	var hand: Node = null

	if player:
		hand = player.get_node_or_null("%Hand")

	if hand:
		_tools = hand.tools
		_hand = hand

	# Hand can hold more tools than the default slot count
	for i in maxi(slot_count, _tools.size()):
		var slot: ItemSlot = preload("res://objects/gui/item_slot.tscn").instantiate()
		_item_slots.add_child(slot)
		_slots.append(slot)

	_win_marker.anchor_left = win_fill_percentage / 100.0
	_win_marker.anchor_right = _win_marker.anchor_left
	_damage_flash.modulate.a = 0.0

	set_fill_percentage(0.0)
	select_slot(0)
	_load_player(hand)

	# Health set during the first frame (e.g. a save load) should not flash
	await get_tree().process_frame
	_flash_enabled = true


func _process(_delta: float) -> void:
	_update_target()
	_update_cooldowns()


# Team entry points, wired in scene_03.tscn


func set_health_label(health: int) -> void:
	set_health(health, max_health)


func set_hole_fill_percent_label(fill_percent: float) -> void:
	set_fill_percentage(fill_percent)


func set_tool_label(tool_name: String) -> void:
	for i in _tools.size():
		if _tools[i].name == tool_name:
			select_slot(i)
			return

	# Not one of Hand's tools, so just show the name
	_selected_item_label.text = tool_name


# Reference API


# Updates the health bar and flashes red when health drops
func set_health(current: float, maximum: float) -> void:
	_health_bar.max_value = maximum
	_health_bar.value = current
	_health_label.text = "%d / %d" % [ceili(current), ceili(maximum)]

	var ratio := current / maximum if maximum > 0.0 else 0.0
	var color := HEALTH_HIGH_COLOR

	if ratio <= HEALTH_LOW_RATIO:
		color = HEALTH_LOW_COLOR
	elif ratio <= HEALTH_MEDIUM_RATIO:
		color = HEALTH_MEDIUM_COLOR

	_set_bar_color(_health_bar, color)

	if _flash_enabled and _last_health >= 0.0 and current < _last_health:
		flash_damage()

	_last_health = current


# Hole fill from 0 to 100
func set_fill_percentage(percentage: float) -> void:
	percentage = clampf(percentage, 0.0, 100.0)

	_fill_bar.value = percentage
	_fill_label.text = "Hole Filled: %d%%" % floori(percentage)

	var won := percentage >= win_fill_percentage
	if won and not _goal_reached:
		fill_goal_reached.emit(floori(percentage))
	_goal_reached = won

	_set_bar_color(_fill_bar, FILL_WIN_COLOR if won else FILL_COLOR)
	_fill_label.add_theme_color_override("font_color", FILL_WIN_COLOR if won else TEXT_COLOR)


# Each item is a String or a Dictionary with "name" and optional "icon"
func set_items(items: Array) -> void:
	for i in _slots.size():
		if i >= items.size():
			_slots[i].clear_item()
		elif items[i] is Dictionary:
			_slots[i].set_item(items[i].get("name", ""), items[i].get("icon"))
		else:
			_slots[i].set_item(str(items[i]))

	_update_selected_item_label()


func set_slot_item(index: int, item_name: String, icon: Texture2D = null) -> void:
	if index < 0 or index >= _slots.size():
		return

	_slots[index].set_item(item_name, icon)
	_update_selected_item_label()


func select_slot(index: int) -> void:
	if index < 0 or index >= _slots.size():
		return

	if selected_slot >= 0 and selected_slot < _slots.size():
		_slots[selected_slot].set_selected(false)

	selected_slot = index
	_slots[selected_slot].set_selected(true)
	_update_selected_item_label()


# Red edge vignette that fades out, so the screen center stays clear
func flash_damage() -> void:
	if _flash_tween:
		_flash_tween.kill()

	_damage_flash.modulate.a = FLASH_ALPHA
	_flash_tween = create_tween()
	_flash_tween.tween_property(_damage_flash, "modulate:a", 0.0, FLASH_TIME)


# Reads max health and tools straight from the player
func _load_player(hand: Node) -> void:
	if player == null:
		return

	max_health = player.MAX_HEALTH

	if hand:
		var items := []

		for tool_node in _tools:
			var tool_name := str(tool_node.name)
			var icon = TOOL_ICONS.get(tool_name.replace(" ", "").to_lower())
			items.append({"name": tool_name.capitalize(), "icon": icon})

		set_items(items)
		# Hand emits its first tool_changed before Player connects it
		select_slot(hand.current_tool_index)

	set_health(player.health, max_health)


# Slots follow Hand's tool order, so slot i shows tool i's cooldown
func _update_cooldowns() -> void:
	if _hand == null:
		return

	for i in mini(_slots.size(), _tools.size()):
		_slots[i].set_cooldown(_hand.get_cooldown_ratio(i))


# Names what the screen center points at and what the tool in hand would do
func _update_target() -> void:
	if _hand == null:
		return

	var target: Dictionary = _hand.get_target()

	if target.is_empty():
		_target_label.text = "Nothing in reach"
		_target_label.add_theme_color_override("font_color", NO_TARGET_COLOR)
	else:
		_target_label.text = Tool.get_target_name(target.collider)
		_target_label.add_theme_color_override("font_color", TEXT_COLOR)

	var held: Tool = _hand.get_current_tool()

	if held == null:
		_action_label.text = ""
		return

	var action := held.get_action(target)
	var tool_name := str(held.name).capitalize()

	if action:
		_action_label.text = "%s: %s" % [tool_name, action]
		_action_label.add_theme_color_override("font_color", USABLE_COLOR)
	else:
		_action_label.text = "%s: Can't Use" % tool_name
		_action_label.add_theme_color_override("font_color", UNUSABLE_COLOR)


func _update_selected_item_label() -> void:
	if selected_slot < 0 or selected_slot >= _slots.size():
		_selected_item_label.text = ""
		return

	_selected_item_label.text = _slots[selected_slot].item_name


func _set_bar_color(bar: ProgressBar, color: Color) -> void:
	var fill := bar.get_theme_stylebox("fill") as StyleBoxTexture

	if fill:
		fill.modulate_color = color
