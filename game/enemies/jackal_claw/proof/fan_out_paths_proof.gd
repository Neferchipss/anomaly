extends Node3D
## #699 proof: five Claws start in a line on the +X side of the player and fan out over the pool's
## bearing slots. Draws each Claw's path (coloured line) and the 6 slot standoff points (rings),
## so a top-down capture shows the pack surrounding the player instead of queuing.

const ClawScene := preload("res://enemies/jackal_claw/jackal_claw.tscn")
const COLORS: Array[Color] = [
	Color(1.0, 0.35, 0.3), Color(1.0, 0.7, 0.15), Color(0.4, 1.0, 0.4), Color(0.3, 0.8, 1.0), Color(0.8, 0.5, 1.0)
]

var _pool: AttackTokenPool
var _target: Node3D
var _claws: Array[Node3D] = []
var _meshes: Array[ImmediateMesh] = []
var _paths: Array[PackedVector3Array] = []
var _t: float = 0.0


func _ready() -> void:
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(40.0, 1.0, 40.0)
	shape.shape = box
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(shape)
	add_child(floor_body)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(40.0, 40.0)
	floor_mesh.mesh = plane
	floor_mesh.material_override = _flat(Color(0.12, 0.12, 0.14))
	add_child(floor_mesh)

	_pool = AttackTokenPool.new()
	_pool.allow_when_no_camera = true
	add_child(_pool)

	_target = Node3D.new()
	_target.name = "Player"
	add_child(_target)
	var marker := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.5
	cyl.bottom_radius = 0.5
	cyl.height = 0.2
	marker.mesh = cyl
	marker.material_override = _flat(Color.WHITE)
	marker.position.y = 0.1
	_target.add_child(marker)

	for slot: int in AttackTokenPool.SLOT_COUNT:
		var b: float = _pool.get_slot_bearing(_target, slot)
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.35
		torus.outer_radius = 0.55
		ring.mesh = torus
		ring.material_override = _flat(Color(0.9, 0.9, 0.9))
		ring.position = Vector3(sin(b) * AttackTokenPool.STANDOFF_M, 0.05, cos(b) * AttackTokenPool.STANDOFF_M)
		add_child(ring)

	for i: int in 5:
		var claw: Node3D = ClawScene.instantiate()
		claw.position = Vector3(11.0, 0.0, -4.0 + 2.0 * float(i))
		add_child(claw)
		claw.call(&"set_attack_token_pool", _pool)
		claw.call(&"set_target", _target)
		_claws.append(claw)
		var line := MeshInstance3D.new()
		var im := ImmediateMesh.new()
		line.mesh = im
		line.material_override = _flat(COLORS[i])
		line.position.y = 0.3
		add_child(line)
		_meshes.append(im)
		var path := PackedVector3Array()
		path.append(claw.position)
		_paths.append(path)


func _physics_process(delta: float) -> void:
	_t += delta
	if _t > 4.0:
		return
	for i: int in _claws.size():
		_paths[i].append(_claws[i].global_position)
		var im: ImmediateMesh = _meshes[i]
		im.clear_surfaces()
		im.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
		for p: Vector3 in _paths[i]:
			im.surface_add_vertex(Vector3(p.x, 0.0, p.z))
		im.surface_end()


func _flat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m
