extends Node
## #2193 proof: the demo film held on its second shot, with its subtitle. First it runs on the real clock
## (no test clock) and prints how far the music took it, so the run also shows the demo playing.

const PLAYER := preload("res://ui/film/film_player.tscn")
const FILM := preload("res://ui/film/demo/demo_film.tres")
const HOLD_AT := 4.2


func _ready() -> void:
	var player := PLAYER.instantiate() as FilmPlayer
	add_child(player)
	player.play(FILM)
	while player.is_preparing() or player.time < HOLD_AT:
		await get_tree().process_frame
		if not player.playing:
			break
	player.auto_advance = false
	print("FILM held at %.2f s, shot %d, music %.2f s, subtitle '%s', warnings %s" % [player.time, player.index,
			player.music_player().get_playback_position(), player.subtitle_text(), player.warnings])
