extends CanvasLayer


func set_health_label(health: int):
	$HealthPanel/HealthLabel.text = "Health: %d" % health


func set_hole_fill_percent_label(fill_percent: int):
	$HoleFilledPanel/HoleFilledLabel.text = "Hole Filled: %d%%" % fill_percent


func set_tool_label(tool_name: String):
	$ToolPanel/ToolLabel.text = tool_name
