extends Area3D


func play_sfx(pos: Vector3):
	position = pos
	$AudioStreamPlayer3D.play()


func _on_audio_stream_player_3d_finished() -> void:
	queue_free()
