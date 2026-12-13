extends Node3D
## Proof scene (#749): a 4-frame strip of the Brute's 1.4 s death collapse. Four Brutes side by side
## start the same collapse; each one is frozen at a later moment (0.2, 0.55, 0.9 and 1.2 s), so one
## still shows the topple, the rear tank bursting and the fade. AI is off; the real death is covered
## by test_brute_death.gd. Not shipped in the game.

const BruteScene := preload("res://enemies/brute/brute.tscn")
const FREEZE_AT_S: Array[float] = [0.2, 0.55, 0.9, 1.2]
const SPACING_M := 7.0


func _ready() -> void:
	_build_world()
	var visuals: Array[Node3D] = []
	for i: int in FREEZE_AT_S.size():
		var brute: Node3D = BruteScene.instantiate()
		brute.set("ai_enabled", false)
		brute.set("apply_gravity", false)
		brute.position = Vector3((float(i) - 1.5) * SPACING_M, 0.0, 0.0)
		brute.rotation.y = deg_to_rad(90.0) # side on, so the topple reads
		add_child(brute)
		visuals.append(brute.call(&"get_visual") as Node3D)
	await get_tree().process_frame
	await get_tree().process_frame
	for v: Node3D in visuals:
		v.call(&"play_death", false, Tune.data.brute_death_collapse_s)
	var elapsed: float = 0.0
	for i: int in FREEZE_AT_S.size():
		await get_tree().create_timer(FREEZE_AT_S[i] - elapsed).timeout
		elapsed = FREEZE_AT_S[i]
		visuals[i].process_mode = Node.PROCESS_MODE_DISABLED # holds its tween and particles


func _build_world() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.32, 0.45, 0.62)
	sky_mat.sky_horizon_color = Color(0.7, 0.68, 0.62)
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.35, 0.35, 0.4)
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50.0, 30.0, 0.0)
	sun.shadow_enabled = true
	add_child(sun)
	var floor_mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(60.0, 0.2, 60.0)
	floor_mi.mesh = box
	floor_mi.position = Vector3(0.0, -0.1, 0.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.76, 0.67, 0.57)
	floor_mi.material_override = mat
	add_child(floor_mi)
