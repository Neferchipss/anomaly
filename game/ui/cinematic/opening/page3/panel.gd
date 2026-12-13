extends Node3D
## One live panel of the opening comic. Its AnimationPlayer's `panel` animation drives `clock`, and
## every moving thing is posed from it, so the panel can be paused or seeked.

const Kit := preload("res://ui/cinematic/opening/page3/kit.gd")

@export var clock: float = 0.0:
	set(value):
		clock = value
		if _built:
			_pose(value)

var _built := false
var _breath := 0.0
@onready var shot: Camera3D = $Shot


func _ready() -> void:
	_build()
	_built = true
	_pose(clock)
	shot.make_current()


func _process(delta: float) -> void:
	_breath += delta
	shot.h_offset = sin(_breath * 1.1) * 0.006
	shot.v_offset = sin(_breath * 1.7) * 0.009


func _build() -> void:
	pass


func _pose(_t: float) -> void:
	pass


## 1 as a beat on the panel's sound track lands, dying away after it; 0 before.
static func _hit(t: float, at: float) -> float:
	return exp(-(t - at) * 5.0) if t >= at else 0.0
