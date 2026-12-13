extends Node3D
## Proof rig for #1950: an assembled level seen from the screenshot rig's camera, with the (frozen, so no
## arena triggers) player kept under it because section streaming only draws the pieces around the player.

@export_file("*.tscn") var level_path: String = ""

var _player: Node3D = null


func _ready() -> void:
	var rig_camera: Camera3D = get_viewport().get_camera_3d()
	var level: Node = (load(level_path) as PackedScene).instantiate()
	add_child(level)
	_player = level.get_node("Player") as Node3D
	_player.process_mode = Node.PROCESS_MODE_DISABLED
	_player.visible = false
	(level.get_node("HUD") as CanvasLayer).visible = false
	if rig_camera != null:
		rig_camera.make_current()


func _process(_delta: float) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam != null:
		_player.global_position = cam.global_position + Vector3.DOWN * 1.7
