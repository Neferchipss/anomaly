extends RefCounted
## Headless test for the Scrap Kites in Level 5 Arena 1, The Furnace Foundry (#1177).
## Runs the real arena: the player walks onto the trigger ring, waves start, their chutes spawn the Kites,
## then 10 simulated seconds run. Every physics frame: each Kite's top stays at least kite_ceiling_margin_m
## under the hall ceiling, and no Kite moves less than 2 m in any 3 s window that the player spends in view.
## Prints the highest Kite y it saw.

const SCENE_PATH := "res://levels/level5/l5_a1_furnace_foundry.tscn"
const RUN_S := 10.0
const STILL_WINDOW_S := 3.0
const STILL_MIN_M := 2.0
const MAX_FRAMES := 4000

var _failed: Array[String] = []


## Adds up the physics deltas the arena actually ticks with (Engine.time_scale included).
class SimClock:
	extends Node
	var elapsed: float = 0.0

	func _physics_process(delta: float) -> void:
		elapsed += delta


func fail(msg: String) -> void:
	_failed.append(msg)


func test_l5_kites_under_ceiling_and_never_still() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	if scene == null:
		fail("failed to load %s" % SCENE_PATH)
		return
	var clock := SimClock.new()
	scene.add_child(clock)
	var player: Node3D = scene.get_node("Player")
	# The arena is baked (#1808): the ceiling is the collider of the same name in BakedCollision.
	var ceiling: CollisionShape3D = scene.get_node("BakedCollision/Ceiling") as CollisionShape3D
	var ceiling_y: float = ceiling.global_position.y - (ceiling.shape as BoxShape3D).size.y * 0.5
	var margin: float = Tune.data.kite_ceiling_margin_m
	var arena: Node = scene.get_node("Arena")
	# Walking onto the trigger ring locks the arena and starts Wave 1 (2 Kites in its chutes).
	player.global_position = (scene.get_node("Arena/TriggerVolume") as Node3D).global_position
	await _ticks(tree, 4)
	if not bool(arena.call("is_active")):
		fail("arena did not start when the player reached the trigger ring")

	var highest_y: float = -INF
	var highest_top: float = -INF
	var lowest_clearance: float = INF
	var kite_ids: Dictionary[int, bool] = {}
	var still_checks: int = 0
	var still_worst: float = INF
	# Per Kite: [time, position] samples, and the time its current in-view streak began.
	var samples: Dictionary[int, Array] = {}
	var streak_start: Dictionary[int, float] = {}
	var frames: int = 0
	while clock.elapsed < RUN_S and frames < MAX_FRAMES:
		await tree.physics_frame
		frames += 1
		var now: float = clock.elapsed
		var in_view: bool = _player_in_view(arena, player)
		for node: Node in tree.get_nodes_in_group(&"scrap_kite"):
			var kite := node as Node3D
			if kite == null or not scene.is_ancestor_of(kite) or kite.get("is_dead") == true:
				continue
			var id: int = kite.get_instance_id()
			kite_ids[id] = true
			var pos: Vector3 = kite.global_position
			var top: float = _kite_top(kite)
			highest_y = maxf(highest_y, pos.y)
			highest_top = maxf(highest_top, top)
			lowest_clearance = minf(lowest_clearance, ceiling_y - top)
			if top > ceiling_y - margin + 0.0001:
				fail("t=%.2fs Kite %s top %.2f m is within %.1f m of the %.1f m ceiling" % [now, kite.name, top, margin, ceiling_y])

			if not in_view:
				streak_start[id] = INF
			elif not streak_start.has(id) or is_inf(streak_start[id]):
				streak_start[id] = now
			if not samples.has(id):
				samples[id] = []
			var track: Array = samples[id]
			track.append([now, pos])
			# The window [now - 3 s, now] must lie entirely in view and the Kite must have lived through it.
			if in_view and float(streak_start[id]) <= now - STILL_WINDOW_S + 0.0001:
				var past: Array = _sample_at_or_before(track, now - STILL_WINDOW_S)
				if not past.is_empty():
					still_checks += 1
					var moved: float = (pos - (past[1] as Vector3)).length()
					still_worst = minf(still_worst, moved)
					if moved < STILL_MIN_M:
						fail("t=%.2fs Kite %s moved only %.2f m in the 3 s to now while the player was in view (need %.1f m)" % [now, kite.name, moved, STILL_MIN_M])
			# Keep only the samples the window can still reach.
			while track.size() > 1 and float((track[1] as Array)[0]) <= now - STILL_WINDOW_S:
				track.pop_front()

	if kite_ids.is_empty():
		fail("no Kite spawned in Wave 1 during %.1f s" % clock.elapsed)
	elif still_checks == 0:
		fail("the stillness check never ran: no 3 s window was spent in view with a Kite alive")
	print("Kites seen: %d, frames: %d, simulated: %.2f s" % [kite_ids.size(), frames, clock.elapsed])
	print("Highest Kite y: %.2f m (body top %.2f m); ceiling %.2f m; least clearance %.2f m (need %.1f m)" % [highest_y, highest_top, ceiling_y, lowest_clearance, margin])
	print("Stillness windows checked: %d, least movement in a 3 s window: %.2f m (need %.1f m)" % [still_checks, still_worst if still_checks > 0 else 0.0, STILL_MIN_M])
	_cleanup(tree, scene)


## Body top: the Kite's body collision box, top face (the Kite's origin is its centre).
func _kite_top(kite: Node3D) -> float:
	var cs: CollisionShape3D = kite.get_node_or_null(^"BodyCollision") as CollisionShape3D
	if cs == null or not (cs.shape is BoxShape3D):
		return kite.global_position.y
	return cs.global_position.y + (cs.shape as BoxShape3D).size.y * 0.5


## The newest sample taken at or before `t`, or an empty array if none is that old yet.
func _sample_at_or_before(track: Array, t: float) -> Array:
	var found: Array = []
	for s: Array in track:
		if float(s[0]) <= t + 0.0001:
			found = s
		else:
			break
	return found


## "Player in view" = the fight is on (the arena is locked around the player) and the player is alive.
## The player's own camera can't frame the player's body (it sits 1.7 m above it), so a frustum test would never pass.
func _player_in_view(arena: Node, player: Node3D) -> bool:
	if not bool(arena.call("is_active")):
		return false
	var health: Node = player.get_node_or_null(^"Health")
	return health == null or not bool(health.get("is_dead"))


func _load_scene(tree: SceneTree) -> Node3D:
	var packed: PackedScene = load(SCENE_PATH) as PackedScene
	if packed == null:
		return null
	var inst: Node3D = packed.instantiate() as Node3D
	tree.root.add_child(inst)
	await _ticks(tree, 4)
	return inst


func _cleanup(tree: SceneTree, node: Node) -> void:
	if node.get_parent() == tree.root:
		tree.root.remove_child(node)
	node.free()


func _ticks(tree: SceneTree, count: int) -> void:
	for _i: int in range(count):
		await tree.physics_frame
