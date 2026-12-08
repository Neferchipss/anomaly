class_name EnemyAudioLoopPool
extends Node
## Shared arena voice-cap coordinator for enemy positional presence loops (#231).
## Enforces `Tune.data.enemy_audio_max_loops` so 8+ simultaneous enemies stay readable instead of
## collapsing into audio mud. Mirrors `AttackTokenPool` discovery via group `&"enemy_audio_loop_pool"`.
##
## Selection priority (Left 4 Dead / DOOM Eternal mix hierarchy):
## 1. Type diversity first: the closest alive enemy of each distinct `cue_id` gets priority up to the cap
##    so a flanking Pouncer is never drowned out by a pack of Claws.
## 2. Fill remaining slots by nearest distance to the listener, with `enemy_audio_switch_hysteresis_m`
##    stability bias for currently active voices.

const POOL_GROUP := &"enemy_audio_loop_pool"

signal active_loops_changed(active_count: int, registered_count: int)

## Optional explicit listener node (used by deterministic tests and staged proof scenes).
var listener_override: Node3D

static var _pending: EnemyAudioLoopPool

var _entries: Array[AudioStreamPlayer3D] = []
var _active: Array[AudioStreamPlayer3D] = []
var _refresh_accum_s: float = 0.0


func _ready() -> void:
	if not is_in_group(POOL_GROUP):
		add_to_group(POOL_GROUP)


func _process(delta: float) -> void:
	if _entries.is_empty():
		return
	_refresh_accum_s += delta
	var interval: float = maxf(Tune.data.enemy_audio_pool_refresh_s, 0.02)
	if _refresh_accum_s >= interval:
		_refresh_accum_s = 0.0
		refresh()


## Returns the existing pool in `tree`, or creates and attaches one automatically.
static func get_for_tree(tree: SceneTree) -> EnemyAudioLoopPool:
	if tree == null:
		return null
	var existing: Node = tree.get_first_node_in_group(POOL_GROUP)
	if existing is EnemyAudioLoopPool and is_instance_valid(existing):
		return existing as EnemyAudioLoopPool
	# Not in the tree (so not in the group) until the deferred add runs: hand out the same one meanwhile.
	if is_instance_valid(_pending) and not _pending.is_inside_tree():
		return _pending
	var created := EnemyAudioLoopPool.new()
	created.name = "EnemyAudioLoopPool"
	created.add_to_group(POOL_GROUP)
	_pending = created
	# Deferred: enemies saved in a level ask for the pool while the level is blocked for `add_child()`.
	var parent_node: Node = tree.current_scene if tree.current_scene != null else tree.root
	parent_node.add_child.call_deferred(created)
	return created


## Convenience wrapper to find or create the pool for a node inside the scene tree.
static func get_for_node(node: Node) -> EnemyAudioLoopPool:
	if node == null or not node.is_inside_tree():
		return null
	return get_for_tree(node.get_tree())


## Returns the configured simultaneous loop cap from `Tune.data`.
func get_cap() -> int:
	return maxi(Tune.data.enemy_audio_max_loops, 0)


func set_listener_override(node: Node3D) -> void:
	listener_override = node
	refresh()


func get_listener_position() -> Vector3:
	if listener_override != null and is_instance_valid(listener_override) and listener_override.is_inside_tree():
		return listener_override.global_position
	if is_inside_tree():
		var vp: Viewport = get_viewport()
		if vp != null:
			var cam: Camera3D = vp.get_camera_3d()
			if cam != null and is_instance_valid(cam):
				return cam.global_position
		var player: Node3D = get_tree().get_first_node_in_group(&"player") as Node3D
		if player != null and is_instance_valid(player):
			return player.global_position
	return Vector3.ZERO


func register_loop(entry: AudioStreamPlayer3D) -> void:
	if entry == null or not is_instance_valid(entry):
		return
	if not _entries.has(entry):
		_entries.append(entry)
	refresh()


func unregister_loop(entry: AudioStreamPlayer3D) -> void:
	var idx: int = _entries.find(entry)
	if idx != -1:
		_entries.remove_at(idx)
	var active_idx: int = _active.find(entry)
	if active_idx != -1:
		_active.remove_at(active_idx)
	if entry != null and is_instance_valid(entry) and entry.has_method(&"set_pool_active"):
		entry.call(&"set_pool_active", false)
	refresh()


func get_registered_count() -> int:
	_prune_invalid()
	return _entries.size()


func get_active_count() -> int:
	_prune_invalid()
	var count: int = 0
	for entry: AudioStreamPlayer3D in _active:
		if is_instance_valid(entry) and entry.has_method(&"is_loop_active") and bool(entry.call(&"is_loop_active")):
			count += 1
	return count


func get_active_count_for_cue(cue_id: StringName) -> int:
	_prune_invalid()
	var count: int = 0
	for entry: AudioStreamPlayer3D in _active:
		if not is_instance_valid(entry):
			continue
		if entry.has_method(&"is_loop_active") and not bool(entry.call(&"is_loop_active")):
			continue
		if entry.has_method(&"get_cue_id") and (entry.call(&"get_cue_id") as StringName) == cue_id:
			count += 1
	return count


func get_registered_entries() -> Array[AudioStreamPlayer3D]:
	_prune_invalid()
	return _entries.duplicate()


func get_active_entries() -> Array[AudioStreamPlayer3D]:
	_prune_invalid()
	return _active.duplicate()


## Stops and clears every registered loop (useful between tests or arena resets).
func clear_all() -> void:
	for entry: AudioStreamPlayer3D in _entries:
		if is_instance_valid(entry) and entry.has_method(&"set_pool_active"):
			entry.call(&"set_pool_active", false)
	_entries.clear()
	_active.clear()
	active_loops_changed.emit(0, 0)


## Re-evaluates all registered loops against the listener position and `Tune.data.enemy_audio_max_loops`.
func refresh() -> void:
	_prune_invalid()
	var cap: int = get_cap()
	var hysteresis: float = maxf(Tune.data.enemy_audio_switch_hysteresis_m, 0.0)
	var listener_pos: Vector3 = get_listener_position()
	var prev_active: Array[AudioStreamPlayer3D] = _active.duplicate()

	var candidates: Array[Dictionary] = []
	for entry: AudioStreamPlayer3D in _entries:
		var eligible: bool = (
			entry.is_inside_tree()
			and entry.has_method(&"is_eligible_for_loop")
			and bool(entry.call(&"is_eligible_for_loop"))
		)
		if not eligible:
			if entry.has_method(&"set_pool_active"):
				entry.call(&"set_pool_active", false)
			continue
		var raw_dist: float = entry.global_position.distance_to(listener_pos)
		var was_active: bool = prev_active.has(entry)
		var eff_dist: float = maxf(raw_dist - (hysteresis if was_active else 0.0), 0.0)
		var cue_id: StringName = entry.call(&"get_cue_id") as StringName if entry.has_method(&"get_cue_id") else &""
		candidates.append({
			"entry": entry,
			"cue_id": cue_id,
			"raw_dist": raw_dist,
			"eff_dist": eff_dist,
			"id": entry.get_instance_id(),
		})

	candidates.sort_custom(_sort_candidate)

	var selected: Array[AudioStreamPlayer3D] = []
	if cap > 0 and not candidates.is_empty():
		# Pass 1: guarantee representation for each distinct enemy cue type (closest per type).
		var seen_cues: Dictionary = {}
		for rec: Dictionary in candidates:
			if selected.size() >= cap:
				break
			var cue_id: StringName = rec["cue_id"] as StringName
			if not seen_cues.has(cue_id):
				seen_cues[cue_id] = true
				selected.append(rec["entry"] as AudioStreamPlayer3D)

		# Pass 2: fill remaining cap slots with the next closest enemies overall.
		for rec: Dictionary in candidates:
			if selected.size() >= cap:
				break
			var entry: AudioStreamPlayer3D = rec["entry"] as AudioStreamPlayer3D
			if not selected.has(entry):
				selected.append(entry)

	# Stop displaced loops first so active count never transiently spikes above `cap`.
	for entry: AudioStreamPlayer3D in _entries:
		if not selected.has(entry) and entry.has_method(&"set_pool_active"):
			entry.call(&"set_pool_active", false)

	# Start/keep selected loops within cap.
	for entry: AudioStreamPlayer3D in selected:
		if entry.has_method(&"set_pool_active"):
			entry.call(&"set_pool_active", true)

	_active = selected
	if _active != prev_active:
		active_loops_changed.emit(_active.size(), _entries.size())


func _prune_invalid() -> void:
	for i: int in range(_entries.size() - 1, -1, -1):
		var entry: AudioStreamPlayer3D = _entries[i]
		if not is_instance_valid(entry) or not entry.is_inside_tree():
			_entries.remove_at(i)
	for i: int in range(_active.size() - 1, -1, -1):
		var entry: AudioStreamPlayer3D = _active[i]
		if not is_instance_valid(entry) or not entry.is_inside_tree():
			_active.remove_at(i)


static func _sort_candidate(a: Dictionary, b: Dictionary) -> bool:
	var eff_a: float = float(a["eff_dist"])
	var eff_b: float = float(b["eff_dist"])
	if not is_equal_approx(eff_a, eff_b):
		return eff_a < eff_b
	var raw_a: float = float(a["raw_dist"])
	var raw_b: float = float(b["raw_dist"])
	if not is_equal_approx(raw_a, raw_b):
		return raw_a < raw_b
	return int(a["id"]) < int(b["id"])
