extends RefCounted

const M2_SCENE_PATH := "res://levels/m2/m2_arena.tscn"
const GRAPPLE_GROUP := &"grapple_point"
const GRAPPLE_MAX_RANGE_M := 25.0
const GRAPPLE_MIN_CLEARANCE_M := 2.4

var _failed: Array[String] = []
var _started_events: Array[StringName] = []
var _cleared_events: Array[StringName] = []
var _wave_events: Array = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_scene_loads_footprint_verticality_and_edge_pickups() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_m2(tree)
	if scene == null:
		fail("failed to load %s" % M2_SCENE_PATH)
		return

	# Footprint ~40x40 m check.
	var floor_box: CSGBox3D = scene.get_node_or_null("Geometry/Floors/ArenaFloor") as CSGBox3D
	if floor_box == null:
		fail("missing Geometry/Floors/ArenaFloor")
	elif floor_box.size.x < 40.0 or floor_box.size.z < 40.0:
		fail("ArenaFloor smaller than 40x40 m: %s" % str(floor_box.size))

	# 3 height tiers: floor (0 m), Tier 1 walkable decks (+3 m), Tier 2 ability-only ledges (+6.5..7.0 m).
	var tier1: Node = scene.get_node_or_null("Geometry/Tier1Decks")
	var tier2: Node = scene.get_node_or_null("Geometry/Tier2AbilityLedges")
	if tier1 == null or tier2 == null:
		fail("missing Tier1Decks or Tier2AbilityLedges containers")
	else:
		var high_ledges: Array[CSGBox3D] = []
		for child: Node in tier2.get_children():
			if child is CSGBox3D and String(child.name).begins_with("HighLedge_"):
				high_ledges.append(child as CSGBox3D)
		if high_ledges.size() < 2:
			fail("expected at least 2 Tier-2 ability-only ledges, found %d" % high_ledges.size())
		var jump_h: float = Tune.data.player_jump_height_m
		for ledge: CSGBox3D in high_ledges:
			var top_y: float = ledge.global_position.y + ledge.size.y * 0.5
			if top_y <= 3.0 + jump_h:
				fail("Tier-2 ledge %s top (%.2f m) is too low to require grapple/blast-jump above Tier 1" % [ledge.name, top_y])
			if top_y > 8.0:
				fail("Tier-2 ledge %s top (%.2f m) exceeds ~8 m satchel blast-jump reach" % [ledge.name, top_y])

	# Pickup spots at edges / perches.
	var pickups: Node = scene.get_node_or_null("PickupSpots")
	if pickups == null or pickups.get_child_count() < 4:
		fail("expected >= 4 pickup spots under PickupSpots")

	_cleanup_node(tree, scene)


func test_grapple_points_count_chains_clearance_and_entry_sightline() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_m2(tree)
	if scene == null:
		fail("failed to load %s" % M2_SCENE_PATH)
		return

	var points: Array[Node3D] = []
	for node: Node in tree.get_nodes_in_group(GRAPPLE_GROUP):
		if node is Node3D and scene.is_ancestor_of(node):
			points.append(node as Node3D)

	if points.size() < 4:
		fail("expected >= 4 grapple points in group grapple_point, found %d" % points.size())
		_cleanup_node(tree, scene)
		return

	# Check enabled, >= 2.5 m clearance around attach point, and chain connectivity (< 25 m).
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	var dirs: Array[Vector3] = [
		Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.FORWARD, Vector3.BACK
	]
	for p: Node3D in points:
		if not bool(p.get("enabled")):
			fail("grapple point %s should start enabled" % p.name)
		for d: Vector3 in dirs:
			var q := PhysicsRayQueryParameters3D.create(p.global_position, p.global_position + d * GRAPPLE_MIN_CLEARANCE_M)
			var hit: Dictionary = space.intersect_ray(q)
			if not hit.is_empty():
				var dist: float = p.global_position.distance_to(hit["position"])
				fail("grapple point %s violates clearance (hit at %.2f m along %s)" % [p.name, dist, str(d)])

	# Graph BFS: every grapple point must be reachable in a chain (< 25 m edges).
	var visited: Array[bool] = []
	visited.resize(points.size())
	visited.fill(false)
	var queue: Array[int] = [0]
	visited[0] = true
	var chain_edges: int = 0
	for i: int in range(points.size()):
		for j: int in range(i + 1, points.size()):
			var d: float = points[i].global_position.distance_to(points[j].global_position)
			if d >= 3.5 and d < GRAPPLE_MAX_RANGE_M:
				chain_edges += 1
	while not queue.is_empty():
		var cur: int = queue.pop_front()
		for nxt: int in range(points.size()):
			if not visited[nxt]:
				var d: float = points[cur].global_position.distance_to(points[nxt].global_position)
				if d >= 3.5 and d < GRAPPLE_MAX_RANGE_M:
					visited[nxt] = true
					queue.append(nxt)
	if visited.has(false):
		fail("grapple points are not connected into a <25 m chain network")
	if chain_edges < points.size():
		fail("expected rich grapple chaining (>= %d chain edges), found %d" % [points.size(), chain_edges])

	# Contract grapple-point: at least one point visible & in range from the entrance threshold.
	var entry_eye := Vector3(0.0, 1.7, 20.0)
	var visible_from_entry: bool = false
	for p: Node3D in points:
		if entry_eye.distance_to(p.global_position) <= GRAPPLE_MAX_RANGE_M:
			var ray := PhysicsRayQueryParameters3D.create(entry_eye, p.global_position)
			if space.intersect_ray(ray).is_empty():
				visible_from_entry = true
				break
	if not visible_from_entry:
		fail("no grapple point has clear line-of-sight within 25 m from entrance (0, 1.7, 20)")

	_cleanup_node(tree, scene)


func test_three_waves_named_markers_lockin_and_clear() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	_connect_events()
	var scene: Node3D = await _load_m2(tree)
	if scene == null:
		fail("failed to load %s" % M2_SCENE_PATH)
		_disconnect_events()
		return

	var arena: Node3D = scene.get_node("Arena")
	var entrance: Node3D = scene.get_node("Arena/Doors/EntranceDoor")
	var exit_door: Node3D = scene.get_node("Arena/Doors/ExitDoor")
	var enemies_container: Node = scene.get_node("Arena/Enemies")
	var player: Node3D = scene.get_node("Player")

	if int(arena.call("get_wave_count")) < 3:
		fail("expected >= 3 waves, got %d" % int(arena.call("get_wave_count")))

	# Spawn markers name intended enemies (jackal_claw / jackal_pouncer).
	var markers: Array = arena.call("get_spawn_points")
	var has_claw_marker: bool = false
	var has_pouncer_marker: bool = false
	for m: Node in markers:
		var m_name: String = String(m.name)
		if m_name.contains("jackal_claw"):
			has_claw_marker = true
		elif m_name.contains("jackal_pouncer"):
			has_pouncer_marker = true
	if not has_claw_marker or not has_pouncer_marker:
		fail("spawn markers must name both jackal_claw and jackal_pouncer roles")

	# Before entry: entrance open, exit locked.
	if entrance.call("is_locked"):
		fail("EntranceDoor should start open before trigger entry")
	if not exit_door.call("is_locked"):
		fail("ExitDoor should start locked before trigger entry")

	# Enter arena trigger at (0, 0.05, 14.5).
	player.global_position = Vector3(0.0, 0.05, 14.5)
	await _ticks(tree, 4)

	if _started_events != [&"m2_arena"]:
		fail("expected arena_started(&'m2_arena'), got %s" % [_started_events])
	if _wave_events != [[&"m2_arena", 1]]:
		fail("expected wave_started 1, got %s" % [_wave_events])
	if not entrance.call("is_locked") or not exit_door.call("is_locked"):
		fail("expected both doors locked on arena entry")

	# Verify physical door blockage after close animation.
	var close_ticks: int = ceili(Tune.data.arena_door_close_s * Engine.physics_ticks_per_second) + 6
	await _ticks(tree, close_ticks)
	if not _ray_hits_door(scene, Vector3(0.0, 1.2, 22.0), Vector3(0.0, 1.2, 18.0), entrance):
		fail("closed EntranceDoor did not block raycast")

	# Wave 1 spawns 5 target_dummy placeholders; kill 4 via hit_landed bridge -> Wave 2 starts at 20%.
	var w1: Array[Node] = _living_children(enemies_container)
	if w1.size() != 5:
		fail("Wave 1 expected 5 enemies, got %d" % w1.size())
	else:
		var labeled_roles: Array[String] = []
		for dummy: Node in w1:
			var lbl: Label3D = dummy.get_node_or_null("Label") as Label3D
			if lbl != null:
				labeled_roles.append(lbl.text)
		if not labeled_roles.has("jackal_claw") or not labeled_roles.has("jackal_pouncer"):
			fail("Wave 1 placeholders were not labeled with jackal_claw / jackal_pouncer: %s" % [labeled_roles])
		for i: int in range(4):
			Events.hit_landed.emit(w1[i], Vector3.ZERO, Vector3.UP, Tune.data.arena_standin_enemy_health, false, false)
		await _ticks(tree, 3)
		if int(arena.call("get_current_wave")) != 2:
			fail("Wave 2 did not start at 1/5 (20%%) remaining; wave=%d" % int(arena.call("get_current_wave")))

	# Clear Wave 2 + Wave 1 straggler -> Wave 3 starts (#2041: the straggler counts toward the live threat).
	var w1_straggler: Node = w1[4] if w1.size() == 5 else null
	var w2: Array[Node] = []
	for child: Node in _living_children(enemies_container):
		if child != w1_straggler:
			w2.append(child)
	if w2.size() != 6:
		fail("Wave 2 expected 6 enemies, got %d" % w2.size())
	else:
		for i: int in range(5):
			Events.hit_landed.emit(w2[i], Vector3.ZERO, Vector3.UP, Tune.data.arena_standin_enemy_health, false, false)
		if w1_straggler != null:
			Events.hit_landed.emit(w1_straggler, Vector3.ZERO, Vector3.UP, Tune.data.arena_standin_enemy_health, false, false)
		await _ticks(tree, 3)
		if int(arena.call("get_current_wave")) != 3:
			fail("Wave 3 did not start at 1/6 remaining; wave=%d" % int(arena.call("get_current_wave")))

	# Clear all remaining enemies -> arena_cleared once and doors unlock.
	for child: Node in _living_children(enemies_container):
		Events.hit_landed.emit(child, Vector3.ZERO, Vector3.UP, Tune.data.arena_standin_enemy_health, false, false)
	await _ticks(tree, 4)

	if _cleared_events != [&"m2_arena"]:
		fail("expected arena_cleared once for m2_arena, got %s" % [_cleared_events])
	if entrance.call("is_locked") or exit_door.call("is_locked"):
		fail("expected both doors unlocked after Wave 3 cleared")

	_cleanup_node(tree, scene)
	_disconnect_events()


func _load_m2(tree: SceneTree) -> Node3D:
	var packed: PackedScene = load(M2_SCENE_PATH) as PackedScene
	if packed == null:
		return null
	var inst: Node3D = packed.instantiate() as Node3D
	tree.root.add_child(inst)
	await _ticks(tree, 4)
	return inst


func _cleanup_node(tree: SceneTree, node: Node) -> void:
	if node.get_parent() == tree.root:
		tree.root.remove_child(node)
	node.free()


func _living_children(container: Node) -> Array[Node]:
	var out: Array[Node] = []
	for child: Node in container.get_children():
		if not child.is_queued_for_deletion():
			out.append(child)
	return out


func _ray_hits_door(world: Node3D, from: Vector3, to: Vector3, door: Node3D) -> bool:
	var space: PhysicsDirectSpaceState3D = world.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(from, to)
	var hit: Dictionary = space.intersect_ray(query)
	if hit.is_empty():
		return false
	var collider: Node = hit["collider"] as Node
	return collider == door or door.is_ancestor_of(collider)


func _ticks(tree: SceneTree, count: int) -> void:
	for i: int in range(count):
		await tree.physics_frame


func _connect_events() -> void:
	_started_events.clear()
	_cleared_events.clear()
	_wave_events.clear()
	Events.arena_started.connect(_on_arena_started)
	Events.arena_cleared.connect(_on_arena_cleared)
	Events.wave_started.connect(_on_wave_started)


func _disconnect_events() -> void:
	if Events.arena_started.is_connected(_on_arena_started):
		Events.arena_started.disconnect(_on_arena_started)
	if Events.arena_cleared.is_connected(_on_arena_cleared):
		Events.arena_cleared.disconnect(_on_arena_cleared)
	if Events.wave_started.is_connected(_on_wave_started):
		Events.wave_started.disconnect(_on_wave_started)


func _on_arena_started(arena_id: StringName) -> void:
	_started_events.append(arena_id)


func _on_arena_cleared(arena_id: StringName) -> void:
	_cleared_events.append(arena_id)


func _on_wave_started(arena_id: StringName, wave: int) -> void:
	_wave_events.append([arena_id, wave])
