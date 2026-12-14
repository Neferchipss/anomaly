extends CanvasLayer
## The launch splash: the DEADPUMP sign in the dark, its letters switching on one by one. It ends after its `Hold` timer, or at once on any key, click or pad button.
## Everything is swallowed while it is up, so nothing reaches the title underneath.

signal finished

## When the first letter comes on, and the gap to each next one (s).
const FIRST_LIT_S := 0.25
const LETTER_GAP_S := 0.14
## Share of the window's width the sign takes (at 16:9 or narrower).
const SIGN_SHARE := 0.72

var _done: bool = false
var _elapsed := 0.0
var _lit := 0

@onready var _view: SubViewport = $Stage/View
@onready var _camera: Camera3D = $Stage/View/Camera
@onready var _sign: Node3D = $Stage/View/Sign


func _ready() -> void:
	($Hold as Timer).timeout.connect(finish)
	_sign.rotation.y = PI
	for i: int in 8:
		_sign.call(&"set_letter_glow", i, 0.0)
	_view.size_changed.connect(_frame)
	_frame()


func _process(delta: float) -> void:
	_elapsed += delta
	while _lit < 8 and _elapsed >= FIRST_LIT_S + LETTER_GAP_S * _lit:
		_sign.call(&"set_letter_glow", _lit, 1.0)
		_lit += 1


## How many letters are on so far.
func lit_letters() -> int:
	return _lit


## Puts the camera square on the letters, at the distance that gives them `SIGN_SHARE` of the width.
func _frame() -> void:
	var box := AABB()
	for i: int in 8:
		var letter := _sign.call(&"letter", i) as MeshInstance3D
		var bounds: AABB = letter.global_transform * letter.get_aabb()
		box = bounds if i == 0 else box.merge(bounds)
	var aspect: float = maxf(float(_view.size.x) / maxf(float(_view.size.y), 1.0), 0.1)
	var half: float = tan(deg_to_rad(_camera.fov * 0.5)) * minf(aspect, 16.0 / 9.0)
	var distance: float = box.size.x / (2.0 * half * SIGN_SHARE)
	var centre: Vector3 = box.get_center()
	_camera.position = centre + Vector3(0.0, -0.25 * box.size.y, distance)
	_camera.look_at(centre + Vector3(0.0, -0.15 * box.size.y, 0.0), Vector3.UP)


func _input(event: InputEvent) -> void:
	get_viewport().set_input_as_handled()
	var press: bool = event is InputEventKey or event is InputEventMouseButton \
			or event is InputEventJoypadButton
	if press and event.is_pressed() and not event.is_echo():
		finish()


func finish() -> void:
	if _done:
		return
	_done = true
	finished.emit()
	queue_free()
