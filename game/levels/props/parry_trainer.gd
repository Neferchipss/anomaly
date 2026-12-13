extends Node3D
## A scrap post with a swinging pipe arm for the parry lesson (#1955): a slow wind-up with the cyan
## tell, then a swing that does no damage. A missed swing just repeats. Faces +Z (the player comes
## from there). Only swings while `active` and the player stands within reach.

signal parried()

const AttackScript := preload("res://combat/parryable_attack.gd")
const SHADER: Shader = preload("res://shaders/comic/spatial_comic_surface.gdshader")
const CYAN := Color("35e0ff")
const WOOD := Color(0.541, 0.439, 0.322)
const STEEL := Color(0.314, 0.325, 0.345)
const REACH_M := 4.0
const WIND_UP_S := 1.4
const REST_S := 1.2
## Yaw of the arm: at rest, wound back, and at the end of the swing (degrees).
const REST_DEG := 0.0
const WOUND_DEG := 110.0
const HIT_DEG := -20.0
## The last part of the wind-up, when a press is certain to parry.
const PRESS_NOW_S := 0.1

var active: bool = false

var _t: float = -1.0
var _rest_left: float = 0.0
var _attack: AttackScript
var _arm: Node3D
var _tell: StandardMaterial3D


func _ready() -> void:
	_box(self, Vector3(0.3, 1.9, 0.3), Vector3(0.0, 0.95, 0.0), _paint(WOOD))
	_box(self, Vector3(1.0, 0.15, 1.0), Vector3(0.0, 0.08, 0.0), _paint(STEEL))
	_arm = Node3D.new()
	_arm.position = Vector3(0.0, 1.55, 0.0)
	add_child(_arm)
	_box(_arm, Vector3(0.12, 0.12, 1.5), Vector3(0.0, 0.0, 0.85), _paint(STEEL))
	_tell = StandardMaterial3D.new()
	_tell.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_tell.albedo_color = STEEL
	_box(_arm, Vector3(0.34, 0.34, 0.34), Vector3(0.0, 0.0, 1.65), _tell)
	_attack = AttackScript.new()
	_attack.damage = 0.0
	_attack.attacker = self
	add_child(_attack)
	_attack.parried.connect(func(_by: Node) -> void:
		_stop()
		parried.emit())


func _physics_process(delta: float) -> void:
	if _rest_left > 0.0:
		_rest_left -= delta
		return
	var player: Node3D = EnemyBase.find_player_cached(get_tree())
	if _t < 0.0:
		if active and player != null and player.global_position.distance_to(global_position) <= REACH_M:
			_t = 0.0
			_attack.arm()
			_tell.albedo_color = CYAN
		return
	_t += delta
	_arm.rotation.y = deg_to_rad(lerpf(REST_DEG, WOUND_DEG, minf(_t / WIND_UP_S, 1.0)))
	if _t < WIND_UP_S:
		return
	# Strike only into an open parry window: a miss then costs nothing, not even a damage flash.
	var parry: Node = player.get_node_or_null(^"Abilities/Parry") if player != null else null
	if parry != null and bool(parry.call(&"is_window_open")) and _faced_by(player):
		_arm.rotation.y = deg_to_rad(HIT_DEG)
		_attack.strike(player)
	elif _t >= WIND_UP_S + Tune.data.parry_late_grace_s:
		_arm.rotation.y = deg_to_rad(HIT_DEG)
		_stop()


## True in the moment a press is sure to parry.
func is_about_to_hit() -> bool:
	return _t >= WIND_UP_S - PRESS_NOW_S


func _faced_by(player: Node3D) -> bool:
	var to: Vector3 = global_position - player.global_position
	to.y = 0.0
	var ahead: Vector3 = -player.global_basis.z
	ahead.y = 0.0
	return to.length_squared() < 0.01 or rad_to_deg(ahead.angle_to(to)) <= Tune.data.parry_arc_deg * 0.5


func _stop() -> void:
	_t = -1.0
	_rest_left = REST_S
	_attack.disarm()
	_tell.albedo_color = STEEL
	create_tween().tween_property(_arm, "rotation:y", deg_to_rad(REST_DEG), 0.4)


func _paint(color: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("albedo_color", color)
	m.set_shader_parameter("roughness_value", 0.9)
	m.set_shader_parameter("specular_strength", 0.1)
	return m


func _box(parent: Node3D, size: Vector3, at: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = at
	parent.add_child(mi)
