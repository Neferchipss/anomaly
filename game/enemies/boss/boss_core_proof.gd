extends Node3D
## Proof scene for Task #555: three Cores side by side. Left: petals on. Middle: frozen mid plasma
## tell (cyan). Right: petals dropped, iris open (amber weakpoint). Greybox only, never in a level.

const CoreScene := preload("res://enemies/boss/boss_core.tscn")

var _tell_core: BossCore


func _ready() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.03, 0.03, 0.05)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.5, 0.5, 0.6)
	env.environment.ambient_light_energy = 0.6
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40.0, 30.0, 0.0)
	add_child(sun)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(200.0, 200.0)
	floor_mesh.mesh = plane
	add_child(floor_mesh)
	var player := Node3D.new()
	player.position = Vector3(0.0, 0.0, 30.0)
	add_child(player)
	player.add_to_group(&"player")
	var left: BossCore = CoreScene.instantiate()
	left.position = Vector3(-24.0, 0.0, 0.0)
	add_child(left)
	_tell_core = CoreScene.instantiate()
	add_child(_tell_core)
	var right: BossCore = CoreScene.instantiate()
	right.position = Vector3(24.0, 0.0, 0.0)
	add_child(right)
	right.drop_petals()
	right.open_iris(9999.0)
	_tell_core.attack(&"plasma")


func _physics_process(_delta: float) -> void:
	# hold the tell near its end so the capture catches the full cyan flash
	if is_instance_valid(_tell_core):
		_tell_core.set(&"_state_left", 0.2)
