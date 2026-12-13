extends RefCounted
## Headless tests for Level 1 Arena 1: The Dry Cistern (Task #281).
## Verifies scene load, 28x24 m layout + 1.5 tiers + piers + rim pickups, entry/exit ArenaDoors,
## 2 real JackalClaw waves (archway Wave 1 -> side sluice chutes Wave 2), and walking/jumping
## player-capsule containment inside the locked arena.

const SCENE_PATH := "res://levels/level1/l1_a1_dry_cistern.tscn"
const ARENA_ID := &"l1_a1_dry_cistern"
const CAPSULE_RADIUS_M := 0.4
const CAPSULE_HEIGHT_M := 1.8

var _failed: Array[String] = []
var _started_events: Array[StringName] = []
var _cleared_events: Array[StringName] = []
var _wave_events: Array = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_scene_loads_layout_doors_and_rim_pickups() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	if scene == null:
		fail("failed to load %s" % SCENE_PATH)
		return

	# PlayerSpawn on the +3.5 m survey entry approach.
	var spawn: Marker3D = scene.get_node_or_null("PlayerSpawn") as Marker3D
	if spawn == null:
		fail("missing root PlayerSpawn Marker3D")
	elif spawn.global_position.y < 3.4:
		fail("PlayerSpawn should sit on the 3.5 m survey entry approach, got y=%.2f" % spawn.global_position.y)

	# Entry and exit ArenaDoors present and wired to Arena.
	var arena: Node3D = scene.get_node_or_null("Arena") as Node3D
	var entrance: Node3D = scene.get_node_or_null("Arena/Doors/EntranceDoor") as Node3D
	var exit_door: Node3D = scene.get_node_or_null("Arena/Doors/ExitDoor") as Node3D
	if arena == null or entrance == null or exit_door == null:
		fail("missing Arena, EntranceDoor, or ExitDoor")
	else:
		var doors: Array = arena.call("get_doors")
		if doors.size() < 2 or not doors.has(entrance) or not doors.has(exit_door):
			fail("Arena did not register both EntranceDoor and ExitDoor")
		if bool(entrance.call("is_locked")):
			fail("EntranceDoor should start open before arena entry")
		if not bool(exit_door.call("is_locked")):
			fail("ExitDoor should start locked before arena entry")
		if int(arena.call("get_wave_count")) != 2:
			fail("expected exactly 2 waves, got %d" % int(arena.call("get_wave_count")))

	# 4 open-backed 2.2 m spillway piers.
	var piers_node: Node = scene.get_node_or_null("Geometry/SpillwayPiers")
	if piers_node == null:
		fail("missing Geometry/SpillwayPiers")
	else:
		for pier_name: String in ["Pier_NW", "Pier_NE", "Pier_SW", "Pier_SE"]:
			var pier: CollisionShape3D = _baked_box(scene, pier_name)
			var cap: CollisionShape3D = _baked_box(scene, "%s_Cap" % pier_name)
			if pier == null or cap == null:
				fail("missing spillway pier %s or cap" % pier_name)
			else:
				var top_y: float = cap.global_position.y + _box_size(cap).y * 0.5
				if not is_equal_approx(top_y, 2.2):
					fail("%s top height expected 2.2 m, got %.2f m" % [pier_name, top_y])

	# 1.5 tiers: 4 corner +1.5 m rim terraces reachable without grapple or satchel.
	var terraces: Node = scene.get_node_or_null("Geometry/TierHalfRimTerraces")
	if terraces == null:
		fail("missing Geometry/TierHalfRimTerraces")
	else:
		for t_name: String in ["NWRimTerrace", "NERimTerrace", "SWRimTerrace", "SERimTerrace"]:
			var box: CollisionShape3D = _baked_box(scene, t_name)
			if box == null:
				fail("missing rim terrace %s" % t_name)
			else:
				var top_y: float = box.global_position.y + _box_size(box).y * 0.5
				if not is_equal_approx(top_y, 1.5):
					fail("%s top expected 1.5 m, got %.2f m" % [t_name, top_y])

	# Outer-rim pickups: 2-3 small health and 2 ammo pickups.
	var pickups_node: Node = scene.get_node_or_null("PickupSpots")
	if pickups_node == null:
		fail("missing PickupSpots container")
	else:
		var health_count: int = 0
		var ammo_count: int = 0
		for child: Node in pickups_node.get_children():
			var kind: Variant = child.get("pickup_kind")
			if kind == &"health":
				# The one large health (task #1208) is counted by test_arena_pickups.gd.
				if child.scene_file_path != "res://pickups/health_large.tscn":
					health_count += 1
			elif kind == &"ammo_rifle" or kind == &"ammo_volley":
				ammo_count += 1
		if health_count < 2 or health_count > 3:
			fail("expected 2-3 small health pickups on outer rim, got %d" % health_count)
		if ammo_count != 2:
			fail("expected 2 ammo pickups on outer rim, got %d" % ammo_count)

	# No grapple points needed on Level 1 A1 main path.
	var grapples: Array = []
	for node: Node in tree.get_nodes_in_group(&"grapple_point"):
		if scene.is_ancestor_of(node):
			grapples.append(node)
	if not grapples.is_empty():
		fail("L1 A1 should not require grapple points on main path, found %d" % grapples.size())

	await _check_cover_and_hooks(tree, scene)
	_cleanup_node(tree, scene)


func test_two_waves_real_jackal_claws_and_door_lockin() -> void:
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
	var enemies_container: Node = scene.get_node("Arena/Enemies")
	var player: Node3D = scene.get_node("Player")

	# Standing on the +3.5 m survey overlook rim must NOT trigger lock-in prematurely.
	player.global_position = Vector3(0.0, 3.55, 12.2)
	await _ticks(tree, 4)
	if bool(arena.call("is_active")):
		fail("arena should not lock in while player is still on the +3.5 m survey overlook")

	# Drop into the basin TriggerVolume -> doors lock, Wave 1 spawns 2 real Jackal Claws from the archway.
	player.global_position = Vector3(0.0, 0.1, 8.5)
	await _ticks(tree, 4)

	if _started_events != [ARENA_ID]:
		fail("expected arena_started(&'%s'), got %s" % [ARENA_ID, _started_events])
	if _wave_events != [[ARENA_ID, 1]]:
		fail("expected wave_started 1, got %s" % [_wave_events])
	if not bool(entrance.call("is_locked")) or not bool(exit_door.call("is_locked")):
		fail("expected both EntranceDoor and ExitDoor locked on arena entry")

	var w1: Array[Node] = _living_children(enemies_container)
	if w1.size() != 2:
		fail("Wave 1 expected 2 Jackal Claws from the archway, got %d" % w1.size())
	else:
		for claw: Node in w1:
			if not claw.is_in_group(&"jackal_claw"):
				fail("Wave 1 enemy %s is not a real JackalClaw" % claw.name)
			var mask: Node = claw.get_node_or_null(^"MaskHitbox")
			if mask == null:
				fail("Wave 1 JackalClaw %s missing MaskHitbox" % claw.name)
			if claw is Node3D and (claw as Node3D).global_position.z > -11.0:
				fail("Wave 1 JackalClaw %s did not spawn inside the North archway (z=%.2f)" % [claw.name, (claw as Node3D).global_position.z])

		# Kill both Wave 1 Claws via mask weakpoint hits (30 * 2.5 = 75 >= 60 HP).
		for claw: Node in w1:
			var mask: Node = claw.get_node_or_null(^"MaskHitbox")
			if mask != null:
				mask.call(&"hit", Tune.data.pistol_damage, player)
		await _real_seconds(Tune.data.weakpoint_hitstop_s + 0.06)
		await _ticks(tree, 4)

	if int(arena.call("get_current_wave")) != 2:
		fail("expected Wave 2 after clearing Wave 1, got wave %d" % int(arena.call("get_current_wave")))

	# Wave 2: flank of real Jackal Claws from West & East side sluice chutes.
	var w2: Array[Node] = []
	for child: Node in _living_children(enemies_container):
		if not bool(child.get("is_dead")):
			w2.append(child)
	if w2.size() < 4:
		fail("Wave 2 expected 4 flanking Jackal Claws from side sluice chutes, got %d" % w2.size())
	else:
		var saw_west: bool = false
		var saw_east: bool = false
		for claw: Node in w2:
			if not claw.is_in_group(&"jackal_claw"):
				fail("Wave 2 enemy %s is not a real JackalClaw" % claw.name)
			if claw is Node3D:
				var cx: float = (claw as Node3D).global_position.x
				if cx < -10.0:
					saw_west = true
				elif cx > 10.0:
					saw_east = true
		if not saw_west or not saw_east:
			fail("Wave 2 Claws should flank from both West and East sluice chutes (west=%s, east=%s)" % [saw_west, saw_east])

		# Clear all Wave 2 Claws -> arena clears once and doors unlock.
		for claw: Node in w2:
			var dmg: Node = claw.get_node_or_null(^"Damageable")
			if dmg != null:
				dmg.call(&"apply_damage", 200.0, player, false)
		await _ticks(tree, 4)

	if _cleared_events != [ARENA_ID]:
		fail("expected arena_cleared once for %s, got %s" % [ARENA_ID, _cleared_events])
	if bool(entrance.call("is_locked")) or bool(exit_door.call("is_locked")):
		fail("expected EntranceDoor and ExitDoor unlocked after Wave 2 cleared")

	_cleanup_node(tree, scene)
	_disconnect_events()


func test_containment_holds_walking_player_capsule_cannot_leave() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	if scene == null:
		fail("failed to load %s" % SCENE_PATH)
		return

	var arena: Node3D = scene.get_node("Arena")
	var player: CharacterBody3D = scene.get_node("Player") as CharacterBody3D
	var enemies_container: Node = scene.get_node("Arena/Enemies")

	# Drop in to lock the arena and wait for EntranceDoor to finish slamming closed.
	player.global_position = Vector3(0.0, 0.1, 8.5)
	await _ticks(tree, 4)
	if not bool(arena.call("is_active")):
		fail("arena failed to activate before containment test")
	var close_ticks: int = ceili(Tune.data.arena_door_close_s * Engine.physics_ticks_per_second) + 6
	await _ticks(tree, close_ticks)

	# Park the player and pause spawned Claws at center so perimeter capsule probes are unobstructed.
	player.set("input_enabled", false)
	player.global_position = Vector3(0.0, 0.1, 0.0)
	for child: Node in enemies_container.get_children():
		child.set("ai_enabled", false)

	# Spawn a standalone player-sized CharacterBody3D capsule to probe walking + jumping against every boundary.
	var probe := CharacterBody3D.new()
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = CAPSULE_RADIUS_M
	cap.height = CAPSULE_HEIGHT_M
	col.shape = cap
	col.position = Vector3(0.0, CAPSULE_HEIGHT_M * 0.5, 0.0)
	probe.add_child(col)
	scene.add_child(probe)
	await _ticks(tree, 2)

	# Walk probe from inside the basin straight toward all 8 perimeter directions (including locked ExitDoor,
	# West/East sluice chutes, South 3.5 m one-way drop-in wall, and all 4 +1.5 m rim terrace corners).
	var walk_probes: Array[Dictionary] = [
		{"name": "north_exit_door", "start": Vector3(0.0, 0.05, -10.5), "dir": Vector3(0.0, 0.0, -1.0), "steps": 60},
		{"name": "south_dropin_wall", "start": Vector3(0.0, 0.05, 9.5), "dir": Vector3(0.0, 0.0, 1.0), "steps": 50, "jump": true},
		{"name": "west_sluice_chute", "start": Vector3(-12.0, 0.05, 0.0), "dir": Vector3(-1.0, 0.0, 0.0), "steps": 60},
		{"name": "east_sluice_chute", "start": Vector3(12.0, 0.05, 0.0), "dir": Vector3(1.0, 0.0, 0.0), "steps": 60},
		{"name": "nw_rim_corner", "start": Vector3(-12.0, 1.55, -9.5), "dir": Vector3(-0.707, 0.0, -0.707), "steps": 50, "jump": true},
		{"name": "ne_rim_corner", "start": Vector3(12.0, 1.55, -9.5), "dir": Vector3(0.707, 0.0, -0.707), "steps": 50, "jump": true},
		{"name": "sw_rim_corner", "start": Vector3(-12.0, 1.55, 9.5), "dir": Vector3(-0.707, 0.0, 0.707), "steps": 50, "jump": true},
		{"name": "se_rim_corner", "start": Vector3(12.0, 1.55, 9.5), "dir": Vector3(0.707, 0.0, 0.707), "steps": 50, "jump": true},
	]

	var dt: float = 1.0 / 60.0
	var jump_vel: float = sqrt(2.0 * Tune.data.player_gravity_mps2 * Tune.data.player_jump_height_m)
	for p: Dictionary in walk_probes:
		probe.global_position = p["start"]
		var vel := Vector3.ZERO
		var dir: Vector3 = p["dir"]
		var do_jump: bool = bool(p.get("jump", false))
		var grounded: bool = true
		for step_i: int in range(int(p["steps"])):
			vel.x = dir.x * Tune.data.player_run_speed
			vel.z = dir.z * Tune.data.player_run_speed
			if do_jump and step_i % 20 == 5 and grounded:
				vel.y = jump_vel
				grounded = false
			vel.y -= Tune.data.player_gravity_mps2 * dt
			var rem: Vector3 = vel * dt
			grounded = false
			for _slide: int in range(3):
				var hit: KinematicCollision3D = probe.move_and_collide(rem)
				if hit == null:
					break
				var n: Vector3 = hit.get_normal()
				if n.y > 0.7:
					grounded = true
					if vel.y < 0.0:
						vel.y = 0.0
				rem = hit.get_remainder().slide(n)
			var pos: Vector3 = probe.global_position
			# Must remain inside basin + enclosed sluice/archway pockets and below the 3.5 m survey rim.
			if pos.x < -17.1 or pos.x > 17.1 or pos.z < -15.6 or pos.z > 12.1 or pos.y < -0.25 or pos.y > 3.35:
				fail("containment breach on %s at %s" % [p["name"], str(pos)])
				break

	# Verify perimeter walls extend >= 10 m above the highest walkable basin tier (+1.5 m -> >= 11.5 m;
	# check solid collision up to Y = 11.2 m plus North/West/East/South upper containment at Y = 13.0 m).
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	var wall_rays: Array[Dictionary] = [
		{"name": "west_wall_13m", "from": Vector3(-11.0, 13.0, -7.0), "to": Vector3(-16.0, 13.0, -7.0)},
		{"name": "east_wall_13m", "from": Vector3(11.0, 13.0, -7.0), "to": Vector3(16.0, 13.0, -7.0)},
		{"name": "south_wall_13m", "from": Vector3(-9.0, 13.0, 9.0), "to": Vector3(-9.0, 13.0, 14.0)},
		{"name": "north_wall_11m", "from": Vector3(-9.0, 11.0, -9.0), "to": Vector3(-9.0, 11.0, -14.0)},
		{"name": "north_crest_13m", "from": Vector3(0.0, 13.0, -10.0), "to": Vector3(0.0, 13.0, -17.0)},
	]
	for ray_cfg: Dictionary in wall_rays:
		var q := PhysicsRayQueryParameters3D.create(ray_cfg["from"], ray_cfg["to"])
		if space.intersect_ray(q).is_empty():
			fail("containment wall ray %s missed perimeter wall" % ray_cfg["name"])

	_cleanup_node(tree, scene)


func test_survey_drop_in_stays_one_way_from_the_south_piers() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	if scene == null:
		fail("failed to load %s" % SCENE_PATH)
		return

	var overlook: CollisionShape3D = _baked_box(scene, "SurveyOverlookBlock")
	var lip_y: float = overlook.global_position.y + _box_size(overlook).y * 0.5
	var lip_z: float = overlook.global_position.z - _box_size(overlook).z * 0.5
	var g: float = Tune.data.player_gravity_mps2
	var jump_vel: float = sqrt(2.0 * g * Tune.data.player_jump_height_m)
	for pier_name: String in ["Pier_SW_Cap", "Pier_SE_Cap"]:
		var cap: CollisionShape3D = _baked_box(scene, pier_name)
		var rise: float = lip_y - (cap.global_position.y + _box_size(cap).y * 0.5)
		# Time until a running jump off the pier falls back below the lip.
		var air_s: float = (jump_vel + sqrt(jump_vel * jump_vel - 2.0 * g * rise)) / g
		var reach: float = Tune.data.player_run_speed * air_s
		var gap: float = lip_z - (cap.global_position.z + _box_size(cap).z * 0.5) - 2.0 * CAPSULE_RADIUS_M
		if gap < reach + 0.4:
			fail("%s can reach the survey lip: gap %.2f m, jump reach %.2f m" % [pier_name, gap, reach])

	_cleanup_node(tree, scene)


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
			out.append(child)
	return out


func _ticks(tree: SceneTree, count: int) -> void:
	for _i: int in range(count):
		await tree.physics_frame
	# Claws now drop out of SpawnChutes after a 0.7 s tell: let pending chute spawns land (#1085).
	for arena: Node in tree.root.find_children("Arena", "Node", true, false):
		var guard: int = 0
		while arena.has_method(&"get_pending_spawn_count") and int(arena.call(&"get_pending_spawn_count")) > 0 and guard < 300:
			guard += 1
			await tree.physics_frame


func _real_seconds(seconds: float) -> void:
	await (Engine.get_main_loop() as SceneTree).create_timer(seconds, true, false, true).timeout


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
	# A pier is a body plus a thin cap; its cover height is the cap top above the body's base.
	for pier_name: String in _blockout_children("Geometry/SpillwayPiers"):
		var pb: CollisionShape3D = _baked_box(scene, pier_name)
		var cap: CollisionShape3D = _baked_box(scene, "%s_Cap" % pier_name)
		if pb != null and cap != null:
			var base: float = pb.global_position.y - _box_size(pb).y * 0.5
			covers.append({"n": pier_name, "h": cap.global_position.y + _box_size(cap).y * 0.5 - base})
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

