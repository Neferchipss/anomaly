extends Node3D
## Proof scene (#755): a 4-frame strip of a Claw death at 0, 0.1, 0.4 and 0.55 s: hit pose held, then squashing.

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

	var times: Array[float] = [0.0, 0.1, 0.4, 0.55]
	var claws: Array[EnemyBase] = []
	for i: int in times.size():
		var claw := ClawScene.instantiate() as EnemyBase
		claw.set("ai_enabled", false)
		claw.position = Vector3(-3.0 + 2.0 * float(i), 0.0, 0.0)
		add_child(claw)
		claw.rotation_degrees.y = 180.0
		claws.append(claw)
	await get_tree().physics_frame
	for i: int in times.size():
		var claw: EnemyBase = claws[i]
		claw.set_physics_process(false)
		claw.get_damageable().force_kill(null, false)
		var left: float = times[i]
		while left > 0.0:
			var step: float = minf(left, 1.0 / 60.0)
			claw._tick_death_cleanup(step)
			left -= step
