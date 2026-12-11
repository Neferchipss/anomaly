class_name BossFloorSaw
extends Area3D
## A petal turned floor saw (Phase 2 of the final boss, D-004 proposal A, task #565).
## It lands where the petal fell, spins up (a harmless `wind_up_s` with a rising spin, the tell), then
## slowly circles the floor ring and cuts a player who stands on it. Not parryable: it is a hazard,
## avoided by moving or jumping, and a satchel blast breaks it (it has no weakpoint, so Rage ignores it).
## A node on the floor ring with an `apply_damage(amount, source)` method is what the satchel finds,
## so nothing special is needed. The boss controller owns spawning and clearing; time runs through
## `advance(delta)` so tests step it by hand.

signal activated()
signal broken()
signal player_cut(target: Node3D)

const RED := Color(0.9, 0.18, 0.1)
const HULL := Color(0.22, 0.2, 0.21)
## Feet above this height clear the blade (a jump or a satchel hop gets over it).
const CLEAR_HEIGHT_M := 0.9

@export var blade_radius_m: float = 1.7
@export var cut_dps: float = 40.0
@export var cut_tick_s: float = 0.2
@export var wind_up_s: float = 1.3
@export var max_health: float = 60.0
## Degrees per second around the core (sign = direction).
@export var orbit_deg_s: float = 14.0
@export var spin_deg_s: float = 900.0

var health: float = 60.0
var orbit_center := Vector3.ZERO
var orbit_radius_m: float = 9.0
var petal: Node3D

var _angle: float = 0.0
var _age: float = 0.0
var _cut_left: float = 0.0
var _active: bool = false
var _broken: bool = false
var _blade: Node3D
var _spin: float = 0.0


func _init() -> void:
	collision_layer = 1 << 8
	collision_mask = 0
	monitoring = false


func _ready() -> void:
	health = max_health
	_build()
	_apply_pose()


## Places the saw on the ring at `angle` rad around `center` and starts its wind-up.
func place(center: Vector3, radius_m: float, angle: float) -> void:
	orbit_center = center
	orbit_radius_m = radius_m
	_angle = angle
	_age = 0.0
	_active = false
	if is_inside_tree():
		_apply_pose()


func is_active() -> bool:
	return _active and not _broken


func is_broken() -> bool:
	return _broken


func get_angle() -> float:
	return _angle


## True when `p` (feet) is on the blade right now: close in plan and low enough.
func cuts_at(p: Vector3) -> bool:
	if not is_active():
		return false
	if p.y > global_position.y + CLEAR_HEIGHT_M:
		return false
	return Vector2(p.x - global_position.x, p.z - global_position.z).length() <= blade_radius_m


## Satchel blasts and melee call this. Not parryable, no weakpoint.
func apply_damage(amount: float, _source: Node = null) -> void:
	if _broken or amount <= 0.0:
		return
	health -= amount
	if health <= 0.0:
		_break()


func advance(delta: float, player: Node3D = null) -> void:
	if _broken:
		return
	_age += delta
	if not _active:
		_spin = minf(_spin + spin_deg_s * delta / maxf(wind_up_s, 0.1), spin_deg_s)
		if _age >= wind_up_s:
			_active = true
			if is_instance_valid(petal):
				petal.visible = false
			activated.emit()
	else:
		_angle += deg_to_rad(orbit_deg_s) * delta
		_spin = spin_deg_s
	_blade_spin(delta)
	_apply_pose()
	if _active and player != null and is_instance_valid(player):
		_cut_left += delta
		if _cut_left >= cut_tick_s:
			var bite: float = _cut_left
			_cut_left = 0.0
			if cuts_at(player.global_position) and player.has_method(&"apply_damage"):
				player.call(&"apply_damage", cut_dps * bite, self)
				player_cut.emit(player)


func _break() -> void:
	_broken = true
	monitorable = false
	collision_layer = 0
	broken.emit()
	if is_instance_valid(petal):
		petal.visible = false
	var tween: Tween = create_tween()
	tween.tween_property(self, "scale", Vector3(1.0, 0.05, 1.0), 0.3)
	tween.tween_callback(queue_free)


func _blade_spin(delta: float) -> void:
	if _blade != null:
		_blade.rotation.y += deg_to_rad(_spin) * delta


func _apply_pose() -> void:
	var local := Vector3(cos(_angle), 0.0, sin(_angle)) * orbit_radius_m
	position = orbit_center + local


func _build() -> void:
	_blade = Node3D.new()
	_blade.name = "Blade"
	add_child(_blade)
	# One mesh, two surfaces (hub, teeth): 2 draw items per saw, not 9, and no shadow (perf budget).
	var blade_mesh := ArrayMesh.new()
	var disc := CylinderMesh.new()
	disc.top_radius = blade_radius_m
	disc.bottom_radius = blade_radius_m
	disc.height = 0.12
	var hub_st := SurfaceTool.new()
	hub_st.append_from(disc, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.3, 0.0)))
	hub_st.set_material(_mat(HULL, false))
	hub_st.commit(blade_mesh)
	var box := BoxMesh.new()
	box.size = Vector3(0.45, 0.14, 0.3)
	var teeth_st := SurfaceTool.new()
	for i: int in 8:
		var a: float = TAU * float(i) / 8.0
		var at := Vector3(cos(a), 0.3, sin(a)) * blade_radius_m
		teeth_st.append_from(box, 0, Transform3D(Basis(Vector3.UP, -a), at))
	teeth_st.set_material(_mat(RED, true))
	teeth_st.commit(blade_mesh)
	var blade := MeshInstance3D.new()
	blade.name = "BladeMesh"
	blade.mesh = blade_mesh
	blade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_blade.add_child(blade)
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = blade_radius_m
	cyl.height = 0.8
	shape.shape = cyl
	shape.position.y = 0.4
	add_child(shape)


func _mat(color: Color, glow: bool) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = 0.5
	mat.roughness = 0.5
	if glow:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = 1.4
	return mat
