extends AudioStreamPlayer

enum BackgroundTrack {
	TOP,
	MIDDLE,
	BOTTOM,
}

const TRACKS = {
	BackgroundTrack.TOP: preload("res://assets/music/theme_top.ogg"),
	BackgroundTrack.MIDDLE: preload("res://assets/music/theme_middle.ogg"),
	BackgroundTrack.BOTTOM: preload("res://assets/music/theme_bottom.ogg"),
}


func change_track(track: BackgroundTrack):
	stream = TRACKS[track]
