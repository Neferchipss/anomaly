extends Node3D
## Proof pictures for #2021: the hero shot held at `time_s`, seen through its own camera.

@export var time_s: float = 0.0

var _shot: Node3D


func _ready() -> void:
	# The last picture's stage must be gone, or the shot takes the arena's sky for present.
	await get_tree().process_frame
	await get_tree().process_frame
	_shot = (load("res://enemies/jackal_pouncer/hero_shot.tscn") as PackedScene).instantiate()
	add_child(_shot)
	var player: AnimationPlayer = _shot.get_node("AnimationPlayer")
	player.play(&"hero")
	player.seek(time_s, true)
	player.pause()


func _process(_delta: float) -> void:
	if _shot != null:
		(_shot.get_node("Shot") as Camera3D).make_current()
