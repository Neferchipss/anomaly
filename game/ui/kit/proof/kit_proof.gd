extends Node3D
## Proof capture only: the kit sheet, driven by the shot camera. x = -1 whole sheet, 0..4 one plate
## state; y = 1 makes every font half as big again; z = window (0 1280x720, 1 1920x1080, 2 2560x1080).

const SHEET := preload("res://ui/kit/kit_sheet.tscn")
const SheetScript := preload("res://ui/kit/kit_sheet.gd")
const SIZES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1080)]

var _sheet: Control
var _shot := Vector3i(-99, -99, -99)


func _ready() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_sheet = SHEET.instantiate()
	layer.add_child(_sheet)


func _process(_delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null or Vector3i(camera.global_position.round()) == _shot:
		return
	_shot = Vector3i(camera.global_position.round())
	get_window().size = SIZES[clampi(_shot.z, 0, 2)]
	_sheet.set(&"text_scale", 1.5 if _shot.y == 1 else 1.0)
	_sheet.set(&"only_state", &"" if _shot.x < 0 else SheetScript.STATES[_shot.x])
