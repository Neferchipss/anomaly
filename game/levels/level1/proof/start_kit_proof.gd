extends Node3D
## Proof for #1074: the real Level 1 and its HUD, on a fresh save or on a save past the first
## `done_through` levels. Progress is pointed at a throwaway file first, so the capture never touches
## the player's save.

@export var done_through: int = 0

var _camera: Camera3D = null


func _ready() -> void:
	Progress._shared = Progress.new("user://progress_proof_1074.cfg")
	Progress.shared().reset()
	for i: int in done_through:
		Events.level_completed.emit(Progress.LEVELS[i], 60.0)
	var level: Node = (load("res://levels/level1/level_1.tscn") as PackedScene).instantiate()
	add_child(level)
	_camera = level.get_node("Player").find_children("*", "Camera3D", true, false)[0] as Camera3D


func _process(_delta: float) -> void:
	# The screenshot rig makes its own camera current; the shot is the player's view.
	_camera.current = true
