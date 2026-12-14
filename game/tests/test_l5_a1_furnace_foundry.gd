extends RefCounted
## Headless tests for Level 5 Arena 1: The Furnace Foundry (Task #452).
## Layout and arena rules, 4 waves in order with Brute counts per wave (1 in Wave 2, two in Wave 4, 4 s apart
## from opposite chutes, the only wave with 2 alive at once), at most 1 Herald, lockdown + exits open on clear, containment
## from the floor, both catwalk rings, the bridges and the ledges, Kites under the trusses, hooks, ledges, vents.

const SCENE_PATH := "res://levels/level5/l5_a1_furnace_foundry.tscn"
const CEILING_Y := 15.0
const HIGHEST_WALKABLE_Y := 6.55
const KiteScene := preload("res://enemies/scrap_kite/scrap_kite.tscn")
const ClawScene := preload("res://enemies/jackal_claw/jackal_claw.tscn")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_scene_layout_doors_vents() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	if scene == null:
		fail("failed to load %s" % SCENE_PATH)
		return
	var arena: Node = scene.get_node_or_null("Arena")
	var entrance: Node = scene.get_node_or_null("Arena/Doors/EntranceDoor")
	var exit_door: Node = scene.get_node_or_null("Arena/Doors/ExitDoor")
	if scene.get_node_or_null("PlayerSpawn") == null:
		fail("missing PlayerSpawn")
	if arena == null or entrance == null or exit_door == null:
		fail("missing Arena / EntranceDoor / ExitDoor")
	else:
		if int(arena.call("get_wave_count")) != 4:
			fail("expected 4 waves, got %d" % int(arena.call("get_wave_count")))
		var doors: Array = arena.call("get_doors")
		if not doors.has(entrance) or not doors.has(exit_door):
			fail("Arena did not register both doors")
		if not (exit_door is BlastShutter):
			fail("ExitDoor should be a BlastShutter")
		if bool(entrance.call("is_locked")):
			fail("EntranceDoor should start open")
		if not bool(exit_door.call("is_locked")):
			fail("ExitDoor should start locked")
	# Hall 42 x 36 m, ceiling underside at 15 m.
	var west: Array = _box(scene, "Geometry/Walls/WestWall")
	var east: Array = _box(scene, "Geometry/Walls/EastWall")
	var inner_w: float = (east[0].x - east[1].x * 0.5) - (west[0].x + west[1].x * 0.5)
	if not is_equal_approx(inner_w, 42.0):
		fail("hall should be 42 m wide, got %.2f" % inner_w)
	var north: Array = _box(scene, "Geometry/Walls/NorthWallEast")
	var south: Array = _box(scene, "Geometry/Walls/SouthWallEast")
	var inner_d: float = (south[0].z - south[1].z * 0.5) - (north[0].z + north[1].z * 0.5)
	if not is_equal_approx(inner_d, 36.0):
		fail("hall should be 36 m deep, got %.2f" % inner_d)
	var ceil_box: Array = _box(scene, "Geometry/Walls/Ceiling")
	if not is_equal_approx(ceil_box[0].y - ceil_box[1].y * 0.5, CEILING_Y):
		fail("ceiling underside should be 15 m")
	# Two catwalk rings at 6 m, 4 bridges.
	for ring_name: String in ["OuterRingNorth", "OuterRingSouth", "OuterRingWest", "OuterRingEast", "InnerRingNorth", "InnerRingSouth", "InnerRingWest", "InnerRingEast"]:
		var r: Array = _box(scene, "Geometry/Rings/%s" % ring_name)
		if absf(r[0].y + r[1].y * 0.5 - 6.0) > 0.01:
			fail("%s top should be 6.0 m" % ring_name)
	var bridges: Array[String] = _box_names(scene, "Bridges", "Bridge")
	if bridges.size() != 4:
		fail("expected 4 pit bridges")
	for bridge: String in bridges:
		var bb: Array = _box(scene, "Geometry/Bridges/%s" % bridge)
		if absf(bb[0].y + bb[1].y * 0.5 - 6.0) > 0.01:
			fail("%s top should be 6.0 m" % bridge)
	# The pit is recessed below the floor.
	var pit: Array = _box(scene, "Geometry/Floors/PitFloor")
	if pit[0].y + pit[1].y * 0.5 > -2.5:
		fail("slag pit should be recessed at least 2.5 m")
	# Cover heights 1.1 / 2.2 only.
	var covers: Array[String] = _box_names(scene, "Cover", "Cover_")
	if covers.size() != 7:
		fail("expected 7 cover boxes, got %d" % covers.size())
	for cover: String in covers:
		var height: float = _box(scene, "Geometry/Cover/%s" % cover)[1].y
		if not (is_equal_approx(height, 1.1) or is_equal_approx(height, 2.2)):
			fail("cover %s height %.2f must be 1.1 or 2.2" % [cover, height])
	# Two furnace vents on the rim, staggered, floor level, inside the hall.
	var vents: Array[FurnaceVent] = scene.call("get_vents")
	if vents.size() != 2:
		fail("expected 2 furnace vents, got %d" % vents.size())
	else:
		if absf(vents[0].start_offset_s - vents[1].start_offset_s) < 1.0:
			fail("vents should be staggered")
		for v: FurnaceVent in vents:
			if absf(v.global_position.y) > 0.05 or absf(v.global_position.x) > 21.0 or absf(v.global_position.z) > 18.0:
				fail("vent %s is not on the hall floor" % v.name)
			if not v.auto_cycle:
				fail("vent %s should cycle through the fight" % v.name)
	# Pickups on rims and high ledges.
	var health_high := false
	var ammo_high := false
	var rim_health := false
	var rim_ammo := false
	var satchels := 0
	for p: Node in scene.get_node("PickupSpots").get_children():
		var kind: String = String(p.get("pickup_kind"))
		var pos: Vector3 = (p as Node3D).global_position
		if kind == "satchel":
			satchels += 1
		if kind.begins_with("health") and pos.y > 5.5:
			health_high = true
		if kind.begins_with("ammo") and pos.y > 5.5:
			ammo_high = true
		if kind.begins_with("health") and pos.y < 1.0 and (absf(pos.x) > 17.0 or absf(pos.z) > 14.0):
			rim_health = true
		if kind.begins_with("ammo") and pos.y < 1.0 and (absf(pos.x) > 17.0 or absf(pos.z) > 14.0):
			rim_ammo = true
	if not health_high or not ammo_high:
		fail("expected health and ammo on the high ledges / rings")
	if not rim_health or not rim_ammo:
		fail("expected health and ammo on the outer rim")
	if satchels < 2:
		fail("expected satchel pickups")
	_cleanup(tree, scene)


func test_waves_composition_and_chutes() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	if scene == null:
		fail("failed to load %s" % SCENE_PATH)
		return
	var arena: Node = scene.get_node("Arena")
	var spawn_root: Node = scene.get_node("Arena/SpawnPoints")
	# [claws, pouncers, kites, brutes, heralds] per wave: one Brute in Wave 2, two in Wave 4.
	var expected: Array = [[6, 0, 2, 0, 0], [3, 2, 0, 1, 0], [4, 2, 2, 0, 1], [1, 3, 2, 2, 0]]
	var total_brutes := 0
	var total_heralds := 0
	for i: int in range(4):
		var wave: Resource = arena.get("waves")[i]
		var counts: Dictionary[String, int] = {"claw": 0, "pouncer": 0, "kite": 0, "brute": 0, "herald": 0}
		var seen_markers: Dictionary[StringName, bool] = {}
		for entry: Resource in wave.get("spawns"):
			var scn: PackedScene = entry.get("enemy_scene")
			var count: int = int(entry.get("count"))
			var path: String = scn.resource_path
			var matched := false
			for key: String in counts.keys():
				if path.contains(key):
					counts[key] += count
					matched = true
					break
			if not matched:
				fail("wave %d uses an unexpected enemy %s" % [i + 1, path])
			var names: Array = entry.get("spawn_marker_names")
			if names.size() != count:
				fail("wave %d entry %s needs one marker per enemy" % [i + 1, path])
			for n: StringName in names:
				var m: Node = spawn_root.get_node_or_null(NodePath(String(n)))
				if m == null:
					fail("wave %d marker %s missing" % [i + 1, n])
				elif not (m is SpawnChute):
					fail("wave %d marker %s is not a SpawnChute" % [i + 1, n])
				if seen_markers.has(n):
					fail("wave %d puts two enemies on marker %s" % [i + 1, n])
				seen_markers[n] = true
		var got: Array = [counts["claw"], counts["pouncer"], counts["kite"], counts["brute"], counts["herald"]]
		if got != expected[i]:
			fail("wave %d expected %s (claw, pouncer, kite, brute, herald), got %s" % [i + 1, str(expected[i]), str(got)])
		total_brutes += counts["brute"]
		total_heralds += counts["herald"]
		if counts["herald"] > 1:
			fail("wave %d spawns more than 1 Herald" % (i + 1))
		if counts["brute"] > (2 if i == 3 else 1):
			fail("wave %d spawns too many Brutes" % (i + 1))
	if total_brutes != 3:
		fail("expected exactly 3 Brutes over the fight, got %d" % total_brutes)
	if total_heralds != 1:
		fail("expected exactly 1 Herald over the fight, got %d" % total_heralds)
	# Every enemy type appears.
	# Out of view: no sight line from the entry eye to any chute opening.
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	var eye: Vector3 = (scene.get_node("PlayerSpawn") as Node3D).global_position + Vector3(0.0, 1.7, 0.0)
	for chute: Node in spawn_root.get_children():
		if not (chute is SpawnChute):
			continue
		var c3 := chute as Node3D
		var opening: Vector3 = c3.global_position + Vector3(0.0, 1.2, 0.0) - c3.global_basis.z * 0.3
		if _clear(space, eye, opening):
			fail("chute %s is visible from the entry" % chute.name)
	_cleanup(tree, scene)


func test_lockdown_four_waves_two_brutes_together_in_wave_4() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for stray: Node in tree.get_nodes_in_group(&"herald"):
		if is_instance_valid(stray):
			stray.get_parent().remove_child(stray)
			stray.free()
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
		fail("walking onto the ring should lock the entrance and exit doors")
	var max_brutes_by_wave: Dictionary[int, int] = {}
	var max_heralds: int = 0
	var herald_wave: int = -1
	var brute_ids: Dictionary[int, int] = {}  # instance id -> wave first seen
	var kite_wave: int = -1
	# Rounds: kill everything, but Wave 4's Brutes are spared until both are in. The Wave 2 Brute is dead
	# by then (#2041: waves advance on threat).
	var brute_chutes: Array[SpawnChute] = []
	for n: String in ["brute_w", "brute_e"]:
		brute_chutes.append(scene.get_node("Arena/SpawnPoints/" + n) as SpawnChute)
	var clangs_before: Array[int] = [0, 0]
	var warned_tick: Array[int] = [-1, -1]
	var arrived_tick: Array[int] = []
	var arrived_x: Array[float] = []
	var arrived: Dictionary[int, bool] = {}
	for _round: int in range(200):
		var wave_now: int = waves_seen.back() if not waves_seen.is_empty() else 0
		var brutes: int = 0
		var heralds: int = 0
		for e: Node in _living(enemies):
			var sf: String = String(e.scene_file_path)
			if sf.ends_with("brute.tscn"):
				brutes += 1
				if not brute_ids.has(e.get_instance_id()):
					brute_ids[e.get_instance_id()] = wave_now
				if wave_now == 4 and not arrived.has(e.get_instance_id()):
					arrived[e.get_instance_id()] = true
					arrived_tick.append(_round * 6)
					arrived_x.append((e as Node3D).global_position.x)
			elif sf.ends_with("herald.tscn"):
				heralds += 1
				if herald_wave < 0:
					herald_wave = wave_now
			elif sf.ends_with("scrap_kite.tscn") and kite_wave < 0:
				kite_wave = wave_now
		max_brutes_by_wave[wave_now] = maxi(int(max_brutes_by_wave.get(wave_now, 0)), brutes)
		max_heralds = maxi(max_heralds, heralds)
		for i: int in range(2):
			if wave_now < 4:
				clangs_before[i] = brute_chutes[i].get_clang_play_count()
			elif warned_tick[i] < 0 and brute_chutes[i].get_clang_play_count() > clangs_before[i]:
				warned_tick[i] = _round * 6
		var spare_brutes: bool = wave_now == 4 and arrived.size() < 2
		for e: Node in _living(enemies):
			if spare_brutes and String(e.scene_file_path).ends_with("brute.tscn"):
				continue
			var dmg: Node = e.get_node_or_null(^"Damageable")
			if dmg != null:
				dmg.call(&"apply_damage", 5000.0, player, false)
		await _ticks(tree, 6)
		if waves_seen.size() >= 4 and _living(enemies).is_empty() and not bool(entrance.call("is_locked")):
			break
	Events.wave_started.disconnect(on_wave)
	if waves_seen != [1, 2, 3, 4]:
		fail("expected waves 1,2,3,4 in order, saw %s" % str(waves_seen))
	var wave_of_brutes: Array = brute_ids.values()
	wave_of_brutes.sort()
	if wave_of_brutes != [2, 4, 4]:
		fail("Brutes should arrive in Waves 2, 4 and 4, arrived in %s" % str(wave_of_brutes))
	for w: int in [1, 2, 3]:
		if int(max_brutes_by_wave.get(w, 0)) > 1:
			fail("at most 1 Brute alive in Wave %d, saw %d" % [w, int(max_brutes_by_wave.get(w, 0))])
	if int(max_brutes_by_wave.get(4, 0)) != 2:
		fail("Wave 4 should have both its Brutes alive at once, saw %d" % int(max_brutes_by_wave.get(4, 0)))
	if arrived_tick.size() != 2 or warned_tick.has(-1):
		fail("Wave 4: expected 2 Brutes, each with a chute warning (arrived %s, warned %s)" % [str(arrived_tick), str(warned_tick)])
	else:
		for gap: int in [arrived_tick[1] - arrived_tick[0], absi(warned_tick[1] - warned_tick[0])]:
			if absi(gap - 240) > 30:
				fail("Wave 4 Brutes should be 4 s (240 ticks) apart, got %d (arrived %s, warned %s)" % [gap, str(arrived_tick), str(warned_tick)])
		if arrived_x[0] * arrived_x[1] >= 0.0:
			fail("Wave 4 Brutes should come from opposite chutes, x = %s" % str(arrived_x))
	if herald_wave != 3 or max_heralds != 1:
		fail("exactly 1 Herald, in Wave 3 (wave %d, max alive %d)" % [herald_wave, max_heralds])
	if kite_wave != 1:
		fail("Kites should debut in Wave 1 (saw wave %d)" % kite_wave)
	await _ticks(tree, 12)
	if bool(entrance.call("is_locked")) or bool(exit_door.call("is_locked")):
		fail("exits should open once Wave 4 is cleared")
	_cleanup(tree, scene)


func test_containment_from_floor_rings_bridges_ledges() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	if scene == null:
		fail("failed to load %s" % SCENE_PATH)
		return
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	# Rays 24 directions at floor, ring, ledge and satchel-jump heights must hit a wall or the ceiling.
	for y: float in [1.0, 7.5, 14.0]:
		_check_rays(space, Vector3(0.0, y, 0.0), 70.0, "centre")
	_check_rays(space, Vector3(0.0, 8.0, 16.2), 70.0, "south outer ring")
	_check_rays(space, Vector3(-19.2, 8.0, 0.0), 70.0, "west outer ring")
	_check_rays(space, Vector3(19.2, 8.0, 0.0), 70.0, "east outer ring")
	_check_rays(space, Vector3(0.0, 8.0, -16.2), 70.0, "north outer ring")
	_check_rays(space, Vector3(11.3, 8.0, 0.0), 70.0, "inner ring")
	# Straight up from every rim stays under the ceiling slab.
	for p: Vector3 in [Vector3(-12.5, 6.6, 13.2), Vector3(12.5, 6.6, 13.2), Vector3(0, 6.1, 0), Vector3(19.2, 6.1, 12.0)]:
		var q := PhysicsRayQueryParameters3D.create(p, p + Vector3(0.0, 30.0, 0.0))
		if space.intersect_ray(q).is_empty():
			fail("no ceiling above %s" % str(p))
	# Walking-and-jumping capsules from every walkable tier cannot leave the hall.
	var probes: Array = [
		["outer_ring_south", Vector3(-6.0, 6.1, 16.3), Vector3(0, 0, 1)], ["outer_ring_south_e", Vector3(6.0, 6.1, 16.3), Vector3(1, 0, 1)],
		["outer_ring_west", Vector3(-19.2, 6.1, -10.0), Vector3(-1, 0, 0)], ["outer_ring_east", Vector3(19.2, 6.1, 10.0), Vector3(1, 0, 0)],
		["outer_ring_north", Vector3(8.0, 6.1, -16.3), Vector3(0, 0, -1)], ["outer_ring_nw", Vector3(-19.0, 6.1, -16.0), Vector3(-1, 0, -1)],
		["outer_ring_se", Vector3(19.0, 6.1, 16.0), Vector3(1, 0, 1)], ["inner_ring_west", Vector3(-11.3, 6.1, 0.0), Vector3(-1, 0, 0)],
		["inner_ring_east", Vector3(11.3, 6.1, 0.0), Vector3(1, 0, 0)], ["inner_ring_north", Vector3(0.0, 6.1, -8.3), Vector3(0, 0, -1)],
		["bridge_x", Vector3(0.0, 6.1, 3.0), Vector3(1, 0, 0)], ["bridge_z", Vector3(5.0, 6.1, 0.0), Vector3(0, 0, 1)],
		["ledge_sw", Vector3(-12.5, 6.6, 13.2), Vector3(-1, 0, 1)], ["ledge_se", Vector3(12.5, 6.6, 13.2), Vector3(1, 0, 1)],
		["floor_west", Vector3(-16.0, 0.1, 0.0), Vector3(-1, 0, 0)], ["floor_east", Vector3(16.0, 0.1, -6.0), Vector3(1, 0, 0)],
		["floor_south", Vector3(0.0, 0.1, 14.0), Vector3(0, 0, 1)], ["floor_north", Vector3(8.0, 0.1, -13.0), Vector3(0, 0, -1)],
		["floor_ne", Vector3(17.0, 0.1, -14.0), Vector3(1, 0, -1)], ["floor_sw", Vector3(-17.0, 0.1, 13.0), Vector3(-1, 0, 1)],
		["pit", Vector3(0.0, -2.9, 3.0), Vector3(1, 0, 1)]]
	await _run_probes(tree, scene, probes, -21.6, 21.6, -18.6, 18.6, "foundry")
	# The sealed exit shutter stops a walker.
	var q2 := PhysicsRayQueryParameters3D.create(Vector3(-15.0, 1.5, -14.0), Vector3(-15.0, 1.5, -22.0))
	q2.collide_with_areas = false
	if space.intersect_ray(q2).is_empty():
		fail("closed exit shutter does not block")
	_cleanup(tree, scene)


func test_grapple_points_ledges_and_ceiling_trusses() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	if scene == null:
		fail("failed to load %s" % SCENE_PATH)
		return
	var points: Array[Node3D] = []
	for n: Node in scene.get_node("GrapplePoints").get_children():
		points.append(n as Node3D)
	if points.size() < 5 or points.size() > 6:
		fail("expected 5-6 grapple hooks, got %d" % points.size())
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	for p: Node3D in points:
		if not p.is_in_group(&"grapple_point"):
			fail("%s is not a GrapplePoint" % p.name)
		var up := PhysicsRayQueryParameters3D.create(p.global_position, p.global_position + Vector3(0.0, 6.0, 0.0))
		var hit: Dictionary = space.intersect_ray(up)
		if hit.is_empty() or (hit["collider"] as Node).get_parent().name != "Trusses":
			fail("%s does not hang under a truss" % p.name)
		var has_neighbour := false
		for o: Node3D in points:
			if o != p:
				var d: float = p.global_position.distance_to(o.global_position)
				if d >= 18.0 and d <= 24.0:
					has_neighbour = true
		if not has_neighbour:
			fail("%s has no grapple neighbour 18-24 m away" % p.name)
	# One hook is visible from the entry; every hook is reachable by sight from walkable ground within 25 m.
	var entry_eye: Vector3 = (scene.get_node("PlayerSpawn") as Node3D).global_position + Vector3(0.0, 1.7, 0.0)
	var seen_from_entry := false
	var samples: Array[Vector3] = []
	for z: float in range(-17, 18, 3):
		for x: float in range(-20, 21, 3):
			for top: float in [8.0, 3.0]:
				var s: Vector3 = _ground(space, float(x), float(z), top)
				if s.y > -50.0:
					samples.append(s)
	for p: Node3D in points:
		if _clear(space, entry_eye, p.global_position):
			seen_from_entry = true
		var ok := false
		for s: Vector3 in samples:
			var eye: Vector3 = s + Vector3(0.0, 1.7, 0.0)
			if eye.distance_to(p.global_position) <= 25.0 and _clear(space, eye, p.global_position):
				ok = true
				break
		if not ok:
			fail("%s has no line of sight from walkable ground within 25 m" % p.name)
	if not seen_from_entry:
		fail("no grapple point is visible from the entry")
	# Two ledges 5.5-7 m, not reachable without a satchel, and a scripted blast jump lands on each.
	var player: Player = scene.get_node("Player") as Player
	var g: float = Tune.data.player_gravity_mps2
	var v_feet: float = sqrt(2.0 * g * Tune.data.satchel_blast_jump_m)
	var ledges: Array[String] = _box_names(scene, "SatchelLedges", "Ledge_")
	if ledges.size() != 2:
		fail("expected exactly 2 satchel ledges")
	for ledge: String in ledges:
		var lb: Array = _box(scene, "Geometry/SatchelLedges/%s" % ledge)
		var centre: Vector3 = lb[0]
		var top_y: float = centre.y + lb[1].y * 0.5
		if top_y < 5.5 or top_y > 7.0:
			fail("%s top %.2f m should be 5.5-7 m" % [ledge, top_y])
		if top_y <= Tune.data.player_jump_height_m + 1.0:
			fail("%s is reachable without a satchel" % ledge)
		var landed := false
		var best_y: float = -99.0
		for start_dz: float in [1.6, 2.4, 3.2, 4.0]:
			player.global_position = Vector3(centre.x, 0.05, centre.z - lb[1].z * 0.5 - start_dz)
			player.velocity = Vector3.ZERO
			await _ticks(tree, 3)
			player.launch(Vector3(0.0, v_feet, 5.0))
			for t: int in range(150):
				await _ticks(tree, 1)
				best_y = maxf(best_y, player.global_position.y)
				if player.is_on_floor() and player.global_position.y > top_y - 0.3:
					landed = true
					break
				if player.is_on_floor() and t > 20:
					break
			if landed:
				break
		if not landed:
			fail("scripted blast-jump never lands on %s (top %.1f, peak %.1f)" % [ledge, top_y, best_y])
	_cleanup(tree, scene)


func test_kites_stay_under_ceiling_and_trusses() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	if scene == null:
		fail("failed to load %s" % SCENE_PATH)
		return
	var player: Node3D = scene.get_node("Player")
	var kites: Array[Node3D] = []
	for pos: Vector3 in [Vector3(-9.0, 9.0, -12.0), Vector3(9.0, 9.0, -12.0), Vector3(0.0, 9.0, 4.0)]:
		var k: Node3D = KiteScene.instantiate() as Node3D
		scene.get_node("Arena/Enemies").add_child(k)
		k.global_position = pos
		k.call("set_target", player)  # headless has no current_scene for the Kite to search
		kites.append(k)
	# A Kite measures its band from the player's feet, so check from the floor and from a 6 m ring.
	for spot: Vector3 in [Vector3(0.0, 0.05, 12.0), Vector3(0.0, 6.05, 8.25)]:
		var min_y: float = 99.0
		var max_y: float = -99.0
		for t: int in range(480):
			player.global_position = spot
			await _ticks(tree, 1)
			if t < 150:
				continue
			for k: Node3D in kites:
				if not is_instance_valid(k) or k.is_queued_for_deletion() or k.get("is_dead") == true:
					continue
				min_y = minf(min_y, k.global_position.y)
				max_y = maxf(max_y, k.global_position.y)
		if min_y < 9.9 or max_y > 12.05:
			fail("player at y=%.0f: Kites flew %.2f..%.2f m, the arena band is 10..12 m" % [spot.y, min_y, max_y])
	_cleanup(tree, scene)


func test_vent_burns_a_blasted_enemy() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	if scene == null:
		fail("failed to load %s" % SCENE_PATH)
		return
	var vents: Array[FurnaceVent] = scene.call("get_vents")
	for v: FurnaceVent in vents:
		v.set_physics_process(false)
		v.set_phase(FurnaceVent.Phase.ACTIVE, 0.5)
		var claw: Node3D = ClawScene.instantiate() as Node3D
		scene.get_node("Arena/Enemies").add_child(claw)
		claw.set_physics_process(false)
		claw.global_position = v.global_position + Vector3(0.0, 0.1, 0.0)
		claw.set("knockback_velocity", Vector3(0.0, 8.0, 5.0))
		v.step(0.1)
		if claw.get("is_dead") != true:
			fail("%s did not burn up a blasted Claw" % v.name)
		if is_instance_valid(claw):
			claw.queue_free()
	_cleanup(tree, scene)


func _check_rays(space: PhysicsDirectSpaceState3D, origin: Vector3, reach: float, label: String) -> void:
	for i: int in range(24):
		var ang: float = TAU * float(i) / 24.0
		var to := origin + Vector3(cos(ang) * reach, 0.0, sin(ang) * reach)
		if _clear(space, origin, to):
			fail("containment ray %d (%.0f deg, %s) does not hit a wall within %.0f m at y=%.1f" % [i, rad_to_deg(ang), label, reach, origin.y])


func _run_probes(tree: SceneTree, scene: Node3D, probes: Array, min_x: float, max_x: float, min_z: float, max_z: float, label: String) -> void:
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
	for p: Array in probes:
		probe.global_position = p[1]
		var vel := Vector3.ZERO
		var dir: Vector3 = (p[2] as Vector3).normalized()
		for step: int in range(180):
			vel.x = dir.x * Tune.data.player_run_speed
			vel.z = dir.z * Tune.data.player_run_speed
			if step % 25 == 5 and probe.is_on_floor():
				vel.y = jump_vel
			vel.y -= Tune.data.player_gravity_mps2 * dt
			probe.velocity = vel
			probe.move_and_slide()
			vel.y = probe.velocity.y
			var pos: Vector3 = probe.global_position
			if pos.x < min_x or pos.x > max_x or pos.z < min_z or pos.z > max_z or pos.y > CEILING_Y or pos.y < -4.0:
				fail("containment breach (%s) on %s at %s" % [label, p[0], str(pos)])
				break
	probe.queue_free()


func _living(enemies: Node) -> Array[Node]:
	var living: Array[Node] = []
	for e: Node in enemies.get_children():
		var dead: Variant = e.get("is_dead")
		if not e.is_queued_for_deletion() and dead != true:
			living.append(e)
	return living


func _ground(space: PhysicsDirectSpaceState3D, x: float, z: float, top: float) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, top, z), Vector3(x, -5.0, z))
	var hit: Dictionary = space.intersect_ray(q)
	if hit.is_empty():
		return Vector3(x, -100.0, z)
	var n: Vector3 = hit["normal"] as Vector3
	if n.y < 0.7:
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


## [centre, size] of the box named at `path`: the CSG box, or (#1808, the arena is baked) its collider of the
## same name in `BakedCollision`, or in its own body when it was baked as a scope.
func _box(scene: Node3D, path: String) -> Array:
	var node: Node = scene.get_node_or_null(path)
	if node is CSGBox3D:
		return [(node as CSGBox3D).global_position, (node as CSGBox3D).size]
	var cs := scene.get_node_or_null("BakedCollision/" + path.get_file()) as CollisionShape3D
	if cs == null and node != null:
		cs = node.get_node_or_null("Shape") as CollisionShape3D
	if cs == null or not (cs.shape is BoxShape3D):
		fail("no box for %s" % path)
		return [Vector3.INF, Vector3.ZERO]
	return [cs.global_position, (cs.shape as BoxShape3D).size]


## Names of the boxes of one group (`Geometry/<group>`), CSG or baked, by their name prefix.
func _box_names(scene: Node3D, group: String, prefix: String) -> Array[String]:
	var names: Array[String] = []
	for holder: String in ["Geometry/" + group, "BakedCollision"]:
		for c: Node in scene.get_node(holder).get_children():
			if (c is CSGBox3D or c is CollisionShape3D) and String(c.name).begins_with(prefix):
				names.append(String(c.name))
	return names
