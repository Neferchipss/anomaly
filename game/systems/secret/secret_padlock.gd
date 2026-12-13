class_name SecretPadlock
extends Node3D
## A padlock with one amber weakpoint (D-006 proposal C, Secrets). A weakpoint hit calls `open()`
## on `pocket`; a body hit does nothing, and a blast never opens it (it listens to no explosion;
## a satchel's non-weakpoint damage lands on the body). Uses the enemies' `Damageable` + `Hurtbox`
## (contract `damage` / `weakpoint`), so aim assist and weakpoint hit feedback work unchanged.
## The padlock never "dies": `Tune.data.secret_kit_padlock_health`.

const DamageableScript := preload("res://combat/damageable.gd")
const HurtboxScript := preload("res://combat/hurtbox.gd")
## The reserved weakpoint colour (art bible).
const AMBER := Color("ffb21f")
## Centre of the painted disc on the front of the model, in the padlock's space: the disc is at
## (0, 0.254) on the model, and `Model` (secret_padlock.tscn) sits 0.21 below the padlock's origin.
const WEAKPOINT_AT := Vector3(0.0, 0.044, 0.12)
## Front face of the model's disc is at z = 0.125.
const GLOW_Z: float = 0.127
const DISC_RADIUS_M: float = 0.08
const GLOW_ALPHA: float = 0.35

## The weakpoint hit that opens the pocket, once (`WorldSfx` sounds it).
signal snapped()

## The `SecretPocket` this lock opens.
@export var pocket: NodePath

var _damageable: DamageableScript
var _weak: StaticBody3D


func _ready() -> void:
	_damageable = DamageableScript.new()
	_damageable.name = "Damageable"
	_damageable.max_health = Tune.data.secret_kit_padlock_health
	add_child(_damageable)
	_damageable.damaged.connect(_on_damaged)
	# hitboxes only, `Model` is the visual. body: shackle + case; weakpoint: the amber disc
	_part("Body", Vector3(0.5, 0.42, 0.22), Vector3(0, 0.0, 0), false)
	_part("Shackle", Vector3(0.34, 0.3, 0.1), Vector3(0, 0.33, 0), false)
	_weak = _part("Weakpoint", Vector3(0.14, 0.14, 0.06), WEAKPOINT_AT, true)
	_add_glow()


func _part(part_name: String, size: Vector3, at: Vector3, weak: bool) -> StaticBody3D:
	var box := StaticBody3D.new()
	box.set_script(HurtboxScript)
	box.name = part_name
	box.set(&"damageable", _damageable)
	box.set(&"is_weakpoint", weak)
	box.position = at
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	shape.shape = bs
	box.add_child(shape)
	add_child(box)
	return box


## The reserved-amber glow laid over the painted disc; additive, so the paint still shows.
func _add_glow() -> void:
	var disc := CylinderMesh.new()
	disc.top_radius = DISC_RADIUS_M
	disc.bottom_radius = DISC_RADIUS_M
	disc.height = 0.002
	disc.radial_segments = 24
	disc.rings = 0
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(AMBER, GLOW_ALPHA)
	var mesh := MeshInstance3D.new()
	mesh.name = "Glow"
	mesh.mesh = disc
	mesh.material_override = mat
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.rotation_degrees.x = 90.0
	mesh.position.z = GLOW_Z - WEAKPOINT_AT.z
	_weak.add_child(mesh)


func _on_damaged(_amount: float, _source: Node, is_weakpoint: bool) -> void:
	if not is_weakpoint:
		return
	var target: Node = get_node_or_null(pocket)
	if target != null and target.has_method(&"open"):
		if not bool(target.get(&"is_open")):
			snapped.emit()
		target.call(&"open")
