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
const IRON := Color(0.2, 0.19, 0.21)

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
	# body: shackle + case; weakpoint: the amber keyhole
	_part("Body", Vector3(0.5, 0.42, 0.22), Vector3(0, 0.0, 0), IRON, false)
	_part("Shackle", Vector3(0.34, 0.3, 0.1), Vector3(0, 0.33, 0), IRON, false)
	_weak = _part("Weakpoint", Vector3(0.14, 0.14, 0.06), Vector3(0, -0.02, 0.13), AMBER, true)


func _part(part_name: String, size: Vector3, at: Vector3, color: Color, weak: bool) -> StaticBody3D:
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
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mesh.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	if weak:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = 1.5
	mesh.material_override = mat
	box.add_child(mesh)
	add_child(box)
	return box


func _on_damaged(_amount: float, _source: Node, is_weakpoint: bool) -> void:
	if not is_weakpoint:
		return
	var target: Node = get_node_or_null(pocket)
	if target != null and target.has_method(&"open"):
		target.call(&"open")
