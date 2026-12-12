extends Node3D
## Proof scene for #714: a satchel pickup is taken, hidden, then pops back. Frame-driven so the
## screenshot rig sees: available (~f30), hidden (~f60), popping back (~f74).

const TAKE_FRAME := 40
const RESTORE_FRAME := 70

var _frame: int = 0
var _pickup: Node


func _ready() -> void:
	_pickup = (load("res://pickups/satchel_pickup.tscn") as PackedScene).instantiate()
	add_child(_pickup)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.12, 0.13, 0.16)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.8, 0.8, 0.85)
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	add_child(sun)


func _physics_process(_delta: float) -> void:
	_frame += 1
	if _frame == TAKE_FRAME:
		_pickup.call(&"_hide_for_respawn", 20.0)
	elif _frame == RESTORE_FRAME:
		_pickup.call(&"tick_respawn", 20.1)
