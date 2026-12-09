extends Node3D
## Proof scene (#442): a Herald hangs back behind three cabled Claws with the tether lines visible;
## at physics frame BREAK_FRAME its horn crown is shot off, every cable snaps and the Claws stagger.
## AI is off so the stills are stable; the real rules are covered by test_herald.gd.

const HeraldScene := preload("res://enemies/herald/herald.tscn")
const ClawScene := preload("res://enemies/jackal_claw/jackal_claw.tscn")
const BREAK_FRAME := 80

var _herald: Node3D
var _frame: int = 0


func _ready() -> void:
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

	_herald = HeraldScene.instantiate()
	_herald.set("ai_enabled", false)
	_herald.set("apply_gravity", false)
	_herald.position = Vector3(0.0, 0.0, 12.0)
	_herald.rotation.y = PI
	add_child(_herald)
	var xs: Array[float] = [-3.5, 1.8, 4.2]
	for i: int in 3:
		var claw: Node3D = ClawScene.instantiate()
		claw.set("ai_enabled", false)
		claw.set("apply_gravity", false)
		claw.position = Vector3(xs[i], 0.0, 4.0 + float(i % 2) * 2.0)
		claw.rotation.y = PI
		add_child(claw)
	await get_tree().process_frame
	await get_tree().process_frame
	_herald.call(&"refresh_cables_now")


func _physics_process(_delta: float) -> void:
	_frame += 1
	if (_frame == BREAK_FRAME or _frame == BREAK_FRAME + 6) and _herald != null:
		_herald.call(&"get_crown_hitbox").call(&"hit", 30.0, null)
