extends Node3D
## Stand-in panel scenes for the demo comic, built from primitives in the comic look.
## Each has a camera and an AnimationPlayer with `move`; `figure` has a gun that breaks the border.

const SURFACE := preload("res://shaders/comic/spatial_comic_surface.gdshader")

@export_enum("street", "figure", "pump") var kind: String = "street"


func _ready() -> void:
	_build_light()
	match kind:
		"figure":
			_build_figure()
		"pump":
			_build_pump()
		_:
			_build_street()


func _build_light() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = {"street": Color(0.85, 0.42, 0.27), "figure": Color(0.22, 0.47, 0.52),
			"pump": Color(0.3, 0.12, 0.14)}[kind]
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.8, 0.65, 0.55)
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 35, 0)
	sun.light_color = Color(1.0, 0.85, 0.65)
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	add_child(sun)


func _paint(color: Color) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = SURFACE
	material.set_shader_parameter(&"albedo_color", color)
	return material


func _part(mesh: Mesh, at: Vector3, color: Color, parent: Node3D = self) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	part.material_override = _paint(color)
	parent.add_child(part)
	return part


func _box(size: Vector3, at: Vector3, color: Color, parent: Node3D = self) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _part(mesh, at, color, parent)


func _cylinder(radius: float, height: float, at: Vector3, color: Color, parent: Node3D = self) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	return _part(mesh, at, color, parent)


func _camera(from: Vector3, to: Vector3, look: Vector3) -> void:
	var camera := Camera3D.new()
	camera.name = "Camera"
	camera.fov = 50.0
	add_child(camera)
	camera.look_at_from_position(from, look, Vector3.UP)
	camera.current = true
	var animation := Animation.new()
	animation.length = 4.0
	var track: int = animation.add_track(Animation.TYPE_POSITION_3D)
	animation.track_set_path(track, NodePath("Camera"))
	animation.position_track_insert_key(track, 0.0, from)
	animation.position_track_insert_key(track, 4.0, to)
	var library := AnimationLibrary.new()
	library.add_animation(&"move", animation)
	var player := AnimationPlayer.new()
	add_child(player)
	player.add_animation_library(&"", library)


func _build_street() -> void:
	_box(Vector3(30, 0.4, 40), Vector3(0, -0.2, -10), Color(0.7, 0.58, 0.43))
	for i: int in 6:
		var height: float = 2.0 + float((i * 7) % 4)
		var x: float = -5.0 if i % 2 == 0 else 5.0
		_box(Vector3(3, height, 3), Vector3(x, height * 0.5, -3.0 - i * 2.5), Color(0.6, 0.35, 0.28))
		_box(Vector3(0.6, 0.6, 0.1), Vector3(x * 0.7, height * 0.6, -1.45 - i * 2.5), Color(0.15, 0.2, 0.22))
	_cylinder(0.5, 6.0, Vector3(1.5, 3.0, -14), Color(0.4, 0.42, 0.45))
	_cylinder(1.6, 1.4, Vector3(1.5, 6.6, -14), Color(0.55, 0.2, 0.18))
	_camera(Vector3(0, 2.2, 6), Vector3(0.6, 1.8, 3), Vector3(0, 1.8, -8))


func _build_figure() -> void:
	_box(Vector3(14, 0.4, 14), Vector3(0, -0.2, 0), Color(0.5, 0.4, 0.33))
	var body := CapsuleMesh.new()
	body.radius = 0.45
	body.height = 1.6
	_part(body, Vector3(-0.2, 0.9, 0), Color(0.45, 0.16, 0.2))
	var head := SphereMesh.new()
	head.radius = 0.32
	head.height = 0.64
	_part(head, Vector3(-0.2, 2.0, 0), Color(0.82, 0.6, 0.44))
	_box(Vector3(0.66, 0.14, 0.66), Vector3(-0.2, 2.2, 0), Color(0.2, 0.17, 0.16))
	var gun := Node3D.new()
	gun.name = "Gun"
	gun.add_to_group(&"comic_break")
	add_child(gun)
	# Long enough to run past the panel's right edge.
	_box(Vector3(3.6, 0.28, 0.28), Vector3(1.9, 1.25, 0.45), Color(0.66, 0.7, 0.74), gun)
	_box(Vector3(0.3, 0.55, 0.25), Vector3(0.6, 0.95, 0.45), Color(0.2, 0.17, 0.16), gun)
	_box(Vector3(0.5, 0.5, 0.45), Vector3(3.5, 1.25, 0.45), Color(0.85, 0.55, 0.15), gun)
	_camera(Vector3(0.1, 1.6, 4.2), Vector3(0.3, 1.5, 3.8), Vector3(0.2, 1.3, 0))


func _build_pump() -> void:
	_box(Vector3(20, 0.4, 20), Vector3(0, -0.2, 0), Color(0.35, 0.24, 0.22))
	_cylinder(1.3, 2.6, Vector3(0, 1.3, -1), Color(0.55, 0.2, 0.18))
	for i: int in 4:
		_cylinder(1.45, 0.14, Vector3(0, 0.3 + i * 0.75, -1), Color(0.3, 0.3, 0.33))
	_box(Vector3(4.6, 0.35, 0.35), Vector3(0, 3.2, -1), Color(0.45, 0.46, 0.5))
	_cylinder(0.2, 3.4, Vector3(-2.2, 1.7, -1), Color(0.4, 0.42, 0.45))
	_cylinder(0.6, 0.2, Vector3(1.9, 1.5, 0.3), Color(0.85, 0.55, 0.15)).rotation.x = PI * 0.5
	_camera(Vector3(3.5, 2.8, 5.5), Vector3(-1.5, 2.2, 5.0), Vector3(0, 1.6, -1))
