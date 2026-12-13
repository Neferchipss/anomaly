extends RefCounted
## Headless tests for Level 4 Arena 1: The Checkpoint Rampart (Task #449).
## Lockdown on entry, both waves run, exits open on clear, the Herald spawns on the watch-bridge tier
## with 3 Claws below, containment holds, cover is 1.1 / 2.2 m only, hooks are chained and one is
## visible from the entry, and the bridge is reachable by a scripted blast-jump.

const SCENE_PATH := "res://levels/level4/l4_a1_checkpoint_rampart.tscn"
const BRIDGE_TOP_Y := 6.0

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_layout_doors_cover_and_waves() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	if scene == null:
		fail("failed to load %s" % SCENE_PATH)
		return
	var arena: Node = scene.get_node_or_null("Arena")
	var entrance: Node = scene.get_node_or_null("Arena/Doors/EntranceDoor")
	var exit_door: Node = scene.get_node_or_null("Arena/Doors/ExitDoor")
	if arena == null or entrance == null or exit_door == null:
		fail("missing Arena / EntranceDoor / ExitDoor")
		_cleanup(tree, scene)
		return
	if int(arena.call("get_wave_count")) != 2:
		fail("expected 2 waves, got %d" % int(arena.call("get_wave_count")))
	if not (exit_door is BlastShutter):
		fail("ExitDoor should be a BlastShutter")
	if bool(entrance.call("is_locked")) or not bool(exit_door.call("is_locked")):
		fail("entrance should start open and the exit shutter locked")
	# Bridge top at ~6 m; footprint 32 x 26.
	# Baked arena (#1792): each old CSG box is the CollisionShape3D of the same name in its group's BakedCollision.
	var deck := scene.get_node("Geometry/WatchBridge/BakedCollision/BridgeDeck") as CollisionShape3D
	if absf(deck.global_position.y + _box_size(deck).y * 0.5 - BRIDGE_TOP_Y) > 0.05:
		fail("bridge deck top should be 6.0 m")
	# Cover only 1.1 / 2.2 m.
	var cover_count: int = 0
	for c: Node in scene.get_node("Geometry/Cover/BakedCollision").get_children():
		var height: float = _box_size(c as CollisionShape3D).y
		cover_count += 1
		if not (is_equal_approx(height, 1.1) or is_equal_approx(height, 2.2)):
			fail("cover %s height %.2f must be 1.1 or 2.2" % [c.name, height])
	if cover_count < 8:
		fail("expected 8+ cover pieces, got %d" % cover_count)
	# Waves: 4 Claws, then Herald + 3 Claws. Every marker is a SpawnChute out of the entry sight line.
	var spawn_root: Node = scene.get_node("Arena/SpawnPoints")
	var expected: Array = [[4, 0], [3, 1]] # [claws, heralds]
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	var eye: Vector3 = (scene.get_node("PlayerSpawn") as Node3D).global_position + Vector3(0.0, 1.7, 0.0)
	for i: int in range(2):
		var wave: Resource = arena.get("waves")[i]
		var claws: int = 0
		var heralds: int = 0
		var used: Dictionary = {}
		for entry: Resource in wave.get("spawns"):
			var scn: PackedScene = entry.get("enemy_scene")
			if scn.resource_path.ends_with("jackal_claw.tscn"):
				claws += int(entry.get("count"))
			elif scn.resource_path.ends_with("herald.tscn"):
				heralds += int(entry.get("count"))
			else:
				fail("wave %d unexpected enemy %s" % [i + 1, scn.resource_path])
			for n: StringName in entry.get("spawn_marker_names"):
				var m: Node = spawn_root.get_node_or_null(NodePath(String(n)))
				if not (m is SpawnChute):
					fail("wave %d marker %s missing or not a SpawnChute" % [i + 1, n])
					continue
				if used.has(n):
					fail("wave %d uses chute %s twice" % [i + 1, n])
				used[n] = true
				var c3 := m as Node3D
				var opening: Vector3 = c3.global_position + Vector3(0.0, 1.2, 0.0) - c3.global_basis.z * 0.3
				if _clear(space, eye, opening):
					fail("chute %s is visible from the entry" % n)
		if [claws, heralds] != expected[i]:
			fail("wave %d expected %s (claws, heralds), got %s" % [i + 1, expected[i], str([claws, heralds])])
	_cleanup(tree, scene)


func test_lockdown_both_waves_herald_on_bridge_and_clear() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	if scene == null:
		fail("failed to load %s" % SCENE_PATH)
		return
	var arena: Node = scene.get_node("Arena")
	var player: Node3D = scene.get_node("Player")
	var entrance: Node = scene.get_node("Arena/Doors/EntranceDoor")
	var exit_door: Node = scene.get_node("Arena/Doors/ExitDoor")
	var enemies: Node = scene.get_node("Arena/Enemies")
	var waves_seen: Array[int] = []
	var on_wave := func(_id: StringName, wave: int) -> void:
		waves_seen.append(wave)
	Events.wave_started.connect(on_wave)
	player.global_position = (scene.get_node("PlayerSpawn") as Node3D).global_position
	await _ticks(tree, 4)
	if bool(arena.call("is_active")):
		fail("arena locked while the player is still in the entry alcove")
	player.global_position = (scene.get_node("Arena/TriggerVolume") as Node3D).global_position
	await _ticks(tree, 4)
	if not bool(arena.call("is_active")) or not bool(entrance.call("is_locked")) or not bool(exit_door.call("is_locked")):
		fail("entering should lock the entrance and exit doors")
	var herald_seen: bool = false
	var herald_wave: int = -1
	var claws_in_wave_2: int = 0
	for _round: int in range(80):
		for e: Node in _living(enemies):
			if e is Herald and not herald_seen:
				herald_seen = true
				herald_wave = waves_seen.back() if not waves_seen.is_empty() else -1
				var y: float = (e as Node3D).global_position.y
				if y < BRIDGE_TOP_Y - 0.5 or y > BRIDGE_TOP_Y + 1.5:
					fail("Herald should spawn on the bridge tier (y~6), got y=%.2f" % y)
				claws_in_wave_2 = 0
				for o: Node in _living(enemies):
					if String(o.scene_file_path).ends_with("jackal_claw.tscn"):
						claws_in_wave_2 += 1
		for e: Node in _living(enemies):
			var dmg: Node = e.get_node_or_null(^"Damageable")
			if dmg != null:
				dmg.call(&"apply_damage", 5000.0, player, false)
		await _ticks(tree, 6)
		if waves_seen.size() >= 2 and _living(enemies).is_empty() and not bool(entrance.call("is_locked")):
			break
	Events.wave_started.disconnect(on_wave)
	if waves_seen.size() != 2:
		fail("expected 2 waves to start, saw %s" % str(waves_seen))
	if not herald_seen:
		fail("the Herald never spawned")
	elif herald_wave != 2:
		fail("the Herald should debut in Wave 2, spawned in wave %d" % herald_wave)
	await _ticks(tree, 12)
	if bool(entrance.call("is_locked")) or bool(exit_door.call("is_locked")):
		fail("doors should unlock after wave 2 is cleared")
	_cleanup(tree, scene)


func test_herald_cables_three_claws_below() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	if scene == null:
		fail("failed to load %s" % SCENE_PATH)
		return
	var arena: Node = scene.get_node("Arena")
	var player: Node3D = scene.get_node("Player")
	var enemies: Node = scene.get_node("Arena/Enemies")
	player.global_position = (scene.get_node("Arena/TriggerVolume") as Node3D).global_position
	await _ticks(tree, 4)
	# Skip wave 1, then let wave 2 spawn.
	for _round: int in range(40):
		var is_w2: bool = int(arena.call("get_current_wave")) >= 2
		if is_w2:
			break
		for e: Node in _living(enemies):
			var dmg: Node = e.get_node_or_null(^"Damageable")
			if dmg != null:
				dmg.call(&"apply_damage", 5000.0, player, false)
		await _ticks(tree, 6)
	var guard_ticks: int = 0
	while int(arena.call("get_pending_spawn_count")) > 0 and guard_ticks < 300:  # chute tells + stagger (#753)
		guard_ticks += 1
		await _ticks(tree, 1)
	var herald: Herald = null
	for e: Node in _living(enemies):
		if e is Herald:
			herald = e as Herald
	if herald == null:
		fail("no Herald after wave 2 began")
		_cleanup(tree, scene)
		return
	herald.ai_enabled = false
	for e: Node in _living(enemies):
		if e is Herald:
			continue
		var d: float = (e as Node3D).global_position.distance_to(herald.global_position)
		if d > Tune.data.herald_cable_range_m:
			fail("Claw %s spawns %.1f m from the Herald, outside the %.0f m cable range" % [e.name, d, Tune.data.herald_cable_range_m])
	herald.refresh_cables_now()
	if herald.get_cable_count() != 3:
		fail("Herald should cable 3 Claws below, got %d" % herald.get_cable_count())
	_cleanup(tree, scene)


func test_containment_and_perimeter() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	if scene == null:
		fail("failed to load %s" % SCENE_PATH)
		return
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	var y: float = BRIDGE_TOP_Y + 10.0
	for i: int in range(16):
		var ang: float = TAU * float(i) / 16.0
		var from := Vector3(0.0, y, 0.0)
		var to := Vector3(cos(ang) * 32.0, y, sin(ang) * 32.0)
		if _clear(space, from, to):
			fail("containment ray %d (%.0f deg) does not reach %.1f m" % [i, rad_to_deg(ang), y])
	for lip: Array in [["west", Vector3(-15.0, 19.5, 0.0)], ["east", Vector3(15.0, 19.5, 0.0)]]:
		var q := PhysicsRayQueryParameters3D.create(lip[1], lip[1] + Vector3(0, -5, 0))
		if space.intersect_ray(q).is_empty():
			fail("missing inward lip on the %s wall" % lip[0])
	var probe := CharacterBody3D.new()
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.8
	col.shape = cap
	col.position = Vector3(0.0, 0.9, 0.0)
	probe.add_child(col)
	scene.add_child(probe)
	await _ticks(tree, 2)
	var dt: float = 1.0 / 60.0
	var jump_vel: float = sqrt(2.0 * Tune.data.player_gravity_mps2 * Tune.data.player_jump_height_m)
	var probes: Array = [["deck_east", Vector3(0.0, 6.1, 0.0), Vector3(1, 0, 0)], ["deck_west", Vector3(0.0, 6.1, 0.0), Vector3(-1, 0, 0)],
			["roof_ne", Vector3(10.5, 6.1, -6.0), Vector3(1, 0, -1)], ["roof_sw", Vector3(-10.5, 6.1, 6.0), Vector3(-1, 0, 1)],
			["floor_south", Vector3(0.0, 0.1, 10.0), Vector3(0, 0, 1)], ["floor_north", Vector3(6.0, 0.1, -10.0), Vector3(0, 0, -1)],
			["lane_west", Vector3(-14.5, 0.1, 0.0), Vector3(-1, 0, 0)], ["lane_east", Vector3(14.5, 0.1, 0.0), Vector3(1, 0, 0)]]
	for p: Array in probes:
		probe.global_position = p[1]
		var vel := Vector3.ZERO
		var dir: Vector3 = (p[2] as Vector3).normalized()
		for step: int in range(150):
			vel.x = dir.x * Tune.data.player_run_speed
			vel.z = dir.z * Tune.data.player_run_speed
			if step % 25 == 5 and probe.is_on_floor():
				vel.y = jump_vel
			vel.y -= Tune.data.player_gravity_mps2 * dt
			probe.velocity = vel
			probe.move_and_slide()
			vel.y = probe.velocity.y
			var pos: Vector3 = probe.global_position
			if absf(pos.x) > 17.0 or pos.z < -14.5 or pos.z > 21.0 or pos.y > 18.0 or pos.y < -3.0:
				fail("containment breach on %s at %s" % [p[0], str(pos)])
				break
	probe.queue_free()
	_cleanup(tree, scene)


func test_grapple_points_and_bridge_blast_jump() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	if scene == null:
		fail("failed to load %s" % SCENE_PATH)
		return
	var points: Array[Node3D] = []
	for n: Node in scene.get_node("GrapplePoints").get_children():
		points.append(n as Node3D)
	if points.size() < 3 or points.size() > 4:
		fail("expected 3-4 grapple points, got %d" % points.size())
	for p: Node3D in points:
		if not p.is_in_group(&"grapple_point"):
			fail("%s is not a GrapplePoint" % p.name)
		# Hook spacing (18-24 m to the nearest hook) is owned by test_arena_hook_rules.gd; this arena is
		# the one known exception there (see that file).
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	var entry_eye: Vector3 = (scene.get_node("PlayerSpawn") as Node3D).global_position + Vector3(0.0, 1.7, 0.0)
	var seen_from_entry: bool = false
	var samples: Array[Vector3] = []
	for z: float in range(-12, 13, 3):
		for x: float in range(-15, 16, 3):
			var s: Vector3 = _ground(space, float(x), z)
			if s.y > -50.0:
				samples.append(s)
	for p: Node3D in points:
		var pos: Vector3 = p.global_position
		if _clear(space, entry_eye, pos):
			seen_from_entry = true
		var ok: bool = false
		for s: Vector3 in samples:
			var eye: Vector3 = s + Vector3(0.0, 1.7, 0.0)
			if eye.distance_to(pos) <= 25.0 and _clear(space, eye, pos):
				ok = true
				break
		if not ok:
			fail("%s has no line of sight from walkable ground within 25 m" % p.name)
		if absf(pos.y - (BRIDGE_TOP_Y + 0.1)) > 0.5:
			fail("%s should sit on the 6 m tier (y=%.2f)" % [p.name, pos.y])
	if not seen_from_entry:
		fail("no grapple point is visible from the entry")
	# Blast-jump onto the bridge deck from the central lane.
	var player: Player = scene.get_node("Player") as Player
	var g: float = Tune.data.player_gravity_mps2
	var v_feet: float = sqrt(2.0 * g * Tune.data.satchel_blast_jump_m)
	if BRIDGE_TOP_Y <= Tune.data.player_jump_height_m + 1.0:
		fail("bridge reachable without a satchel")
	var landed: bool = false
	var best_y: float = -99.0
	for start_dz: float in [3.0, 3.8, 4.6, 5.4]:
		player.global_position = Vector3(2.0, 0.05, 1.7 + start_dz)
		player.velocity = Vector3.ZERO
		await _ticks(tree, 3)
		player.launch(Vector3(0.0, v_feet, -5.0))
		for _t: int in range(160):
			await _ticks(tree, 1)
			best_y = maxf(best_y, player.global_position.y)
			if player.is_on_floor() and player.global_position.y > BRIDGE_TOP_Y - 0.3:
				landed = true
				break
			if player.is_on_floor() and _t > 20:
				break
		if landed:
			break
	if not landed:
		fail("scripted blast-jump never lands on the bridge (peak %.1f)" % best_y)
	_cleanup(tree, scene)


func test_two_satchel_ledges_need_a_blast_jump() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	if scene == null:
		fail("failed to load %s" % SCENE_PATH)
		return
	var ledges := scene.get_node("Geometry/SatchelLedges/BakedCollision")
	if ledges.get_child_count() != 2:
		fail("SatchelLedges should hold exactly 2 ledges, has %d" % ledges.get_child_count())
	var player: Player = scene.get_node("Player") as Player
	var g: float = Tune.data.player_gravity_mps2
	var v_feet: float = sqrt(2.0 * g * Tune.data.satchel_blast_jump_m)
	for ledge_name: String in ["Ledge_NW", "Ledge_NE"]:
		var ledge := ledges.get_node(ledge_name) as CollisionShape3D
		var top_y: float = ledge.global_position.y + _box_size(ledge).y * 0.5
		if top_y < 5.5 or top_y > 7.0:
			fail("%s top %.2f m should be 5.5-7 m" % [ledge_name, top_y])
		if top_y <= Tune.data.player_jump_height_m + 1.0:
			fail("%s is reachable by a standing jump" % ledge_name)
		var landed: bool = false
		var best_y: float = -99.0
		for start_dz: float in [1.6, 2.4, 3.2, 4.0]:
			player.global_position = Vector3(ledge.global_position.x, 0.05, ledge.global_position.z + _box_size(ledge).z * 0.5 + start_dz)
			player.velocity = Vector3.ZERO
			await _ticks(tree, 3)
			player.launch(Vector3(0.0, v_feet, -5.0))
			for _t: int in range(150):
				await _ticks(tree, 1)
				best_y = maxf(best_y, player.global_position.y)
				if player.is_on_floor() and player.global_position.y > top_y - 0.3:
					landed = true
					break
				if player.is_on_floor() and _t > 20:
					break
			if landed:
				break
		if not landed:
			fail("scripted blast-jump never lands on %s (top %.1f, peak %.1f)" % [ledge_name, top_y, best_y])
	_cleanup(tree, scene)


## Size of a baked box collider; zero (which fails every height check) when the node is not a box shape.
func _box_size(shape: CollisionShape3D) -> Vector3:
	var box := shape.shape as BoxShape3D
	return box.size if box != null else Vector3.ZERO


func _living(enemies: Node) -> Array[Node]:
	var living: Array[Node] = []
	for e: Node in enemies.get_children():
		if not e.is_queued_for_deletion() and not bool(e.get("is_dead")):
			living.append(e)
	return living


func _ground(space: PhysicsDirectSpaceState3D, x: float, z: float) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 9.0, z), Vector3(x, -5.0, z))
	var hit: Dictionary = space.intersect_ray(q)
	if hit.is_empty():
		return Vector3(x, -100.0, z)
	if (hit["normal"] as Vector3).y < 0.7:
		return Vector3(x, -100.0, z)
	return hit["position"] as Vector3


func _clear(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.collide_with_areas = false
	var hit: Dictionary = space.intersect_ray(q)
	if hit.is_empty():
		return true
	return (hit["position"] as Vector3).distance_to(to) <= 0.15


func _load_scene(tree: SceneTree) -> Node3D:
	# Max 1 Herald alive: clear any Herald a previous suite leaked so this scene gets its own.
	for h: Node in tree.get_nodes_in_group(&"herald"):
		if is_instance_valid(h) and h.get_parent() != null:
			h.get_parent().remove_child(h)
			h.free()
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
