extends NinePatchRect
# Wooden frame drawn behind a menu's buttons. It follows the visible children of
# `target` every frame, so it fits menus whose rows show and hide (Load vs Save)

# Space between the frame's edge and the buttons inside it
@export var padding: Vector2 = Vector2(48, 40)
@export var target: Control


func _process(_delta: float) -> void:
	var bounds := Rect2()
	var found := false

	for child in target.get_children():
		if child is Control and child.visible:
			var rect: Rect2 = child.get_global_rect()
			bounds = rect if not found else bounds.merge(rect)
			found = true

	visible = found
	if found:
		global_position = bounds.position - padding
		size = bounds.size + padding * 2.0
