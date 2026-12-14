extends Node3D
## One panel of the iced tea comic page (#2234), built in code and framed by `ComicPlayer`.
## Our own drawing: a gloved street hand and plain tumblers, no faces and no borrowed art.

@export_enum("hand", "fingers", "words", "glass") var shot: String = "hand"
## Which glass lands, 1 to 4: each one is bigger and hits harder.
@export var hit: int = 1

const LAND_S := 0.14
const MAROON := Color(0.36, 0.07, 0.09)
const PAPER := Color(0.93, 0.89, 0.79)
const INK := Color(0.08, 0.06, 0.07)
const SKIN := Color(0.78, 0.53, 0.36)
const SLEEVE := Color(0.16, 0.19, 0.22)
const WOOD := Color(0.36, 0.25, 0.16)
const TEA := Color(0.56, 0.27, 0.07)
## CLUNK over each glass: font size and height, so the whole word stays inside its narrow panel.
const CLUNK_SIZE: Array[int] = [92, 94, 76, 46]
const CLUNK_Y: Array[float] = [1.95, 1.9, 1.8, 1.7]

var _t: float = 0.0
## The IMPACT FEEL option, 0 to 1: the shake follows it.
var _feel: float = 1.0
var _cam: Camera3D
var _cam_home: Vector3
var _mover: Node3D
var _burst: Node3D
var _words: Array[Label3D] = []


func _ready() -> void:
	_feel = float(Settings.shared().get_value(&"impact_feel")) / 100.0
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = INK if shot == "words" else (PAPER if shot == "fingers" else MAROON)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.72, 0.68)
	env.ambient_light_energy = 0.7
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	add_child(sun)
	_cam = Camera3D.new()
	_cam.fov = 40.0
	add_child(_cam)
	match shot:
		"hand": _build_hand_slam()
		"fingers": _build_fingers()
		"words": _build_words()
		_: _build_glass()
	_cam_home = _cam.position
	_cam.current = true
	_pose(0.0)


func _process(delta: float) -> void:
	_t += delta
	_pose(_t)


## Where everything is `t` seconds into the panel.
func _pose(t: float) -> void:
	var fall: float = clampf(t / LAND_S, 0.0, 1.0)
	var since: float = t - LAND_S
	var shake: float = 0.0
	if since >= 0.0:
		shake = maxf(0.0, 1.0 - since / 0.25) * (0.05 + 0.03 * hit) * _feel
	_cam.position = _cam_home + Vector3(sin(t * 91.0), cos(t * 77.0), 0.0) * shake
	match shot:
		"hand", "glass":
			_mover.position.y = (1.0 - fall * fall) * 2.2
			_burst.visible = since >= 0.0
			_burst.scale = Vector3.ONE * (0.8 + 0.2 * clampf(since / 0.08, 0.0, 1.0))
		"fingers":
			_mover.scale = Vector3.ONE * lerpf(0.6, 1.0, clampf(t / 0.12, 0.0, 1.0))
		"words":
			for i: int in _words.size():
				_words[i].visible = t >= 0.12 * i
				_words[i].scale = Vector3.ONE * lerpf(2.0, 1.0, clampf((t - 0.12 * i) / 0.1, 0.0, 1.0))


func _mat(color: Color, flat: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.85
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if flat:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


func _add(parent: Node3D, mesh: Mesh, at: Vector3, color: Color, turn := Vector3.ZERO,
		flat := false) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = _mat(color, flat)
	node.position = at
	node.rotation_degrees = turn
	parent.add_child(node)
	return node


func _box(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m


func _rod(radius: float, length: float) -> CapsuleMesh:
	var m := CapsuleMesh.new()
	m.radius = radius
	m.height = length
	m.radial_segments = 12
	m.rings = 4
	return m


func _can(top: float, bottom: float, height: float) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = height
	m.radial_segments = 12
	m.rings = 0
	return m


## Ink wedges flying out from the point of impact.
func _build_burst(at: Vector3, reach: float, flat_on_table: bool) -> void:
	_burst = Node3D.new()
	_burst.position = at
	add_child(_burst)
	for i: int in 14:
		var a: float = TAU * i / 14.0 + 0.1
		var dir := Vector3(cos(a), 0.0, sin(a)) if flat_on_table else Vector3(cos(a), sin(a), 0.0)
		var line := MeshInstance3D.new()
		line.mesh = _box(Vector3(reach * (0.35 + 0.15 * (i % 3)), 0.035, 0.035))
		line.material_override = _mat(PAPER, true)
		line.position = dir * reach
		line.basis = Basis(Quaternion(Vector3.RIGHT, dir))
		_burst.add_child(line)


func _word(text: String, at: Vector3, size: int, color: Color) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.position = at
	label.font_size = size
	label.pixel_size = 0.005
	label.outline_size = size / 5
	label.modulate = color
	label.outline_modulate = INK
	label.no_depth_test = true
	add_child(label)
	return label


func _build_hand_slam() -> void:
	_cam.position = Vector3(0.0, 2.6, 3.4)
	_cam.rotation_degrees = Vector3(-37, 0, 0)
	_add(self, _box(Vector3(5.0, 0.2, 2.6)), Vector3(0, -0.1, 0), WOOD)
	_mover = Node3D.new()
	add_child(_mover)
	_add(_mover, _box(Vector3(0.9, 0.22, 0.8)), Vector3(0, 0.12, 0), SKIN)
	for i: int in 4:
		_add(_mover, _rod(0.1, 0.75), Vector3(-0.33 + 0.22 * i, 0.11, -0.66), SKIN, Vector3(90, 0, 0))
	_add(_mover, _rod(0.11, 0.6), Vector3(-0.56, 0.11, -0.1), SKIN, Vector3(90, 40, 0))
	_add(_mover, _box(Vector3(0.82, 0.34, 0.9)), Vector3(0, 0.18, 0.85), SLEEVE)
	_build_burst(Vector3(0, 0.02, -0.1), 1.35, true)
	_word("SLAM!", Vector3(0, 0.95, -0.5), 170, PAPER)


func _build_fingers() -> void:
	_cam.position = Vector3(0.0, 0.1, 4.6)
	_mover = Node3D.new()
	add_child(_mover)
	_add(_mover, _box(Vector3(1.0, 0.85, 0.28)), Vector3(0, -0.25, 0), SKIN)
	for i: int in 4:
		var lean: float = (1.5 - i) * 9.0
		var up: float = 0.62 if i == 1 or i == 2 else 0.52
		_add(_mover, _rod(0.115, 0.95),
				Vector3(-0.39 + 0.26 * i - sin(deg_to_rad(lean)) * 0.2, up, 0), SKIN, Vector3(0, 0, lean))
	_add(_mover, _rod(0.12, 0.8), Vector3(-0.08, -0.2, 0.22), SKIN, Vector3(0, 0, 68))
	_add(_mover, _box(Vector3(0.88, 0.75, 0.4)), Vector3(0, -1.0, 0), SLEEVE)


func _build_words() -> void:
	_cam.position = Vector3(0.0, 0.0, 6.0)
	_words = [
		_word("FOUR", Vector3(0, 1.35, 0), 300, PAPER),
		_word("ICED", Vector3(0, 0.0, 0), 300, Color(0.8, 0.42, 0.17)),
		_word("TEAS.", Vector3(0, -1.35, 0), 300, PAPER),
	]


func _build_glass() -> void:
	_cam.position = Vector3(0.0, 1.15, 5.4 - 0.45 * hit)
	_cam.rotation_degrees = Vector3(-7, 0, (hit % 2 * 2 - 1) * 2.0 * hit)
	_add(self, _box(Vector3(5.0, 0.3, 1.4)), Vector3(0, -0.15, 0), WOOD)
	_mover = Node3D.new()
	add_child(_mover)
	_add(_mover, _can(0.385, 0.31, 1.08), Vector3(0, 0.55, 0), TEA, Vector3.ZERO, true)
	# The far side of the tumbler only: a shell in front of the tea turns it grey.
	var shell: MeshInstance3D = _add(_mover, _can(0.41, 0.32, 1.3), Vector3(0, 0.65, 0), Color(0.85, 0.92, 0.9, 0.35))
	(shell.material_override as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_FRONT
	var rim := TorusMesh.new()
	rim.inner_radius = 0.385
	rim.outer_radius = 0.43
	rim.rings = 16
	rim.ring_segments = 4
	_add(_mover, rim, Vector3(0, 1.3, 0), INK, Vector3.ZERO, true)
	for i: int in 3:
		_add(_mover, _box(Vector3(0.2, 0.2, 0.2)), Vector3(-0.17 + 0.17 * i, 1.11 + 0.05 * (i % 2), 0.0),
				Color(0.86, 0.93, 0.95), Vector3(20 * i, 33 * i, 15))
	_add(_mover, _rod(0.03, 1.2), Vector3(0.17, 1.15, -0.05), Color(0.9, 0.3, 0.2), Vector3(0, 0, -17))
	_build_burst(Vector3(0, 0.55, -0.6), 0.85 + 0.1 * hit, false)
	_word("CLUNK!!" if hit == 4 else "CLUNK", Vector3(0, CLUNK_Y[hit - 1], 0.2), CLUNK_SIZE[hit - 1], PAPER)
