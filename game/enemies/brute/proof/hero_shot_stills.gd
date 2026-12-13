extends Node3D
## Proof for #2023: each instance shows the Brute's hero shot held at the next of four moments, through its
## own camera. Spawned once per shot by the screenshot rig (`tools/shots/task-2023.json`).

const SHOT := preload("res://enemies/brute/hero_shot.tscn")
const TIMES: Array[float] = [0.75, 1.4, 3.02, 5.0]

static var _next := 0

var _camera: Camera3D


func _ready() -> void:
	var time: float = TIMES[_next % TIMES.size()]
	_next += 1
	var shot: Node3D = SHOT.instantiate()
	add_child(shot)
	var anim := shot.get_node(^"AnimationPlayer") as AnimationPlayer
	anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	anim.play(&"hero")
	anim.seek(time, true, true)
	_camera = shot.get_node(^"Shot") as Camera3D


func _process(_delta: float) -> void:
	_camera.make_current()
