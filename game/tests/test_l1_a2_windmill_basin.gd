extends RefCounted

const SCENE_PATH := "res://levels/level1/l1_a2_windmill_basin.tscn"
const ARENA_ID := &"l1_a2_windmill_basin"
const GROUP_JACKAL_CLAW := &"jackal_claw"

var _failed: Array[String] = []
var _started_events: Array[StringName] = []
var _cleared_events: Array[StringName] = []
var _wave_events: Array = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_scene_loads_layout_turbine_rotation_and_rim_pickups() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	if scene == null:
		fail("failed to load %s" % SCENE_PATH)
		return

	# Footprint >= 32x28 m octagon floor.
	var floor_box: CollisionShape3D = _baked_box(scene, "BasinFloor")
	if floor_box == null:
		fail("missing Geometry/Floors/BasinFloor")
	elif _box_size(floor_box).x < 32.0 or _box_size(floor_box).z < 28.0:
		fail("BasinFloor smaller than 32x28 m: %s" % str(_box_size(floor_box)))

	# Two walkable tiers: floor (0 m) and Tier-1 West/East dune ridges (+2.4 m).
	var west_deck: CollisionShape3D = _baked_box(scene, "WestDuneDeck")
	var east_deck: CollisionShape3D = _baked_box(scene, "EastDuneDeck")
	if west_deck == null or east_deck == null:
		fail("missing Tier-1 WestDuneDeck or EastDuneDeck")
	else:
		var west_top: float = west_deck.global_position.y + _box_size(west_deck).y * 0.5
		var east_top: float = east_deck.global_position.y + _box_size(east_deck).y * 0.5
		if west_top < 2.0 or east_top < 2.0:
			fail("Tier-1 dune decks too low (west=%.2f m, east=%.2f m)" % [west_top, east_top])

	# Entry drop-in overlook is strictly higher than a plain jump.
	var overlook: CollisionShape3D = _baked_box(scene, "EntryOverlookFloor")
	if overlook == null:
		fail("missing Geometry/Floors/EntryOverlookFloor")
	else:
		var overlook_top: float = overlook.global_position.y + _box_size(overlook).y * 0.5
		if overlook_top <= Tune.data.player_jump_height_m + 1.0:
			fail("EntryOverlookFloor (%.2f m) is not a one-way drop-in above jump height (%.2f m)" % [overlook_top, Tune.data.player_jump_height_m])

	# Central turbine rotor rotates slowly and carries zero collision shapes (no damage).
	var rotor: Node3D = scene.call("get_turbine_rotor") as Node3D
	if rotor == null:
		fail("missing central TurbineRotor")
	else:
		if _has_physics_collider(rotor):
			fail("TurbineRotor should be a simple visual shadow mesh with zero collision shapes")
		var rot0: float = rotor.rotation.z
		for i: int in range(8):
			await tree.process_frame
		if is_equal_approx(rotor.rotation.z, rot0):
			fail("TurbineRotor did not rotate across process frames")

	# Rim pickups present along the outer perimeter.
	var pickups: Node = scene.get_node_or_null("PickupSpots")
	if pickups == null or pickups.get_child_count() < 4:
		fail("expected >= 4 rim pickups under PickupSpots")
	else:
		for child: Node in pickups.get_children():
			if child is Node3D:
				var p: Vector3 = (child as Node3D).global_position
				if maxf(absf(p.x), absf(p.z)) < 9.5:
					fail("pickup %s at %s is not placed on the outer rim" % [child.name, str(p)])

	await _check_cover_and_hooks(tree, scene)
	_cleanup_node(tree, scene)


func test_three_waves_rage_fill_and_wave_3_seven_claw_north_breach() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	_connect_events()
	var scene: Node3D = await _load_scene(tree)
	if scene == null:
		fail("failed to load %s" % SCENE_PATH)
		_disconnect_events()
		return

	var arena: Node3D = scene.get_node("Arena")
	var entrance: Node3D = scene.get_node("Arena/Doors/EntranceDoor")
	var exit_door: Node3D = scene.get_node("Arena/Doors/ExitDoor")
	var breach_shutter: Node3D = scene.get_node("NorthBreachShutter")
	var enemies_container: Node = scene.get_node("Arena/Enemies")
	var player: Node3D = scene.get_node("Player")
	var rage: Node = player.get_node("Rage")

	if int(arena.call("get_wave_count")) != 3:
		fail("expected exactly 3 waves, got %d" % int(arena.call("get_wave_count")))

	# Check each wave resource explicitly defines 7 Claws.
	var waves: Array = arena.get("waves") as Array
	if waves.size() == 3:
		for w: int in range(3):
			var total: int = int(waves[w].call("total_count"))
			if total != 7:
				fail("Wave %d resource expected 7 Claws, got %d" % [w + 1, total])

	# Initial door states before drop-in.
	if entrance.call("is_locked"):
		fail("EntranceDoor should start open before drop-in")
	if not exit_door.call("is_locked"):
		fail("ExitDoor should start locked before arena clear")
	if not breach_shutter.call("is_locked"):
		fail("NorthBreachShutter should start locked before Wave 3")

	# Pause Rage idle decay timer so headless physics waits do not race the 6 s decay window.
	rage.set_physics_process(false)

	# Drop player into landing TriggerVolume at (0, 0.05, 10.2).
	player.global_position = Vector3(0.0, 0.05, 10.2)
	await _ticks(tree, 4)

	if _started_events != [ARENA_ID]:
		fail("expected arena_started(%s), got %s" % [str(ARENA_ID), str(_started_events)])
	if _wave_events != [[ARENA_ID, 1]]:
		fail("expected wave_started 1, got %s" % [str(_wave_events)])
	if not entrance.call("is_locked") or not exit_door.call("is_locked") or not breach_shutter.call("is_locked"):
		fail("expected EntranceDoor, ExitDoor, and NorthBreachShutter locked during Wave 1")

	# D-008: the Basin starts the meter part full, and each weakpoint kill adds its damage and a bonus.
	var start: float = Tune.data.rage_unlock_arena_start
	if absf(float(rage.get("meter")) - start) > 0.01:
		fail("expected %.1f Rage on entry, got %.1f" % [start, float(rage.get("meter"))])
	var rage_per_kill: float = Tune.data.jackal_claw_max_health * Tune.data.rage_gain_per_weakpoint_damage \
		+ Tune.data.rage_gain_weakpoint_kill
	var full_on_kill: int = 0

	# Wave 1 spawns real JackalClaws; kill all but 1 via weakpoints -> Wave 2 starts, Rage full.
	var w1: Array[Node] = _living_children(enemies_container)
	if w1.size() != 7:
		fail("Wave 1 expected exactly 7 JackalClaws, got %d" % w1.size())
		_cleanup_node(tree, scene)
		_disconnect_events()
		return
	for enemy: Node in w1:
		if not enemy.is_in_group(GROUP_JACKAL_CLAW):
			fail("Wave 1 spawned non-JackalClaw node: %s" % enemy.name)

	var w1_advance_kills: int = w1.size() - floori(float(w1.size()) * Tune.data.arena_wave_advance_ratio)
	for i: int in range(w1_advance_kills):
		_kill_claw_via_weakpoint(w1[i], player)
		if full_on_kill == 0 and float(rage.get("meter")) >= Tune.data.rage_max - 0.01:
			full_on_kill = i + 1
	await _ticks(tree, 3)

	if int(arena.call("get_current_wave")) != 2:
		fail("Wave 2 did not start at 20%% threshold; wave=%d" % int(arena.call("get_current_wave")))
	if not breach_shutter.call("is_locked"):
		fail("NorthBreachShutter opened too early during Wave 2")

	# Identify Wave 2 Claws and finish Wave 1 stragglers first.
	var w1_stragglers: Array[Node] = []
	for i: int in range(w1_advance_kills, w1.size()):
		w1_stragglers.append(w1[i])
	var w2: Array[Node] = []
	for child: Node in _living_children(enemies_container):
		if not w1_stragglers.has(child):
			w2.append(child)

	for straggler: Node in w1_stragglers:
		_kill_claw_via_weakpoint(straggler, player)
	await _ticks(tree, 2)
	var w1_rage: float = minf(start + rage_per_kill * w1.size(), Tune.data.rage_max)
	if absf(float(rage.get("meter")) - w1_rage) > 0.01:
		fail("Wave 1 weakpoint kills expected %.1f Rage, got %.1f" % [w1_rage, float(rage.get("meter"))])

	# Push Wave 2 to its 20% threshold via weakpoint kills -> Wave 3 breaches north shutter with 7 Claws.
	var w2_advance_kills: int = w2.size() - floori(float(w2.size()) * Tune.data.arena_wave_advance_ratio)
	for i: int in range(w2_advance_kills):
		_kill_claw_via_weakpoint(w2[i], player)
	await _ticks(tree, 3)

	if int(arena.call("get_current_wave")) != 3:
		fail("Wave 3 did not start at 20%% threshold; wave=%d" % int(arena.call("get_current_wave")))
	var kills: int = w1.size() + w2_advance_kills
	var breach_rage: float = minf(start + rage_per_kill * kills, Tune.data.rage_max)
	if absf(float(rage.get("meter")) - breach_rage) > 0.01:
		fail("expected %.1f Rage at the Wave 3 breach, got %.1f" % [breach_rage, float(rage.get("meter"))])
	if breach_shutter.call("is_locked"):
		fail("NorthBreachShutter did not unlock when Wave 3 started")

	var w2_stragglers: Array[Node] = []
	for i: int in range(w2_advance_kills, w2.size()):
		w2_stragglers.append(w2[i])
	var w3: Array[Node] = []
	for child: Node in _living_children(enemies_container):
		if not w2_stragglers.has(child):
			w3.append(child)
	if w3.size() != 7:
		fail("Wave 3 expected exactly 7 Claws, got %d" % w3.size())
	else:
		for claw: Node in w3:
			if not claw.is_in_group(GROUP_JACKAL_CLAW):
				fail("Wave 3 spawned non-JackalClaw node: %s" % claw.name)
			# the gates are at z -16.5 and -18.1; the first Claws are already running out through the open shutter
			if claw is Node3D and (claw as Node3D).global_position.z >= -13.0:
				fail("Wave 3 Claw %s did not spawn behind NorthBreachShutter (z=%.2f)" % [claw.name, (claw as Node3D).global_position.z])

	# With no parries, Rage is already full early in Wave 1.
	var kills_to_full: int = ceili((Tune.data.rage_max - start) / rage_per_kill - 0.001)
	if full_on_kill != kills_to_full:
		fail("Rage should be full on kill %d, was full on kill %d" % [kills_to_full, full_on_kill])
	print("[%s] Rage: Wave 1 %.0f, at breach %.0f, full on kill %d" % [ARENA_ID, w1_rage, breach_rage, full_on_kill])

	# Verify arena reset re-locks NorthBreachShutter cleanly, then clear all 3 waves to verify arena_cleared.
	arena.call("reset_arena")
	await _ticks(tree, 2)
	if not breach_shutter.call("is_locked"):
		fail("NorthBreachShutter did not re-lock on arena reset")
	if int(arena.call("get_current_wave")) != 1:
		fail("arena reset did not restart Wave 1")

	# Clear all 3 waves through to arena_cleared.
	var guard_iters: int = 0
	while not bool(arena.call("is_cleared")) and guard_iters < 40:
		guard_iters += 1
		var alive: Array[Node] = _living_children(enemies_container)
		if alive.is_empty():
			await _ticks(tree, 2)
			continue
		for enemy: Node in alive:
			_kill_claw_via_weakpoint(enemy, player)
		await _ticks(tree, 3)

	if _cleared_events != [ARENA_ID]:
		fail("expected arena_cleared once for %s, got %s" % [str(ARENA_ID), str(_cleared_events)])
	if entrance.call("is_locked") or exit_door.call("is_locked"):
		fail("EntranceDoor and ExitDoor should unlock after Wave 3 is cleared")

	_cleanup_node(tree, scene)
	_disconnect_events()


func test_containment_holds_around_octagon_and_north_breach_bay() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	if scene == null:
		fail("failed to load %s" % SCENE_PATH)
		return

	var entrance: Node3D = scene.get_node("Arena/Doors/EntranceDoor")
	var exit_door: Node3D = scene.get_node("Arena/Doors/ExitDoor")
	var breach_shutter: Node3D = scene.get_node("NorthBreachShutter")
	var player: Node3D = scene.get_node("Player")

	# Trigger lock-in and wait for EntranceDoor to finish sliding shut.
	player.global_position = Vector3(0.0, 0.05, 10.2)
	var close_ticks: int = ceili(Tune.data.arena_door_close_s * Engine.physics_ticks_per_second) + 8
	await _ticks(tree, close_ticks)

	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state

	# Verify EntranceDoor (at Y=3.5, Z=16.5) and ExitDoor (NE facet) physically block raycasts.
	if not _ray_hits_node(space, Vector3(0.0, 4.7, 18.5), Vector3(0.0, 4.7, 14.5), entrance):
		fail("locked EntranceDoor did not physically block passage")
	var exit_in := Vector3(10.8, 1.2, -8.8)
	var exit_out := Vector3(14.2, 1.2, -12.2)
	if not _ray_hits_node(space, exit_in, exit_out, exit_door):
		fail("locked ExitDoor did not physically block NE passage")

	# 360-degree containment sweep at 3 heights: Tier 0 (1.5 m), Tier 1 (3.9 m), and >= 10 m above Tier 1 (12.5 m).
	var sweep_heights: Array[float] = [1.5, 3.9, 12.5]
	for h: float in sweep_heights:
		for step: int in range(16):
			var angle: float = TAU * float(step) / 16.0
			var dir := Vector3(cos(angle), 0.0, sin(angle))
			# Start outside central pylon radius (3.2 m) and cast outward to 22 m.
			var from: Vector3 = Vector3(dir.x * 3.2, h, dir.z * 3.2)
			var to: Vector3 = Vector3(dir.x * 22.0, h, dir.z * 22.0)
			var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to))
			if hit.is_empty():
				fail("containment leak at height %.1f m along angle %.0f deg" % [h, rad_to_deg(angle)])

	# Even after Wave 3 opens NorthBreachShutter, the North Breach Bay must stay fully enclosed.
	breach_shutter.call("unlock", true)
	await _ticks(tree, 2)
	var bay_origin := Vector3(0.0, 1.5, -17.0)
	var bay_checks: Array = [
		[Vector3.FORWARD * 6.0, "north back wall"],
		[Vector3.LEFT * 7.0, "west bay wall"],
		[Vector3.RIGHT * 7.0, "east bay wall"],
		[Vector3.UP * 5.0, "bay ceiling"],
	]
	for check: Array in bay_checks:
		var offset: Vector3 = check[0] as Vector3
		var label: String = String(check[1])
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(bay_origin, bay_origin + offset))
		if hit.is_empty():
			fail("North Breach Bay containment leak: missing %s" % label)

	_cleanup_node(tree, scene)


func _kill_claw_via_weakpoint(enemy: Node, source: Node) -> void:
	if enemy == null or not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
		return
	var dmg: Node = enemy.get_node_or_null("Damageable")
	if dmg == null:
		return
	var dealt: float = float(dmg.call("damage_for", 100.0, true))
	if dealt > 0.0:
		Events.hit_landed.emit(enemy, Vector3.ZERO, Vector3.UP, dealt, true, false)
		dmg.call("apply_damage", 100.0, source, true)


func _has_physics_collider(root: Node) -> bool:
	if root is CollisionObject3D or root is CollisionShape3D:
		return true
	if root is CSGShape3D and bool((root as CSGShape3D).use_collision):
		return true
	for child: Node in root.get_children():
		if _has_physics_collider(child):
			return true
	return false


func _ray_hits_node(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, target: Node) -> bool:
	var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to))
	if hit.is_empty():
		return false
	var collider: Node = hit["collider"] as Node
	return collider == target or target.is_ancestor_of(collider)


func _load_scene(tree: SceneTree) -> Node3D:
	var packed: PackedScene = load(SCENE_PATH) as PackedScene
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
			var dmg: Node = child.get_node_or_null("Damageable")
			if dmg == null or not bool(dmg.get("_dead")):
				out.append(child)
	return out


func _ticks(tree: SceneTree, count: int) -> void:
	for i: int in range(count):
		await tree.physics_frame
	# Claws now drop out of SpawnChutes after a 0.7 s tell: let pending chute spawns land (#1085).
	for arena: Node in tree.root.find_children("Arena", "Node", true, false):
		var guard: int = 0
		while arena.has_method(&"get_pending_spawn_count") and int(arena.call(&"get_pending_spawn_count")) > 0 and guard < 300:
			guard += 1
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


## The baked piece keeps each CSG box as a BoxShape3D under BakedCollision, named like the CSG node was.
func _baked_box(scene: Node, node_name: String) -> CollisionShape3D:
	return scene.get_node_or_null("BakedCollision/%s" % node_name) as CollisionShape3D


func _box_size(shape_node: CollisionShape3D) -> Vector3:
	return (shape_node.shape as BoxShape3D).size


## Names of the CSG boxes under `parent_path` in the CSG source this piece is baked from (the baked piece keeps
## each one as `BakedCollision/<name>`, see `_baked_box`).
func _blockout_children(parent_path: String) -> Array[String]:
	var names: Array[String] = []
	var src: Node = (load("res://levels/level1/blockout/%s_blockout.tscn" % ARENA_ID) as PackedScene).instantiate()
	var parent: Node = src.get_node_or_null(parent_path)
	if parent != null:
		for c: Node in parent.get_children():
			if c is CSGBox3D:
				names.append(String(c.name))
	src.free()
	return names


## Task #1174: cover heights (1.1 m or 2.2 m, measured from the surface each piece stands on) and
## the grapple-hook rules from DESIGN.md (Arena rules): 18-24 m from the nearest neighbour, one visible from the entry.
func _check_cover_and_hooks(tree: SceneTree, scene: Node3D) -> void:
	var heights: Array[String] = []
	var covers: Array[Dictionary] = []
	for cover_name: String in _blockout_children("Geometry/Cover"):
		var box: CollisionShape3D = _baked_box(scene, cover_name)
		if box != null:
			covers.append({"n": cover_name, "h": _box_size(box).y, "top": box.global_position.y + _box_size(box).y * 0.5})
	var crates: Node = scene.get_node_or_null("Geometry/CoverCrates")
	if crates != null:
		for c2: Node in crates.get_children():
			for s: Node in c2.get_children():
				var cs := s as CollisionShape3D
				if cs != null and cs.shape is BoxShape3D:
					var sz: Vector3 = (cs.shape as BoxShape3D).size
					covers.append({"n": String(c2.name), "h": sz.y, "top": cs.global_position.y + sz.y * 0.5})
	if covers.is_empty():
		fail("no cover pieces found to measure")
	for cv: Dictionary in covers:
		var h: float = cv["h"]
		heights.append("%s=%.2f" % [cv["n"], h])
		if absf(h - 1.1) > 0.01 and absf(h - 2.2) > 0.01:
			fail("cover %s is %.2f m tall, expected 1.1 or 2.2" % [cv["n"], h])
	print("[%s] cover heights (m): %s" % [ARENA_ID, ", ".join(heights)])

	var gps: Array[Node3D] = []
	for n: Node in tree.get_nodes_in_group(&"grapple_point"):
		if scene.is_ancestor_of(n):
			gps.append(n as Node3D)
	if gps.is_empty():
		print("[%s] no grapple hooks in this arena: hook spacing and entry-visibility checks skipped" % ARENA_ID)
		return
	var dists: Array[String] = []
	for gp: Node3D in gps:
		var nearest: float = INF
		for other: Node3D in gps:
			if other != gp:
				nearest = minf(nearest, gp.global_position.distance_to(other.global_position))
		dists.append("%s=%.1f" % [gp.name, nearest])
		if gps.size() > 1 and (nearest < 18.0 or nearest > 24.0):
			fail("hook %s nearest neighbour %.1f m, expected 18-24" % [gp.name, nearest])
	print("[%s] hook nearest-neighbour distances (m): %s" % [ARENA_ID, ", ".join(dists)])
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	var eye: Vector3 = scene.get_node("PlayerSpawn").global_position + Vector3(0, 1.7, 0)
	var any_visible := false
	for gp2: Node3D in gps:
		var q := PhysicsRayQueryParameters3D.create(eye, gp2.global_position + Vector3.UP * 0.3)
		if space.intersect_ray(q).is_empty():
			any_visible = true
	if not any_visible:
		fail("no grapple hook visible from the entry")

