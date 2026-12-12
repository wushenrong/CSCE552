extends Tool

@onready var light: SpotLight3D = $SpotLight3D


func use(animation_player: AnimationPlayer) -> void:
	super(animation_player)

	if not light.visible:
		light.show()
		$FlashlightSFX/FlashlightOn.play()
	else:
		light.hide()
		$FlashlightSFX/FlashlightOff.play()


# Works anywhere, so the target doesn't matter
func get_action(_target: Dictionary) -> String:
	return "Turn Off" if light.visible else "Turn On"
