class_name AttackTokenPool
extends Node
## Shared arena attack-token coordinator enforcing D-001's simultaneous attack caps.
## Limits active attackers to `Tune.data.enemy_attack_tokens_melee` (2) and
## `Tune.data.enemy_attack_tokens_ranged` (1), blocks off-screen attack starts when
## `Tune.data.enemy_attack_require_onscreen` is enabled, and auto-reclaims stale or freed holders.

const POOL_GROUP := &"enemy_attack_token_pool"

enum AttackKind {
	MELEE,
	RANGED,
}

signal token_granted(attacker: Node3D, kind: AttackKind)
signal token_released(attacker: Node3D, kind: AttackKind)


class TokenLease:
	var attacker: Node3D
	var kind: AttackKind
	var held_s: float = 0.0

	func _init(p_attacker: Node3D, p_kind: AttackKind) -> void:
		attacker = p_attacker
		kind = p_kind


## If true and no active Camera3D exists in the viewport (e.g. camera-less unit tests),
## attackers are treated as on-screen. Whenever a Camera3D exists, frustum checks apply.
@export var allow_when_no_camera: bool = true

var _leases: Array[TokenLease] = []


func _ready() -> void:
	if not is_in_group(POOL_GROUP):
		add_to_group(POOL_GROUP)


func _process(delta: float) -> void:
	_prune_and_advance(delta)


## Returns the existing pool in `tree`, or creates and attaches one automatically.
static func get_for_tree(tree: SceneTree) -> AttackTokenPool:
	if tree == null:
		return null
	var existing: Node = tree.get_first_node_in_group(POOL_GROUP)
	if existing is AttackTokenPool and is_instance_valid(existing):
		return existing as AttackTokenPool
	var created := AttackTokenPool.new()
	created.name = "AttackTokenPool"
	created.add_to_group(POOL_GROUP)
	var parent_node: Node = tree.current_scene if tree.current_scene != null else tree.root
	parent_node.add_child(created)
	return created


## Convenience wrapper to find or create the pool for a node inside the scene tree.
static func get_for_node(node: Node) -> AttackTokenPool:
	if node == null or not node.is_inside_tree():
		return null
	return get_for_tree(node.get_tree())


## Returns the configured D-001 cap for `kind` from `Tune.data`.
func get_cap(kind: AttackKind) -> int:
	if kind == AttackKind.MELEE:
		return maxi(Tune.data.enemy_attack_tokens_melee, 0)
	return maxi(Tune.data.enemy_attack_tokens_ranged, 0)


## Requests an attack token of `kind` for `attacker`.
## Fails if `attacker` is invalid/dead, off-screen (when required), or the cap for `kind` is full.
func request_token(attacker: Node3D, kind: AttackKind, camera_override: Camera3D = null) -> bool:
	_prune_and_advance(0.0)
	if attacker == null or not is_instance_valid(attacker):
		return false
	if attacker.has_method(&"is_alive") and not bool(attacker.call(&"is_alive")):
		return false
	if attacker.has_method(&"is_staggered") and bool(attacker.call(&"is_staggered")):
		return false

	var existing: TokenLease = _find_lease(attacker)
	if existing != null and existing.kind == kind:
		if Tune.data.enemy_attack_require_onscreen and not is_attacker_on_screen(attacker, camera_override):
			release_token(attacker)
			return false
		existing.held_s = 0.0
		return true

	if Tune.data.enemy_attack_require_onscreen and not is_attacker_on_screen(attacker, camera_override):
		return false

	if active_count(kind) >= get_cap(kind):
		return false

	if existing != null:
		release_token(attacker)

	var lease := TokenLease.new(attacker, kind)
	_leases.append(lease)
	var exit_cb := Callable(self, &"_on_attacker_tree_exiting").bind(attacker)
	if not attacker.tree_exiting.is_connected(exit_cb):
		attacker.tree_exiting.connect(exit_cb, CONNECT_ONE_SHOT)
	token_granted.emit(attacker, kind)
	return true


## Releases any token currently held by `attacker`.
func release_token(attacker: Node3D) -> void:
	for i: int in range(_leases.size() - 1, -1, -1):
		var lease: TokenLease = _leases[i]
		if lease.attacker == attacker:
			var kind: AttackKind = lease.kind
			_leases.remove_at(i)
			token_released.emit(attacker, kind)


## Returns true if `attacker` currently holds a token (optionally filtered to a specific `AttackKind`).
func has_token(attacker: Node3D, kind_filter: int = -1) -> bool:
	_prune_and_advance(0.0)
	var lease: TokenLease = _find_lease(attacker)
	if lease == null:
		return false
	if kind_filter >= 0 and int(lease.kind) != kind_filter:
		return false
	return true


## Number of currently active tokens of `kind`.
func active_count(kind: AttackKind) -> int:
	_prune_and_advance(0.0)
	var count: int = 0
	for lease: TokenLease in _leases:
		if lease.kind == kind:
			count += 1
	return count


## Remaining available slots for `kind`.
func available_count(kind: AttackKind) -> int:
	return maxi(get_cap(kind) - active_count(kind), 0)


## Releases all held tokens (e.g. on arena reset).
func clear_all() -> void:
	var snapshot: Array[TokenLease] = _leases.duplicate()
	_leases.clear()
	for lease: TokenLease in snapshot:
		token_released.emit(lease.attacker, lease.kind)


## Checks whether `attacker` is inside the active camera's view frustum.
func is_attacker_on_screen(attacker: Node3D, camera_override: Camera3D = null) -> bool:
	if attacker == null or not is_instance_valid(attacker):
		return false
	var cam: Camera3D = camera_override
	if cam == null and is_inside_tree():
		var vp: Viewport = get_viewport()
		if vp != null:
			cam = vp.get_camera_3d()
	if cam == null and attacker.is_inside_tree():
		var attacker_vp: Viewport = attacker.get_viewport()
		if attacker_vp != null:
			cam = attacker_vp.get_camera_3d()
	if cam == null:
		return allow_when_no_camera

	var check_point: Vector3 = attacker.global_position + Vector3(0.0, 1.0, 0.0)
	if attacker.has_method(&"get_attack_visibility_point"):
		check_point = attacker.call(&"get_attack_visibility_point") as Vector3
	if cam.is_position_behind(check_point):
		return false
	return cam.is_position_in_frustum(check_point)


func _find_lease(attacker: Node3D) -> TokenLease:
	for lease: TokenLease in _leases:
		if lease.attacker == attacker:
			return lease
	return null


func _prune_and_advance(delta: float) -> void:
	var max_hold_s: float = maxf(Tune.data.enemy_token_max_hold_s, 0.1)
	for i: int in range(_leases.size() - 1, -1, -1):
		var lease: TokenLease = _leases[i]
		lease.held_s += delta
		var dead_or_invalid: bool = not is_instance_valid(lease.attacker)
		if not dead_or_invalid and lease.attacker.has_method(&"is_alive"):
			dead_or_invalid = not bool(lease.attacker.call(&"is_alive"))
		if dead_or_invalid or lease.held_s >= max_hold_s:
			var removed_attacker: Node3D = lease.attacker if is_instance_valid(lease.attacker) else null
			var removed_kind: AttackKind = lease.kind
			_leases.remove_at(i)
			token_released.emit(removed_attacker, removed_kind)


func _on_attacker_tree_exiting(attacker: Node3D) -> void:
	release_token(attacker)
