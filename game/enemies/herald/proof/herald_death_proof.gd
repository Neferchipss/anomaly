extends Node3D
## Proof scene (#478): a Herald takes a crown kill at KILL_FRAME: the horns burst in ink and sparks,
## then it buckles and topples like a felled tower. Fixed side-on camera.

const HeraldScene := preload("res://enemies/herald/herald.tscn")
const KILL_FRAME := 40

var _herald: Node3D
var _frame: int = 0


func _ready() -> void:
	var floor_body := StaticBody3D.new()
	var fs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(60.0, 1.0, 60.0)
	fs.shape = box
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(fs)
	add_child(floor_body)
	var floor_mi := MeshInstance3D.new()
	var plane := BoxMesh.new()
	plane.size = Vector3(60.0, 0.2, 60.0)
	floor_mi.mesh = plane
	floor_mi.position = Vector3(0.0, -0.1, 0.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.64, 0.59, 0.34)
	floor_mi.material_override = mat
	add_child(floor_mi)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50.0, -30.0, 0.0)
	add_child(sun)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.62, 0.7)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.45, 0.45, 0.5)
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var cam := Camera3D.new()
	cam.fov = 55.0
	add_child(cam)
	cam.position = Vector3(9.0, 3.0, 2.0)
	cam.look_at(Vector3(0.0, 2.2, 0.0))
	_herald = HeraldScene.instantiate()
	_herald.set("ai_enabled", false)
	_herald.set("apply_gravity", false)
	add_child(_herald)


func _physics_process(_delta: float) -> void:
	_frame += 1
	if _frame == KILL_FRAME and is_instance_valid(_herald):
		_herald.get("damageable").call("force_kill", null, true)
