extends Node3D
## Proof stage for #698: a Scrap Kite starts in a pen under a low roof (walls on three sides, open
## toward +x) with the player 8 m below. It hovers against the wall for 2.5 s, then picks a new
## orbit point at another angle and altitude and circles out through the gap to a clear spot.

const KiteScene := preload("res://enemies/scrap_kite/scrap_kite.tscn")

var _floor_color := Color("#3a342b")
var _wall_color := Color("#73644f")


func _ready() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#1d1a17")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("#d8c9a8")
	env.environment.ambient_light_energy = 0.9
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55.0, 35.0, 0.0)
	add_child(sun)

	_box(Vector3(0.0, -0.5, 0.0), Vector3(60.0, 1.0, 60.0), _floor_color)
	# The pen: floor and roof slabs, walls at -x, +z and -z; +x is the gap.
	_box(Vector3(0.0, 6.3, 0.0), Vector3(4.0, 1.0, 4.0), _wall_color)
	_box(Vector3(0.0, 8.9, 0.0), Vector3(4.0, 1.0, 4.0), _wall_color)
	_box(Vector3(-0.95, 7.6, 0.0), Vector3(1.0, 3.0, 4.0), _wall_color)
	_box(Vector3(0.0, 7.6, 1.35), Vector3(4.0, 3.0, 1.0), _wall_color)
	_box(Vector3(0.0, 7.6, -1.35), Vector3(4.0, 3.0, 1.0), _wall_color)

	var player := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.height = 1.8
	capsule.radius = 0.35
	player.mesh = capsule
	player.position = Vector3(0.0, 0.9, 0.0)
	player.material_override = _mat(Color("#36f0ff"))
	add_child(player)

	var kite: ScrapKite = KiteScene.instantiate()
	kite.position = Vector3(0.0, 8.0, 0.0)
	add_child(kite)
	kite.set_target(player)

	var camera := Camera3D.new()
	camera.position = Vector3(16.0, 9.0, 16.0)
	camera.fov = 60.0
	add_child(camera)
	camera.look_at(Vector3(3.0, 6.0, 0.0))
	camera.current = true


func _box(at: Vector3, size: Vector3, color: Color) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	var box_mesh := BoxMesh.new()
	box_mesh.size = size
	mesh.mesh = box_mesh
	mesh.material_override = _mat(color)
	body.add_child(mesh)
	body.position = at
	add_child(body)


func _mat(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	return mat
