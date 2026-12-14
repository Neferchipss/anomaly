extends Node3D
## Where the demos are played (#2298): Level 1's Sunlit Ridge in its own light, sky and sand, with
## the level's rock, boulder, brush and dead-tree pieces. Only the floor collides.

const KitPiece := preload("res://art/env/level1/dry_cistern_prop.gd")
const ComicShader := preload("res://shaders/comic/spatial_comic_surface.gdshader")
const SKY := preload("res://levels/sky/sky_l1.tres")
const ART := "res://art/env/level1/%s.glb"

## [piece, position, yaw in degrees, scale]. The fight runs from z 0 to -28 between x -5 and 5.
const PIECES: Array[Array] = [
	["cliff_face_a", Vector3(-12.0, 0.0, -34.0), 180.0, 1.0],
	["cliff_face_b", Vector3(0.0, 0.0, -36.0), 180.0, 1.0],
	["cliff_face_a", Vector3(12.0, 0.0, -34.0), 180.0, 1.0],
	["cliff_face_b", Vector3(-14.0, 0.0, -16.0), -90.0, 1.0],
	["cliff_face_a", Vector3(14.0, 0.0, -16.0), 90.0, 1.0],
	["ridge_boulders_a", Vector3(-6.5, 0.0, -9.0), 30.0, 1.0],
	["ridge_boulders_b", Vector3(7.0, 0.0, -17.0), -40.0, 1.0],
	["rubble_cluster_a", Vector3(-4.5, 0.0, -20.0), 0.0, 1.0],
	["rubble_cluster_b", Vector3(5.0, 0.0, -6.5), 70.0, 1.0],
	["dead_tree_a", Vector3(-7.0, 0.0, -18.0), 0.0, 1.0],
	["dead_tree_b", Vector3(6.5, 0.0, -10.0), 120.0, 1.0],
	["dead_brush_a", Vector3(-4.0, 0.0, -7.0), 0.0, 1.0],
	["dead_brush_b", Vector3(4.2, 0.0, -13.0), 45.0, 1.0],
	["fence_posts_run", Vector3(-5.0, 0.0, -14.0), 90.0, 1.0],
]


func _ready() -> void:
	_build_light()
	_build_ground()
	for spec: Array in PIECES:
		var piece := Node3D.new()
		piece.set_script(KitPiece)
		piece.set(&"glb_path", ART % spec[0])
		# The ink hull swallows the big cliff slabs seen from close (Quick Winch ends up beside them).
		piece.set(&"outline", not String(spec[0]).begins_with("cliff"))
		piece.position = spec[1]
		piece.rotation_degrees.y = spec[2]
		piece.scale = Vector3.ONE * float(spec[3])
		add_child(piece)


## The Sunlit Ridge's environment and sun.
func _build_light() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = SKY
	environment.sky_rotation = Vector3(0.0, -0.349066, 0.0)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.86, 0.76, 0.66)
	environment.ambient_light_energy = 0.58
	environment.fog_enabled = true
	environment.fog_mode = Environment.FOG_MODE_DEPTH
	environment.fog_light_color = Color(0.859, 0.706, 0.52)
	environment.fog_sky_affect = 0.0
	environment.fog_density = 0.28
	environment.fog_depth_begin = 40.0
	environment.fog_depth_end = 180.0
	var world_environment := WorldEnvironment.new()
	world_environment.environment = environment
	add_child(world_environment)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50.0, -30.0, 0.0)
	sun.light_color = Color(1.0, 0.91, 0.8)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	add_child(sun)


func _build_ground() -> void:
	var size := Vector3(80.0, 1.0, 90.0)
	var body := StaticBody3D.new()
	body.position = Vector3(0.0, -0.5, -15.0)
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	var mesh := BoxMesh.new()
	mesh.size = size
	var sand := ShaderMaterial.new()
	sand.shader = ComicShader
	sand.set_shader_parameter(&"albedo_color", Color(0.7569, 0.6745, 0.5686))
	sand.set_shader_parameter(&"roughness_value", 0.92)
	sand.set_shader_parameter(&"specular_strength", 0.05)
	sand.set_shader_parameter(&"shadow_tint_strength", 0.6)
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.material_override = sand
	body.add_child(visual)
	add_child(body)
