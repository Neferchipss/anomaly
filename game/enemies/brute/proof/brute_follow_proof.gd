extends Node3D
## Proof (#1918): the drum and tank hit spheres (drawn green) ride on the parts. Left: staggered. Right: charging.

const BruteScene := preload("res://enemies/brute/brute.tscn")


func _ready() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, -0.6, 0.0)
	add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.45, 0.47, 0.5)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.55, 0.55, 0.55)
	add_child(env)
	for x: float in [-3.5, 3.5]:
		var brute: Brute = BruteScene.instantiate()
		brute.ai_enabled = false
		brute.apply_gravity = false
		brute.position.x = x
		brute.rotation.y = PI * 0.5
		add_child(brute)
		_draw_spheres(brute)
		if x < 0.0:
			brute.apply_stagger(60.0)
		else:
			brute.get_visual().set_charging(true)


func _draw_spheres(brute: Brute) -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.2, 1.0, 0.3, 0.3)
	mat.no_depth_test = true
	for box_name: String in ["DrumHitbox", "TankHitbox"]:
		var box := brute.get_node(box_name) as Node3D
		for child: Node in box.get_children():
			var shape := child as CollisionShape3D
			if shape == null or not shape.shape is SphereShape3D:
				continue
			var mesh := SphereMesh.new()
			mesh.radius = (shape.shape as SphereShape3D).radius
			mesh.height = mesh.radius * 2.0
			mesh.material = mat
			var drawn := MeshInstance3D.new()
			drawn.mesh = mesh
			box.add_child(drawn)
