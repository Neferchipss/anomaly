extends RefCounted
## Walks the real player to a point with the same actions a player holds (#2119): a route over the
## level's static colliders, a jump at a knee-high wall, and when it stops moving a jump, a side step and
## a grapple to a hook that is nearer the goal.

const BotNavScript := preload("res://tools/bot/bot_nav.gd")
const ARRIVE_M := 0.4
const WAYPOINT_M := 0.6
const REPATH_S := 0.5
const CHECK_S := 0.75
const MOVED_M := 0.35
const SIDE_STEP_S := 0.6
## Stops in a row after which it backs off too, and after which it maps the level again (a door opened).
const BACK_AFTER := 3
const REBAKE_AFTER := 5
const PROBE_M := 0.9
const HOOK_RANGE_M := 30.0
## A jump is held this long, as a player holds the key over a wall.
const JUMP_HOLD_S := 0.45
const ACTIONS: Array[StringName] = [&"move_forward", &"move_back", &"move_left", &"move_right", &"jump", &"grapple"]

var _nav: BotNavScript = BotNavScript.new()
var _path := PackedVector3Array()
var _index: int = 0
var _repath: float = 0.0
var _goal := Vector3.INF
var _check: float = 0.0
var _last_pos := Vector3.ZERO
var _side_left: float = 0.0
var _side: float = 1.0
var _stops: int = 0
var _hook: Node3D = null
var _aim_left: float = 0.0
var _jump_left: float = 0.0
var _back_left: float = 0.0
var _world: Node = null


func bake(world: Node) -> void:
	_world = world
	_nav.bake(world)
	_repath = 0.0


func free_map() -> void:
	_nav.free_map()


func release() -> void:
	for action: StringName in ACTIONS:
		Input.action_release(action)


## One physics tick towards `goal`.
func step(player: CharacterBody3D, goal: Vector3, delta: float) -> void:
	_jump_left -= delta
	if _jump_left <= 0.0:
		Input.action_release(&"jump")
	Input.action_release(&"grapple")
	var camera := player.get_node_or_null(^"Camera") as Camera3D
	if _hook != null:
		_pull(player, camera, delta)
		return
	_repath -= delta
	if _repath <= 0.0 or goal.distance_to(_goal) > 2.0:
		_repath = REPATH_S
		_goal = goal
		_path = _nav.path(player.global_position, goal)
		_index = 0
	while _index < _path.size() - 1 and _flat(player.global_position, _path[_index]) <= WAYPOINT_M:
		_index += 1
	var next: Vector3 = _path[_index] if _index < _path.size() else goal
	var to := Vector3(next.x - player.global_position.x, 0.0, next.z - player.global_position.z)
	if to.length() < ARRIVE_M:
		Input.action_release(&"move_forward")
		return
	var dir: Vector3 = to.normalized()
	player.rotation.y = atan2(-dir.x, -dir.z)
	if camera != null:
		camera.rotation.x = 0.0
	_back_left -= delta
	if _back_left > 0.0:
		Input.action_release(&"move_forward")
		Input.action_press(&"move_back")
	else:
		Input.action_release(&"move_back")
		Input.action_press(&"move_forward")
	_side_left -= delta
	Input.action_release(&"move_left")
	Input.action_release(&"move_right")
	if _side_left > 0.0:
		Input.action_press(&"move_right" if _side > 0.0 else &"move_left")
	if player.is_on_floor() and _wall_ahead(player, dir, 0.3) and not _wall_ahead(player, dir, 1.4):
		_jump()
	_check += delta
	if _check < CHECK_S:
		return
	_check = 0.0
	var moved: float = _flat(player.global_position, _last_pos)
	_last_pos = player.global_position
	if moved >= MOVED_M:
		_stops = 0
		return
	_stops += 1
	_repath = 0.0
	_side = -_side
	# Each stop in a row swings wider, to get round what a short step does not.
	_side_left = SIDE_STEP_S * mini(_stops, 4)
	if _stops >= BACK_AFTER:
		_back_left = SIDE_STEP_S
	if _stops >= REBAKE_AFTER and _world != null:
		bake(_world)
		_stops = 0
	_jump()
	if _stops >= 2:
		_hook = _hook_toward(player, camera, goal)
		_aim_left = 0.2


func _jump() -> void:
	if _jump_left > -0.1:
		return
	_jump_left = JUMP_HOLD_S
	Input.action_press(&"jump")


## Aims at the chosen hook, then presses grapple.
func _pull(player: CharacterBody3D, camera: Camera3D, delta: float) -> void:
	if not is_instance_valid(_hook) or camera == null:
		_hook = null
		return
	Input.action_release(&"move_forward")
	var to: Vector3 = _hook.global_position - camera.global_position
	player.rotation.y = atan2(-to.x, -to.z)
	camera.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
	_aim_left -= delta
	if _aim_left <= 0.0:
		Input.action_press(&"grapple")
		_hook = null
		_stops = 0


func _hook_toward(player: CharacterBody3D, camera: Camera3D, goal: Vector3) -> Node3D:
	if camera == null:
		return null
	var best: Node3D = null
	var best_d: float = _flat(player.global_position, goal) - 2.0
	for node: Node in player.get_tree().get_nodes_in_group(&"grapple_point"):
		var point := node as Node3D
		if point == null or camera.global_position.distance_to(point.global_position) > HOOK_RANGE_M:
			continue
		var d: float = _flat(point.global_position, goal)
		if d < best_d:
			best = point
			best_d = d
	return best


func _wall_ahead(player: CharacterBody3D, dir: Vector3, height: float) -> bool:
	var from: Vector3 = player.global_position + Vector3(0.0, height, 0.0)
	var query := PhysicsRayQueryParameters3D.create(from, from + dir * PROBE_M)
	query.exclude = [player.get_rid()]
	var hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(query)
	return not hit.is_empty() and (hit["normal"] as Vector3).y <= 0.5


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
