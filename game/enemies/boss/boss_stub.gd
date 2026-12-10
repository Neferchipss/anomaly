class_name BossStub
extends RefCounted
## Placeholder-box helpers shared by the boss parts (#553). The art tasks replace the boxes; the
## weakpoint plumbing (`Damageable` + `Hurtbox` with the weakpoint flag, amber `#ffb21f`) stays.

const AMBER := Color("#ffb21f")
const HULL := Color("#4a4348")
const HurtboxScript := preload("res://combat/hurtbox.gd")
## Weakpoint colliders sit on layer 3 (value 4) like every enemy weakpoint (lane gotcha).
const WEAKPOINT_LAYER := 4


static func box(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, color: Color,
		glow: bool = false) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	if glow:
		mat.emission_enabled = true
		mat.emission = Color("#ff7b00")
		mat.emission_energy_multiplier = 0.55
	mesh.material = mat
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)
	return mi


## Adds `<node_name>Health` (a `Damageable`) and `<node_name>` (an amber `Hurtbox` Area3D with a
## box shape and mesh) under `parent`. Returns the Area3D; its `damageable` is set.
static func weakpoint(parent: Node3D, node_name: String, size: Vector3, pos: Vector3,
		hp: float) -> Area3D:
	var dmg := Damageable.new()
	dmg.name = node_name + "Health"
	dmg.max_health = hp
	parent.add_child(dmg)
	var area := Area3D.new()
	area.set_script(HurtboxScript)
	area.name = node_name
	area.position = pos
	area.collision_layer = WEAKPOINT_LAYER
	area.collision_mask = 0
	area.set("damageable", dmg)
	area.set("is_weakpoint", true)
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	shape.shape = bs
	area.add_child(shape)
	parent.add_child(area)
	box(area, "Mesh", size, Vector3.ZERO, AMBER, true)
	return area


static func set_enabled(area: Area3D, on: bool) -> void:
	area.collision_layer = WEAKPOINT_LAYER if on else 0
	area.visible = on


## Kills a stub weakpoint through the damage contract (what a lethal shot does).
static func kill(area: Area3D) -> void:
	var dmg: Damageable = area.get("damageable")
	if dmg != null and dmg.health > 0.0:
		dmg.apply_damage(dmg.health, null, true)
