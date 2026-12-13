extends Node3D
## Proof rig for #1774: one level with its (frozen) player kept under the shot camera, because section
## streaming only draws the pieces around the player.

@export_file("*.tscn") var level_path: String = ""

var _player: Node3D = null


func _ready() -> void:
	var level: Node = (load(level_path) as PackedScene).instantiate()
	add_child(level)
	_player = level.get_node("Player") as Node3D
	_player.process_mode = Node.PROCESS_MODE_DISABLED
	_player.visible = false
	var hud := level.get_node_or_null("HUD") as CanvasLayer
	if hud != null:
		hud.visible = false


func _process(_delta: float) -> void:
	# The level's player camera takes over on load, so hand the view back to the rig's camera (the one
	# that is not part of this scene).
	for cam: Node in get_tree().root.find_children("*", "Camera3D", true, false):
		if not is_ancestor_of(cam):
			(cam as Camera3D).make_current()
			_player.global_position = (cam as Camera3D).global_position
			return
