class_name L1Onboarding
extends Node3D
## Level 1's opening path (#1508): move/sprint, a 1.1 m jump, 3 dummies, a bank of 10 drums
## (13 targets outrun the 12-round pistol magazine: reload), a held Claw behind a gate (parry), then
## 3 lone Jackal Claws. The first free Claw spawns only once every target is down and the gate is
## open; each next one when the last dies. `Lessons` (#1955) prompts each move in turn.

const L1Detail := preload("res://art/env/level1/l1_detail.gd")
const PAINT_SHADER: Shader = preload("res://art/env/level1/cistern_surface.gdshader")
const CLAW_SCENE: PackedScene = preload("res://enemies/jackal_claw/jackal_claw.tscn")
const COMIC_SHADER: Shader = preload("res://shaders/comic/spatial_comic_surface.gdshader")
const STEEL_TEXTURE: Texture2D = preload("res://art/env/level2/textures/l2_trim_scrap_metal.png")
## The exit gateway (#2290): its front face (z) and the floor in front of it.
const GATEWAY_FACE_Z := -144.5
const GATEWAY_FLOOR_Y := -3.0

var claws_active: bool = false
var _claws: Array[Node] = []

@onready var _shoot: Node = $Targets/Shoot
@onready var _reload: Node = $Targets/Reload


## The street wears the Dry Cistern's painted block walls and cracked sand.
func _ready() -> void:
	var done: Array[Material] = []
	for node: Node in find_children("*", "MeshInstance3D", true, false):
		var mat: ShaderMaterial = (node as MeshInstance3D).get_active_material(0) as ShaderMaterial
		if mat != null and mat.shader == PAINT_SHADER and not done.has(mat):
			done.append(mat)
			L1Detail.apply_cistern_greybox(mat)
	_dress_gateway()


func _physics_process(_delta: float) -> void:
	var lessons: Node = get_node_or_null(^"Lessons")
	if claws_active or (lessons != null and bool(lessons.call(&"holds_claws"))):
		return
	if bool($ParryTrainer.call(&"is_closed")):
		return
	if shoot_beat_done() and _all_down(_reload):
		claws_active = true
		_spawn_next_claw.call_deferred()


func shoot_beat_done() -> bool:
	return _all_down(_shoot)


func get_claws() -> Array[Node]:
	return _claws


## Targets and breakable props break (and leave debris nodes beside them).
func _all_down(group: Node) -> bool:
	for t: Node in group.get_children():
		var broken: Variant = t.get(&"is_broken")
		if broken != null and not bool(broken):
			return false
	return true


func _spawn_next_claw() -> void:
	var spots: Array[Node] = $ClawSpots.get_children()
	if _claws.size() >= spots.size():
		return
	var claw := CLAW_SCENE.instantiate() as EnemyBase
	add_child(claw)
	claw.global_position = (spots[_claws.size()] as Node3D).global_position
	claw.died.connect(_on_claw_died)
	_claws.append(claw)


func _on_claw_died(_source: Node, _by_weakpoint: bool) -> void:
	_spawn_next_claw.call_deferred()


## The doorway out: steel posts and a riveted girder round the opening, a broken masonry top with its
## rebar showing, a bolted plate and a pipe run. Meshes, but for the two posts.
func _dress_gateway() -> void:
	var gate := Node3D.new()
	gate.name = "Gateway"
	add_child(gate)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.55, 0.5, 0.5)
	steel.albedo_texture = STEEL_TEXTURE
	steel.uv1_triplanar = true
	steel.uv1_scale = Vector3(0.5, 0.5, 0.5)
	steel.roughness = 0.9
	var dark: ShaderMaterial = _flat(Color(0.2, 0.18, 0.19))
	var rust: ShaderMaterial = _flat(Color(0.45, 0.27, 0.17))
	var stone: ShaderMaterial = _flat(Color(0.54, 0.44, 0.32))
	var z: float = GATEWAY_FACE_Z
	var floor_y: float = GATEWAY_FLOOR_Y
	var body := StaticBody3D.new()
	gate.add_child(body)
	for side: float in [-1.0, 1.0]:
		var x: float = side * 2.08
		_block(gate, Vector3(0.46, 3.3, 0.34), Vector3(x, floor_y + 1.65, z + 0.17), steel)
		_block(gate, Vector3(0.72, 0.28, 0.5), Vector3(x, floor_y + 0.14, z + 0.25), dark)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.46, 3.3, 0.34)
		shape.shape = box
		shape.position = Vector3(x, floor_y + 1.65, z + 0.17)
		body.add_child(shape)
		for i: int in 5:
			_block(gate, Vector3(0.1, 0.1, 0.06), Vector3(x, floor_y + 0.55 + i * 0.6, z + 0.36), dark)
		# the brace from the post out to the wall
		_block(gate, Vector3(0.16, 2.3, 0.14), Vector3(side * 3.05, floor_y + 2.2, z + 0.1), rust,
				Vector3(0.0, 0.0, side * deg_to_rad(48.0)))
		_block(gate, Vector3(0.4, 0.4, 0.1), Vector3(side * 3.9, floor_y + 1.45, z + 0.06), dark)
	# the girder: web, two flanges, rivets
	_block(gate, Vector3(5.6, 0.62, 0.2), Vector3(0.0, 0.55, z + 0.1), steel)
	for y: float in [0.24, 0.86]:
		_block(gate, Vector3(5.8, 0.12, 0.42), Vector3(0.0, y, z + 0.21), dark)
	for i: int in 14:
		_block(gate, Vector3(0.09, 0.09, 0.07), Vector3(-2.6 + i * 0.4, 0.4 + 0.3 * (i % 2), z + 0.22), rust)
	# bolted on: a dented plate on two straps over the girder, askew
	var lean := Vector3(0.0, 0.0, deg_to_rad(-6.0))
	_block(gate, Vector3(1.9, 0.82, 0.08), Vector3(0.25, 1.4, z + 0.08), rust, lean)
	_block(gate, Vector3(1.55, 0.5, 0.05), Vector3(0.25, 1.4, z + 0.13), dark, lean)
	for side: float in [-1.0, 1.0]:
		_block(gate, Vector3(0.14, 0.9, 0.05), Vector3(0.25 + side * 0.82, 1.2 - side * 0.08, z + 0.14), steel, lean)
		for up: float in [-1.0, 1.0]:
			_block(gate, Vector3(0.11, 0.11, 0.08),
					Vector3(0.25 + side * 0.82, 1.4 + up * 0.28 - side * 0.08, z + 0.18), dark)
	# the pipe run with its brackets, down the right side
	_pipe(gate, Vector3(-0.2, 1.98, z + 0.2), Vector3(4.2, 1.98, z + 0.2), 0.13, rust)
	_pipe(gate, Vector3(4.2, 1.98, z + 0.2), Vector3(4.2, floor_y, z + 0.2), 0.13, rust)
	for y: float in [-2.2, -0.8, 0.6, 1.7]:
		_block(gate, Vector3(0.42, 0.14, 0.3), Vector3(4.2, y, z + 0.15), dark)
	# the broken top: a ragged run of fallen courses over the two jambs, and the rebar left in it
	var tops: Array = [
		[-5.7, 1.2, 0.9], [-4.6, 1.0, 1.5], [-3.5, 1.1, 0.75], [-2.4, 0.9, 0.35],
		[2.6, 1.0, 0.45], [3.6, 0.9, 1.1], [4.7, 1.2, 0.6], [5.8, 0.9, 1.35],
	]
	for i: int in tops.size():
		var x: float = tops[i][0]
		var w: float = tops[i][1]
		var h: float = tops[i][2]
		_block(gate, Vector3(w, h, 0.92), Vector3(x, 2.0 + h * 0.5, -145.0), stone)
		_block(gate, Vector3(w * 0.55, 0.3, 0.7), Vector3(x + 0.18, 2.1 + h, -145.0), stone,
				Vector3(0.0, 0.0, deg_to_rad(9.0 if i % 2 == 0 else -12.0)))
		if i % 2 == 1:
			_pipe(gate, Vector3(x - 0.2, 2.0 + h, -144.8), Vector3(x - 0.45, 2.85 + h, -144.7), 0.035, dark)
			_pipe(gate, Vector3(x + 0.15, 2.0 + h, -144.9), Vector3(x + 0.3, 2.6 + h, -144.8), 0.035, dark)


func _flat(color: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = COMIC_SHADER
	m.set_shader_parameter("albedo_color", color)
	m.set_shader_parameter("roughness_value", 0.92)
	m.set_shader_parameter("specular_strength", 0.08)
	return m


func _block(parent: Node3D, size: Vector3, at: Vector3, material: Material, turn := Vector3.ZERO) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.position = at
	mi.rotation = turn
	parent.add_child(mi)


func _pipe(parent: Node3D, from: Vector3, to: Vector3, radius: float, material: Material) -> void:
	var along: Vector3 = to - from
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = along.length()
	mesh.radial_segments = 10
	mesh.rings = 0
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.position = (from + to) * 0.5
	mi.basis = Basis(Quaternion(Vector3.UP, along.normalized()))
	parent.add_child(mi)
