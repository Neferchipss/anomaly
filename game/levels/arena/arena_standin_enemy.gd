class_name ArenaStandinEnemy
extends CharacterBody3D
## Moving placeholder capsule enemy for arena tests and `arena_demo.tscn`.
## Walks toward the player, takes hitscan damage via `apply_damage`, and emits `Events.enemy_killed`.
## TODO(damage-contract): Replace stand-in health / `apply_damage` with a `Damageable` child
## component once contract `damage` (health/weakpoints task) merges.

const PlayerScript := preload("res://player/player.gd")
const FLASH_S := 0.06
const BASE_COLOR := Color(0.7608, 0.2275, 0.4314, 1.0)
const STOP_DISTANCE_M := 1.6

signal died(source: Node)

## Optional health override; values <= 0 read `Tune.data.arena_standin_enemy_health`.
@export var max_health_override: float = -1.0
## Optional move speed override (m/s); values <= 0 read `Tune.data.arena_standin_enemy_speed`.
@export var move_speed_override: float = -1.0

var health: float = 0.0

var _dead: bool = false
var _target: Node3D = null
var _body_material: StandardMaterial3D = null

@onready var _mesh: MeshInstance3D = %BodyMesh


func _ready() -> void:
	health = max_health_override if max_health_override > 0.0 else Tune.data.arena_standin_enemy_health
	var mat := StandardMaterial3D.new()
	mat.albedo_color = BASE_COLOR
	mat.roughness = 0.85
	_body_material = mat
	if _mesh != null:
		_mesh.set_surface_override_material(0, _body_material)
	if _target == null:
		_target = _find_player()


func _physics_process(delta: float) -> void:
	if _dead:
		return
	if not is_on_floor():
		velocity.y -= Tune.data.player_gravity_mps2 * delta
	if _target == null or not is_instance_valid(_target):
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return
	var to_target := Vector3(
		_target.global_position.x - global_position.x,
		0.0,
		_target.global_position.z - global_position.z,
	)
	if to_target.length() > STOP_DISTANCE_M:
		var dir: Vector3 = to_target.normalized()
		if is_on_wall():
			var wall_n: Vector3 = get_wall_normal()
			wall_n.y = 0.0
			if wall_n.length_squared() > 0.001:
				wall_n = wall_n.normalized()
				var tangent_a := Vector3(-wall_n.z, 0.0, wall_n.x)
				var tangent_b := -tangent_a
				var slide_dir: Vector3 = tangent_a if tangent_a.dot(dir) >= tangent_b.dot(dir) else tangent_b
				dir = (dir * 0.25 + slide_dir * 0.75).normalized()
		var speed: float = move_speed_override if move_speed_override > 0.0 \
				else Tune.data.arena_standin_enemy_speed
		velocity.x = dir.x * speed
		velocity.z = dir.z * speed
		rotation.y = atan2(-dir.x, -dir.z)
	else:
		velocity.x = 0.0
		velocity.z = 0.0
	move_and_slide()


func set_target(node: Node3D) -> void:
	_target = node


func is_dead() -> bool:
	return _dead


## Stand-in damage hook matching `MultiF`'s `apply_damage(amount, source)` call.
## TODO(damage-contract): Move to `Damageable` child node when contract `damage` merges.
func apply_damage(amount: float, source: Node) -> void:
	if _dead or amount <= 0.0:
		return
	health = maxf(0.0, health - amount)
	_flash_hit()
	if health <= 0.0:
		_die(source)


func kill(source: Node = null) -> void:
	_die(source)


func _die(source: Node) -> void:
	if _dead:
		return
	_dead = true
	set_physics_process(false)
	died.emit(source)
	Events.enemy_killed.emit(self, false)
	queue_free()


func _flash_hit() -> void:
	if _body_material == null or not is_inside_tree():
		return
	_body_material.albedo_color = Color.WHITE
	create_tween().tween_property(_body_material, "albedo_color", BASE_COLOR, FLASH_S).set_delay(FLASH_S)


func _find_player() -> Node3D:
	var tree: SceneTree = get_tree()
	if tree == null:
		return null
	var grouped: Node = tree.get_first_node_in_group(&"player")
	if grouped is Node3D:
		return grouped as Node3D
	return _search_for_player(tree.root)


func _search_for_player(node: Node) -> Node3D:
	if node is PlayerScript:
		return node as Node3D
	for child: Node in node.get_children():
		var found: Node3D = _search_for_player(child)
		if found != null:
			return found
	return null
