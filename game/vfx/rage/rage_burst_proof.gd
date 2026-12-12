extends Node3D
## Proof arena for the Rage Burst shockwave (#1150): a floor, a stand-in player, four Jackal Claws around
## it, an amber weakpoint marker and a cyan parry marker. The screenshot rig holds an action to pick the
## frozen frame: `dash` = 0.05 s, `jump` = 0.15 s, `mode_rifle` = 0.5 s (see `game/tools/shots/task-1150.json`).

const BurstScene := preload("res://vfx/rage/rage_burst_vfx.tscn")
const CLAW_SCENE := "res://enemies/jackal_claw/jackal_claw.tscn"
const RADIUS_M := 8.0

var _fx: RageBurstVfx = null


func _ready() -> void:
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(60.0, 60.0)
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color("#6b5f52")
	plane.material = floor_mat
	floor_mesh.mesh = plane
	add_child(floor_mesh)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55.0, 35.0, 0.0)
	add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#d9a066")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("#b8a58c")
	add_child(env)
	_stand_in(Vector3.ZERO, Color("#3a3a46"), Vector3(0.7, 1.8, 0.7))
	_stand_in(Vector3(-1.4, 1.6, -1.2), Color("#ffb21f"), Vector3(0.35, 0.35, 0.35), true)
	_stand_in(Vector3(1.4, 1.6, -1.2), Color("#36f0ff"), Vector3(0.35, 0.35, 0.35), true)
	if ResourceLoader.exists(CLAW_SCENE):
		var scene := load(CLAW_SCENE) as PackedScene
		for i: int in 4:
			var claw := scene.instantiate() as Node3D
			claw.process_mode = Node.PROCESS_MODE_DISABLED
			add_child(claw)
			var a: float = float(i) / 4.0 * TAU + 0.6
			claw.position = Vector3(cos(a), 0.0, sin(a)) * 3.2
			claw.rotation.y = -a + PI * 0.5


func _process(_delta: float) -> void:
	var age: float = -1.0
	if Input.is_action_just_pressed(&"dash"):
		age = 0.05
	elif Input.is_action_just_pressed(&"jump"):
		age = 0.15
	elif Input.is_action_just_pressed(&"mode_rifle"):
		age = 0.5
	if age < 0.0:
		return
	if is_instance_valid(_fx):
		_fx.free()
	_fx = BurstScene.instantiate() as RageBurstVfx
	add_child(_fx)
	_fx.global_position = Vector3(0.0, 1.0, 0.0)
	_fx.play(RADIUS_M)
	_fx.set_process(false)
	_fx.step(age)


func _stand_in(at: Vector3, color: Color, size: Vector3, glow: bool = false) -> void:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	if glow:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	box.material = mat
	mi.mesh = box
	mi.position = at + Vector3(0.0, size.y * 0.5 if not glow else 0.0, 0.0)
	add_child(mi)
