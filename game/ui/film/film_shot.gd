class_name FilmShot
extends Resource
## One shot of a `FilmScript`: a scene with a `Camera3D` and an `AnimationPlayer` holding an animation `shot`.

## How the picture gets INTO this shot. Fades straddle the cut: out before `start`, in after it.
enum Cut { HARD, FADE_BLACK, FADE_WHITE }

@export_file("*.tscn") var scene_path: String = ""
## Film seconds (the music's clock) at which the picture cuts to this shot.
@export var start: float = 0.0
@export var length: float = 3.0
@export var cut: Cut = Cut.HARD
## The whole fade, half on each side of the cut.
@export var fade_s: float = 0.6
