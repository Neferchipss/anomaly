extends Node3D
## Proof scene (#2042): the Claw swipe's warning at its three moments, one Claw each: the cue (0.55 s to contact), the shared build-up (last 0.2 s) and contact.

const ClawScene := preload("res://enemies/jackal_claw/jackal_claw.tscn")

## Seconds into the swipe's warning; a value past the tell is the strike.
const MOMENTS: Array[float] = [0.1, 0.45, 0.6]
const SPACING_M := 8.0


func _ready() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#3a2a2e")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("#b8a890")
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45.0, 25.0, 0.0)
	add_child(sun)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(30.0, 30.0)
	ground.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#8a6a4a")
	ground.material_override = mat
	add_child(ground)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(30.0, 1.0, 30.0)
	shape.shape = box
	shape.position.y = -0.5
	body.add_child(shape)
	add_child(body)
	var tell_s: float = Tune.data.jackal_claw_swipe_tell_s
	for i: int in MOMENTS.size():
		var claw: Node3D = ClawScene.instantiate()
		claw.set("ai_enabled", false)
		claw.position = Vector3((i - 1) * SPACING_M, 0.05, 2.4)
		claw.rotation_degrees = Vector3(0.0, 180.0, 0.0)
		add_child(claw)
		var visual: Node = claw.get_node(^"VisualRoot")
		var at: float = MOMENTS[i]
		if at < tell_s:
			visual.call(&"set_swipe_tell", true, 1, at / tell_s)
			claw.call(&"start_parry_tell", tell_s, 0)
			# run the real tell to this moment, then hold it there
			var tell: ParryTell = (claw.call(&"get_parry_tells") as Array)[0]
			tell._process(at)
			tell.set_process(false)
		else:
			visual.call(&"set_swipe_strike", true, 1, 0.7)
