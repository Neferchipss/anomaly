extends "res://combat/parryable_projectile.gd"
## The Scrap Kite's slow harpoon (contract `parryable`, projectile kind): an iron shaft with a flat
## cyan `#36f0ff` head and a bone fletch, inked, pointing along its flight. Cyan means "parry this":
## the head is lit cyan and wears the shared `ParryTell` glint for the whole flight. Parried, it
## turns around and flies into the Kite's lift core.

const INK := Color("#141012")
const CYAN := Color("#36f0ff")
const IRON := Color("#4a4144")
const BONE := Color("#d8cfc0")

var _tell: Node3D


func _ready() -> void:
	var head_mat := StandardMaterial3D.new()
	head_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	head_mat.albedo_color = CYAN
	head_mat.next_pass = _ink_pass(0.03)
	var shaft_mat := StandardMaterial3D.new()
	shaft_mat.albedo_color = IRON
	shaft_mat.next_pass = _ink_pass(0.015)
	var fletch_mat := StandardMaterial3D.new()
	fletch_mat.albedo_color = BONE
	var shaft := _mesh("Shaft", BoxMesh.new(), shaft_mat, Vector3(0.0, 0.0, 0.1), Vector3.ZERO)
	(shaft.mesh as BoxMesh).size = Vector3(0.06, 0.06, 0.9)
	var fletch := _mesh("Fletch", BoxMesh.new(), fletch_mat, Vector3(0.0, 0.0, 0.5), Vector3.ZERO)
	(fletch.mesh as BoxMesh).size = Vector3(0.22, 0.02, 0.22)
	var prism := PrismMesh.new()
	prism.size = Vector3(0.3, 0.3, 0.12)
	var head := _mesh("Head", prism, head_mat, Vector3(0.0, 0.0, -0.58), Vector3(deg_to_rad(-90.0), 0.0, 0.0))
	# Flat cyan streak behind the head, ink-edged like the head.
	var streak := _mesh("Streak", BoxMesh.new(), head_mat, Vector3(0.0, 0.0, 0.1), Vector3.ZERO)
	(streak.mesh as BoxMesh).size = Vector3(0.015, 0.1, 0.9)
	_tell = get_node_or_null(^"ParryTell") as Node3D
	if _tell != null:
		_tell.position = Vector3(0.0, 0.0, -0.58)
		_tell.set(&"target_meshes", [head] as Array[MeshInstance3D])


func fire(shooter: Node3D, from: Vector3, target: Node3D, speed_mps: float) -> void:
	super.fire(shooter, from, target, speed_mps)
	_point_along_velocity()
	_tick_cue()


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if reflected and _tell != null and _tell.call(&"is_active"):
		_tell.call(&"stop_tell")
	_point_along_velocity()
	_tick_cue()


## The glint starts `enemy_tell_committed_s` before contact and builds up over the last 0.2 s.
func _tick_cue() -> void:
	var tell := _tell as ParryTell
	if tell == null or reflected or not is_instance_valid(_target):
		return
	var left_s: float = ParryTell.seconds_to_contact(global_position, _target, velocity.length(), radius_m)
	if not tell.is_active() and left_s <= Tune.data.enemy_tell_committed_s:
		tell.start_tell(INF)
	if left_s <= Tune.data.enemy_tell_crescendo_s:
		tell.start_crescendo()


func _point_along_velocity() -> void:
	if velocity.length_squared() > 0.01 and is_inside_tree():
		var up: Vector3 = Vector3.UP if absf(velocity.normalized().y) < 0.98 else Vector3.RIGHT
		look_at(global_position + velocity, up)


func _mesh(mesh_name: String, mesh: Mesh, mat: Material, pos: Vector3, rot: Vector3) -> MeshInstance3D:
	var inst := MeshInstance3D.new()
	inst.name = mesh_name
	inst.mesh = mesh
	inst.material_override = mat
	inst.position = pos
	inst.rotation = rot
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(inst)
	return inst


func _ink_pass(grow_m: float) -> StandardMaterial3D:
	var edge := StandardMaterial3D.new()
	edge.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	edge.cull_mode = BaseMaterial3D.CULL_FRONT
	edge.grow = true
	edge.grow_amount = grow_m
	edge.albedo_color = INK
	return edge
