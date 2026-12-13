extends Node3D
## Proof driver: one opening panel held at `time` seconds, seen through its own Shot camera.

@export_file("*.tscn") var panel_path := ""
@export var time := 0.0

var _panel: Node3D


func _ready() -> void:
	_panel = (load(panel_path) as PackedScene).instantiate()
	add_child(_panel)
	var player := _panel.get_node(^"AnimationPlayer") as AnimationPlayer
	player.play(&"panel")
	player.seek(time, true)
	player.pause()


func _process(_delta: float) -> void:
	(_panel.get_node(^"Shot") as Camera3D).make_current()
