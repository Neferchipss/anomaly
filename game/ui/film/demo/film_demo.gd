extends Node
## Run this scene to see the player on three grey-box shots. Hold any key to skip.

const PLAYER := preload("res://ui/film/film_player.tscn")
const FILM := preload("res://ui/film/demo/demo_film.tres")


func _ready() -> void:
	var player := PLAYER.instantiate() as FilmPlayer
	player.finished.connect(get_tree().quit)
	add_child(player)
	player.play(FILM)
