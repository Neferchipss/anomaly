extends Node3D
## Proof scene (#1602): a Brute mid-sweep with the player on a ledge 6 m above its muzzle, 15 m ahead.
## The drawn tracer tilts up toward the player's chest. AI is off and the sweep frame is held so the
## still is stable; the real sweep is covered by test_brute_gatling.gd.

const BruteScene := preload("res://enemies/brute/brute.tscn")
const LEDGE_TOP_ABOVE_MUZZLE_M := 6.0
const TARGET_DISTANCE_M := 15.0


func _ready() -> void:
	_build_world()
	var brute: Node3D = BruteScene.instantiate()
	brute.set("ai_enabled", false)
	brute.set("apply_gravity", false)
	add_child(brute)
	var ledge_top: float = (brute.call(&"get_muzzle_position") as Vector3).y + LEDGE_TOP_ABOVE_MUZZLE_M
	_add_box(Vector3(0.0, ledge_top * 0.5, -TARGET_DISTANCE_M - 1.0), Vector3(8.0, ledge_top, 4.0), Color(0.42, 0.36, 0.31))
	var player := Node3D.new()
	player.name = "PlayerStandIn"
	player.position = Vector3(0.6, ledge_top, -TARGET_DISTANCE_M)
	add_child(player)
	var body := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.35
	capsule.height = 1.8
	body.mesh = capsule
	body.position = Vector3(0.0, 0.9, 0.0)
	body.material_override = _mat(Color(0.2, 0.45, 0.8))
	player.add_child(body)
	brute.call(&"set_target", player)
	await get_tree().process_frame
	await get_tree().process_frame
	# Hold one frame of the sweep: aim a little off the player, as mid-sweep, tilted as the Brute draws it.
	var visual: Node = brute.call(&"get_visual")
	visual.call(&"set_firing", true, deg_to_rad(4.0), brute.call(&"_tracer_pitch"))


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
	_add_box(Vector3(0.0, -0.1, 0.0), Vector3(80.0, 0.2, 80.0), Color(0.76, 0.67, 0.57))


func _add_box(pos: Vector3, size: Vector3, color: Color) -> void:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.position = pos
	mi.material_override = _mat(color)
	add_child(mi)


func _mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	return m
