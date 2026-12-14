extends Node3D
## Base of the #2200 film shots. The `shot` animation drives `t` (seconds into the shot); everything on screen
## is worked out from it, so nothing moves before `shot` plays. `_build` makes the set, `_show` poses it.

const Kit := preload("res://levels/cinematics/film/s05_kit.gd")
const COMPOSITOR := preload("res://shaders/comic/comic_compositor.tres")

@export var t: float = 0.0:
	set(value):
		var step: float = maxf(0.0, value - t)
		t = value
		if _built:
			_show(value, step)

var camera: Camera3D
var _built: bool = false


func _ready() -> void:
	if _built:
		return
	camera = $Camera as Camera3D
	camera.compositor = COMPOSITOR
	_build()
	_built = true
	_show(t, 0.0)


func _build() -> void:
	pass


func _show(_time: float, _step: float) -> void:
	pass


func aim(from: Vector3, at: Vector3, fov: float) -> void:
	camera.position = from
	camera.look_at_from_position(global_transform * from, global_transform * at, Vector3.UP)
	camera.fov = fov
