class_name FilmScript
extends Resource
## A short film of 3D shots, played by `FilmPlayer`. All times are film seconds, counted on the music.

## In playing order, `start` rising.
@export var shots: Array[FilmShot] = []
@export_file("*.ogg", "*.wav", "*.mp3") var music_path: String = ""
## Effects, as long as the film; played with the music, on the SFX bus.
@export_file("*.ogg", "*.wav", "*.mp3") var sfx_path: String = ""
@export var lines: Array[FilmLine] = []
@export var subtitles: Array[FilmSubtitle] = []
## The fade out at the very end. Keep `HARD` when the game takes over from the last camera.
@export var end_cut: FilmShot.Cut = FilmShot.Cut.HARD
@export var end_fade_s: float = 0.6


func total_duration() -> float:
	var end: float = 0.0
	for shot: FilmShot in shots:
		end = maxf(end, shot.start + shot.length)
	return end
