extends Node3D
## Proof rig for #1950: an assembled level seen from the screenshot rig's camera, with the (frozen, so no
## arena triggers) player kept under it because section streaming only draws the pieces around the player.

@export_file("*.tscn") var level_path: String = ""
## #2065: freeze the wreck's heartbeat this many seconds after a beat (negative: let it run).
@export var freeze_pulse_at_s: float = -1.0

var _player: Node3D = null


func _ready() -> void:
	var rig_camera: Camera3D = get_viewport().get_camera_3d()
	var level: Node = (load(level_path) as PackedScene).instantiate()
	add_child(level)
	var wreck: Node = level.get_node_or_null("WreckBackdrop")
	if freeze_pulse_at_s >= 0.0 and wreck != null:
		wreck.set("_alive", false)
		wreck.call("_show_glow", wreck.call("pulse_at", freeze_pulse_at_s))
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
