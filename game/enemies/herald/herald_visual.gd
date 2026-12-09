class_name HeraldVisual
extends Node3D
## Greybox Herald rig (#442). Parts are named so the art task can swap the model in:
## `body`, `stilt_l`, `stilt_r`, `horn_crown` (amber, the only amber on the enemy) and
## `horn_crown_broken` (hidden until the crown breaks). Colours follow kb/references/herald.md.

const TARP := Color(0.847, 0.812, 0.753, 1.0) # bone white #d8cfc0
const STILT := Color(0.12, 0.10, 0.10, 1.0)
const RUST := Color(0.584, 0.396, 0.267, 1.0) # #956544
const AMBER := Color(1.0, 0.698, 0.1216, 1.0) # #ffb21f
const CROWN_Y := 3.15
const BLAST_LEAN_RAD := 0.44 # ~25 degrees

var body: Node3D
var stilt_l: Node3D
var stilt_r: Node3D
var horn_crown: Node3D
var horn_crown_broken: Node3D

var _lean: float = 0.0
var _lean_target: float = 0.0
var _amber_mat: StandardMaterial3D
var _body_meshes: Array[MeshInstance3D] = []
var _flash_left: float = 0.0


func _ready() -> void:
	if body == null:
		build()


func build() -> void:
	if body != null:
		return
	body = Node3D.new()
	body.name = "body"
	add_child(body)
	# Hunched torso wrapped in tarpaulin.
	_add_mesh(body, "torso", _box(Vector3(0.7, 1.0, 0.5)), Vector3(0.0, 2.45, 0.0), TARP)
	_add_mesh(body, "shoulders", _box(Vector3(1.0, 0.25, 0.45)), Vector3(0.0, 2.95, 0.0), TARP)
	_add_mesh(body, "spool_l", _cyl(0.16, 0.3), Vector3(-0.55, 2.7, 0.0), RUST, Vector3(0.0, 0.0, 90.0))
	_add_mesh(body, "spool_r", _cyl(0.16, 0.3), Vector3(0.55, 2.7, 0.0), RUST, Vector3(0.0, 0.0, 90.0))

	stilt_l = _make_stilt("stilt_l", -0.22)
	stilt_r = _make_stilt("stilt_r", 0.22)

	horn_crown = Node3D.new()
	horn_crown.name = "horn_crown"
	horn_crown.position = Vector3(0.0, CROWN_Y, 0.0)
	body.add_child(horn_crown)
	_amber_mat = StandardMaterial3D.new()
	_amber_mat.albedo_color = AMBER
	_amber_mat.emission_enabled = true
	_amber_mat.emission = Color(1.0, 0.482, 0.0, 1.0)
	_amber_mat.emission_energy_multiplier = 0.55
	for i: int in 5:
		var yaw: float = TAU * float(i) / 5.0
		var horn := MeshInstance3D.new()
		horn.name = "horn%d" % i
		var cone := CylinderMesh.new()
		cone.top_radius = 0.2
		cone.bottom_radius = 0.05
		cone.height = 0.42
		horn.mesh = cone
		horn.material_override = _amber_mat
		var dir := Vector3(sin(yaw), 0.0, cos(yaw))
		horn.position = dir * 0.3 + Vector3(0.0, 0.1 * float(i % 2), 0.0)
		horn.basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, deg_to_rad(80.0))
		horn_crown.add_child(horn)

	horn_crown_broken = Node3D.new()
	horn_crown_broken.name = "horn_crown_broken"
	horn_crown_broken.position = Vector3(0.0, CROWN_Y, 0.0)
	horn_crown_broken.visible = false
	body.add_child(horn_crown_broken)
	var dull := Color(0.18, 0.15, 0.14, 1.0)
	for i: int in 5:
		var yaw: float = TAU * float(i) / 5.0
		var stump := MeshInstance3D.new()
		stump.name = "stump%d" % i
		var cone := CylinderMesh.new()
		cone.top_radius = 0.08
		cone.bottom_radius = 0.06
		cone.height = 0.16
		stump.mesh = cone
		stump.material_override = _flat_mat(dull)
		stump.position = Vector3(sin(yaw), 0.0, cos(yaw)) * 0.18
		horn_crown_broken.add_child(stump)


## World position the cables leave from (the horns).
func get_crown_world_position() -> Vector3:
	if horn_crown != null:
		return horn_crown.global_position
	return global_position + Vector3(0.0, CROWN_Y, 0.0)


func get_body_meshes() -> Array[MeshInstance3D]:
	return _body_meshes


func break_crown() -> void:
	if horn_crown != null:
		horn_crown.visible = false
	if horn_crown_broken != null:
		horn_crown_broken.visible = true


## Leans back during the horn-blast tell, springs forward on the blast.
func set_blast_lean(active: bool) -> void:
	_lean_target = BLAST_LEAN_RAD if active else 0.0


func flash(_is_weakpoint: bool) -> void:
	_flash_left = 0.08


func update_pose(delta: float, moving: float) -> void:
	if body == null:
		return
	_lean = lerpf(_lean, _lean_target, clampf(delta * 12.0, 0.0, 1.0))
	body.rotation.x = -_lean
	# Two-beat stilt stride.
	var t: float = float(Time.get_ticks_msec()) * 0.004
	var swing: float = sin(t) * 0.25 * clampf(moving, 0.0, 1.0)
	stilt_l.rotation.x = swing
	stilt_r.rotation.x = -swing
	var spread: float = _lean * 0.6
	stilt_l.rotation.z = spread
	stilt_r.rotation.z = -spread


func _make_stilt(part_name: String, x: float) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = part_name
	pivot.position = Vector3(x, 1.9, 0.0)
	add_child(pivot)
	_add_mesh(pivot, "leg", _box(Vector3(0.1, 1.9, 0.1)), Vector3(0.0, -0.95, 0.0), STILT)
	_add_mesh(pivot, "piston", _cyl(0.07, 0.8), Vector3(0.0, -0.5, 0.08), RUST)
	_add_mesh(pivot, "foot", _box(Vector3(0.22, 0.08, 0.34)), Vector3(0.0, -1.88, 0.05), STILT)
	return pivot


func _box(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m


func _cyl(radius: float, height: float) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = radius
	m.bottom_radius = radius
	m.height = height
	return m


func _flat_mat(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	return mat


func _add_mesh(parent: Node3D, node_name: String, mesh: Mesh, pos: Vector3, color: Color,
		rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = _flat_mat(color)
	parent.add_child(mi)
	_body_meshes.append(mi)
	return mi
