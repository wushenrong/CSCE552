extends Node3D

# Matches the tools' own ranges
const REACH = 5.0

@export var animation_player: AnimationPlayer

var tool_changed: Signal

var tools: Array[Tool] = []
var current_tool_index: int = 0
# Seconds left before each tool can be used again, keyed by tool. Each tool
# cools down on its own, so switching tools doesn't skip the wait
var cooldowns := {}


func _ready() -> void:
	for child in get_children():
		if child is Tool:
			child.hide()
			tools.append(child)

	if tools.size() > 0:
		tools[current_tool_index].show()
		tool_changed.emit(tools[current_tool_index].name)


# Hand pauses with the game, so cooldowns wait in the pause menu too
func _process(delta: float) -> void:
	for tool_node in cooldowns:
		cooldowns[tool_node] = maxf(cooldowns[tool_node] - delta, 0.0)

	# Holding the use button keeps digging, mining or filling each cooldown
	if Input.is_action_pressed("use_item") and owner.health > 0:
		var held: Tool = get_current_tool()
		if held != null and held.repeat_on_hold:
			_try_use()


# 1 just after a use, down to 0 when the tool is ready, for the hotbar overlay
func get_cooldown_ratio(index: int) -> float:
	if index < 0 or index >= tools.size():
		return 0.0

	var tool_node: Tool = tools[index]
	if tool_node.cooldown_time <= 0.0:
		return 0.0

	return cooldowns.get(tool_node, 0.0) / tool_node.cooldown_time


func _unhandled_input(event: InputEvent) -> void:
	# The death screen leaves the game running, so a dead player can't use tools
	if owner.health <= 0:
		return

	# Shift along the hotbar: F or scroll up goes left, G or scroll down goes right
	if event.is_action_pressed("tool_previous"):
		_shift_tool(-1)

	elif event.is_action_pressed("tool_next"):
		_shift_tool(1)

	# Use the currently equipped item
	elif event.is_action_pressed("use_item"):
		_try_use()

	# # Deposit material with the fill nozzle
	# elif event.is_action_pressed("deposit_material"):
	# 	if tools[current_tool_index] is:
	# 		print("Deposit button pressed")
	# 		fill_nozzle.use()


# Uses the tool in hand unless it is still cooling down from the last use
func _try_use() -> void:
	if tools.is_empty():
		return

	var current_tool: Tool = tools[current_tool_index]

	if cooldowns.get(current_tool, 0.0) > 0.0:
		return

	current_tool.use(animation_player)
	cooldowns[current_tool] = current_tool.cooldown_time


# Wraps around at either end of the hotbar
func _shift_tool(step: int) -> void:
	if tools.is_empty():
		return

	tools[current_tool_index].hide()
	current_tool_index = posmod(current_tool_index + step, tools.size())
	tools[current_tool_index].show()
	tool_changed.emit(tools[current_tool_index].name)


# What the screen center points at within reach, used by the HUD and the
# Ladder. Empty when nothing is in reach
func get_target() -> Dictionary:
	var camera: Camera3D = get_parent()
	var screen_center := get_viewport().get_visible_rect().size / 2.0
	var from := camera.project_ray_origin(screen_center)
	var to := from + camera.project_ray_normal(screen_center) * REACH
	var query := PhysicsRayQueryParameters3D.create(from, to)

	# The player and the tools in hand are never the target
	var exclude: Array[RID] = [owner.get_rid()]
	for held_tool in tools:
		exclude.append(held_tool.get_rid())
	query.exclude = exclude

	return get_world_3d().direct_space_state.intersect_ray(query)


func get_current_tool() -> Tool:
	return null if tools.is_empty() else tools[current_tool_index]
