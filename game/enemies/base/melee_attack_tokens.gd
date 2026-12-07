class_name MeleeAttackTokens
extends RefCounted
## Global melee attack-token pool per council D-001 shared combat rules.
## Caps simultaneous melee attackers (default `Tune.data.enemy_max_melee_attackers` = 2)
## so packs fan out and pressure instead of landing unavoidable simultaneous hits.

static var _holders: Array[Node] = []


static func request(attacker: Node, max_tokens: int = -1) -> bool:
	_prune()
	if attacker == null or not is_instance_valid(attacker):
		return false
	if _holders.has(attacker):
		return true
	var cap: int = max_tokens if max_tokens > 0 else Tune.data.enemy_max_melee_attackers
	if _holders.size() >= cap:
		return false
	_holders.append(attacker)
	return true


static func release(attacker: Node) -> void:
	_prune()
	_holders.erase(attacker)


static func has_token(attacker: Node) -> bool:
	_prune()
	return _holders.has(attacker)


static func active_count() -> int:
	_prune()
	return _holders.size()


static func clear_all() -> void:
	_holders.clear()


static func _prune() -> void:
	var i: int = _holders.size() - 1
	while i >= 0:
		var holder: Node = _holders[i]
		if holder == null or not is_instance_valid(holder) or not holder.is_inside_tree():
			_holders.remove_at(i)
		i -= 1
