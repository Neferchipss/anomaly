class_name MeleeTokenPool
extends RefCounted
## Global melee attack-token coordinator (council D-001 shared combat rule).
## Caps simultaneous melee attackers across the arena to `Tune.data.enemy_max_melee_attackers`
## so packs create spatial pressure without instant cheap burst deaths.

static var _holders: Array[int] = []


## Attempts to claim a melee attack token for `attacker`.
## Returns `true` if `attacker` already holds a token or a slot was free.
static func request_token(attacker: Node, max_tokens: int = -1) -> bool:
	if not is_instance_valid(attacker):
		return false
	_prune_invalid()
	var id: int = attacker.get_instance_id()
	if _holders.has(id):
		return true
	var limit: int = max_tokens if max_tokens > 0 else _resolve_limit()
	if _holders.size() >= limit:
		return false
	_holders.append(id)
	return true


## Releases any melee attack token held by `attacker`.
static func release_token(attacker: Node) -> void:
	if attacker == null:
		return
	var id: int = attacker.get_instance_id()
	var idx: int = _holders.find(id)
	if idx >= 0:
		_holders.remove_at(idx)
	_prune_invalid()


## Returns `true` if `attacker` currently holds an active melee attack token.
static func has_token(attacker: Node) -> bool:
	if not is_instance_valid(attacker):
		return false
	_prune_invalid()
	return _holders.has(attacker.get_instance_id())


## Returns the number of currently active melee token holders.
static func active_count() -> int:
	_prune_invalid()
	return _holders.size()


## Clears all active tokens (used between arenas or in headless tests).
static func clear_all() -> void:
	_holders.clear()


static func _resolve_limit() -> int:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree != null:
		var tune_node: Node = tree.root.get_node_or_null(^"Tune")
		if tune_node != null and tune_node.get("data") != null:
			return maxi(1, int(tune_node.get("data").enemy_max_melee_attackers))
	return 2


static func _prune_invalid() -> void:
	var i: int = _holders.size() - 1
	while i >= 0:
		var obj: Object = instance_from_id(_holders[i])
		if obj == null or not is_instance_valid(obj):
			_holders.remove_at(i)
		elif obj is Node and not (obj as Node).is_inside_tree():
			_holders.remove_at(i)
		i -= 1
