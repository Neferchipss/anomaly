extends Node3D
## Proof scene (#754): a staggered Jackal Claw with the bone-white halo; the weakpoint is the only amber.

const ClawScene := preload("res://enemies/jackal_claw/jackal_claw.tscn")


func _ready() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.12, 0.12, 0.14)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.7, 0.7, 0.75)
	add_child(env)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-45, 30, 0)
	add_child(light)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(20, 20)
	floor_mesh.mesh = plane
	add_child(floor_mesh)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(20.0, 1.0, 20.0)
	shape.shape = box
	shape.position = Vector3(0.0, -0.5, 0.0)
	body.add_child(shape)
	add_child(body)
	var claw := ClawScene.instantiate() as EnemyBase
	claw.set("ai_enabled", false)
	add_child(claw)
	claw.rotation_degrees.y = 180.0
	await get_tree().physics_frame
	claw.apply_stagger(60.0)
