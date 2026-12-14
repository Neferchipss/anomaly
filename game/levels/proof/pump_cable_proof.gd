extends Node3D
## Proof rig for #2138, one screenshot run for every level. The rig camera's x carries what to show:
## x = real x + level * 10000 + strip_frame * 1000. A strip frame above 0 holds the beat still at
## STRIP_START_S + (frame - 1) * STRIP_STEP_S, so a swell can be seen passing.

const LEVELS: Array[String] = [
	"res://levels/level1/level_1.tscn", "res://levels/level2/level_2.tscn",
	"res://levels/level3/level_3.tscn",
]
## Chosen so one swell crosses the side-on strip view, towards the start of the level.
const STRIP_START_S := 1.89
const STRIP_STEP_S := 0.19

var _level: Node = null
var _index: int = -1
var _frame: int = 0


func _ready() -> void:
	process_priority = 100


func _process(_delta: float) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	if cam.global_position.x > 5000.0:
		var index: int = roundi(cam.global_position.x / 10000.0)
		var rest: float = cam.global_position.x - index * 10000.0
		_frame = roundi(rest / 1000.0)
		cam.global_position.x = rest - _frame * 1000.0
		_load(index - 1)
		cam.make_current()
	if _level == null:
		return
	var player := _level.get_node("Player") as Node3D
	player.global_position = cam.global_position + Vector3.DOWN * 1.7
	if _frame > 0:
		PumpCable.shared_material().set_shader_parameter(&"beat_time",
				fposmod(STRIP_START_S + (_frame - 1) * STRIP_STEP_S, PumpCable.BEAT_PERIOD_S))


func _load(index: int) -> void:
	if index == _index:
		return
	if _level != null:
		remove_child(_level)
		_level.free()
	_index = index
	_level = (load(LEVELS[index]) as PackedScene).instantiate()
	add_child(_level)
	var player := _level.get_node("Player") as Node3D
	player.process_mode = Node.PROCESS_MODE_DISABLED
	player.visible = false
	(_level.get_node("HUD") as CanvasLayer).visible = false
