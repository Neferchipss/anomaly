class_name FilmLine
extends Resource
## One spoken line. A path, not a stream, so a missing file costs the line only.

@export_file("*.ogg", "*.wav", "*.mp3") var voice_path: String = ""
## Film seconds at which the voice starts.
@export var start: float = 0.0
