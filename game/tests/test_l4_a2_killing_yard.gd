extends RefCounted
## Headless tests for Level 4 Arena 2: The Killing Yard (Task #450).
## Scene loads, 4 waves in order, the east bunker opens only when Wave 3 starts, exits open on clear,
## at most 1 Brute and 1 Herald alive, containment holds before and after the expansion, 5-6 grapple hooks
## 18-24 m apart with one visible from the entry, two satchel ledges reachable by a scripted blast-jump.

const SCENE_PATH := "res://levels/level4/l4_a2_killing_yard.tscn"
const HIGHEST_WALKABLE_Y := 7.0

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_scene_layout_doors_pickups() -> void:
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
	# Yard footprint 58 x 48 m.
	var floor_box: Dictionary = _box(scene, "YardFloor")
	if not is_equal_approx(floor_box["size"].x, 58.0) or not is_equal_approx(floor_box["size"].z, 48.0):
		fail("yard floor should be 58 x 48 m, got %s" % str(floor_box["size"]))
	var annex: Dictionary = _box(scene, "AnnexFloor")
	if not is_equal_approx(annex["size"].x, 15.0):
		fail("annex should add 15 m, got %.1f" % annex["size"].x)
	# Both bunker shutters exist and start shut.
	for n: String in ["BunkerNorthShutter", "BunkerSouthShutter"]:
		var s: Node = scene.get_node_or_null(n)
		if s == null:
			fail("missing %s" % n)
		elif not bool(s.call("is_locked")):
			fail("%s should start locked" % n)
	# Cover heights 1.1 / 2.2 only, 4+ open tank traps.
	var traps: Array[String] = _names_under("Geometry/TankTraps")
	if traps.size() < 4:
		fail("need 4+ tank traps")
	for t: String in traps:
		if not is_equal_approx(float(_box(scene, t)["size"].y), 2.2):
			fail("tank trap %s height must be 2.2" % t)
	for c: String in _names_under("Geometry/Cover"):
		var cover: Dictionary = _box(scene, c)
		if not cover.is_empty() and not (is_equal_approx(cover["size"].y, 1.1) or is_equal_approx(cover["size"].y, 2.2)):
			fail("cover %s height %.2f must be 1.1 or 2.2" % [c, cover["size"].y])
	# Gantry deck at 7 m.
	var deck: Dictionary = _box(scene, "GantryDeck")
	if absf(deck["position"].y + deck["size"].y * 0.5 - 7.0) > 0.05:
		fail("gantry deck top should be 7.0 m")
	# Pickups: health + ammo on rims and high ledges, a large cache in the annex only.
	var health_high: bool = false
	var ammo_high: bool = false
	var rim_health: bool = false
	var rim_ammo: bool = false
	var cache_large: bool = false
	var cache_satchel: bool = false
	for p: Node in scene.get_node("PickupSpots").get_children():
		var kind: Variant = p.get("pickup_kind")
		var pos: Vector3 = (p as Node3D).global_position
		var is_health: bool = String(kind).begins_with("health")
		var is_ammo: bool = String(kind).begins_with("ammo")
		if pos.x > 30.0:
			if kind == &"health_large" or (is_health and String(p.name).contains("Large")):
				cache_large = true
			if kind == &"satchel":
				cache_satchel = true
			continue
		if is_health and pos.y > 5.5:
			health_high = true
		if is_ammo and pos.y > 5.5:
			ammo_high = true
		if is_health and pos.y < 1.0 and (absf(pos.x) > 26.0 or absf(pos.z) > 21.0):
			rim_health = true
		if is_ammo and pos.y < 4.0 and (absf(pos.x) > 26.0 or absf(pos.z) > 21.0):
			rim_ammo = true
	if not health_high or not ammo_high:
		fail("expected health and ammo on the high ledges")
	if not rim_health or not rim_ammo:
		fail("expected health and ammo on the outer rims")
	if not cache_large:
		fail("expected a large health pickup in the east bunker cache")
	if not cache_satchel:
		fail("expected satchel pickups in the east bunker cache")
	_cleanup(tree, scene)


func test_waves_composition_and_chutes() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	if scene == null:
		fail("failed to load %s" % SCENE_PATH)
		return
	var arena: Node = scene.get_node("Arena")
	var spawn_root: Node = scene.get_node("Arena/SpawnPoints")
	# [claws, pouncers, kites, brutes, heralds] per wave.
	var expected: Array = [[8, 0, 0, 0, 0], [4, 3, 2, 0, 0], [0, 1, 1, 1, 1], [7, 3, 2, 0, 0]]
	for i: int in range(4):
		var wave: Resource = arena.get("waves")[i]
		var counts: Dictionary[String, int] = {"claw": 0, "pouncer": 0, "kite": 0, "brute": 0, "herald": 0}
		var seen_markers: Dictionary[StringName, bool] = {}
		for entry: Resource in wave.get("spawns"):
			var scn: PackedScene = entry.get("enemy_scene")
			var count: int = int(entry.get("count"))
			var path: String = scn.resource_path
			var matched: bool = false
			for key: String in counts.keys():
				if path.contains(key) and not (key == "pouncer" and path.contains("claw")):
					counts[key] += count
					matched = true
					break
			if not matched:
				fail("wave %d uses an unexpected enemy %s" % [i + 1, path])
			var names: Array = entry.get("spawn_marker_names")
			if names.size() != count:
				fail("wave %d entry %s needs one marker per enemy (%d markers, %d enemies)" % [i + 1, path, names.size(), count])
			for n: StringName in names:
				var m: Node = spawn_root.get_node_or_null(NodePath(String(n)))
				if m == null:
					fail("wave %d marker %s missing" % [i + 1, n])
				elif not (m is SpawnChute) and not (String(n).begins_with("brute_") or String(n).begins_with("herald_")):
					fail("wave %d marker %s is not a SpawnChute" % [i + 1, n])
				if seen_markers.has(n):
					fail("wave %d puts two enemies on marker %s" % [i + 1, n])
				seen_markers[n] = true
		var got: Array = [counts["claw"], counts["pouncer"], counts["kite"], counts["brute"], counts["herald"]]
		if got != expected[i]:
			fail("wave %d expected %s (claw, pouncer, kite, brute, herald), got %s" % [i + 1, str(expected[i]), str(got)])
		if counts["brute"] > 1 or counts["herald"] > 1:
			fail("wave %d spawns more than 1 Brute / 1 Herald" % (i + 1))
	# Wave 4 must not add a Brute or Herald: Wave 3's pair may still be alive when it starts.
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


func test_lockdown_four_waves_bunker_only_on_wave_3_and_clear() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	# A Herald leaked by an earlier suite would make ours reject itself ("max 1 Herald alive").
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
	var shutters: Array[Node] = [scene.get_node("BunkerNorthShutter"), scene.get_node("BunkerSouthShutter")]
	var enemies: Node = scene.get_node("Arena/Enemies")
	var waves_seen: Array[int] = []
	var bunker_locked_at_wave: Dictionary[int, bool] = {}
	var on_wave := func(_id: StringName, wave: int) -> void:
		waves_seen.append(wave)
		var all_locked: bool = true
		for s: Node in shutters:
			all_locked = all_locked and bool(s.call("is_locked"))
		bunker_locked_at_wave[wave] = all_locked
	Events.wave_started.connect(on_wave)
	player.global_position = (scene.get_node("PlayerSpawn") as Node3D).global_position
	await _ticks(tree, 4)
	if bool(arena.call("is_active")):
		fail("arena locked while the player is still in the entry alcove")
	player.global_position = (scene.get_node("Arena/TriggerVolume") as Node3D).global_position
	await _ticks(tree, 4)
	if not bool(arena.call("is_active")) or not bool(entrance.call("is_locked")) or not bool(exit_door.call("is_locked")):
		fail("dropping in should lock the entrance and exit doors")
	var max_brutes: int = 0
	var max_heralds: int = 0
	var herald_wave: int = -1
	var brute_wave: int = -1
	var brute_x: float = -99.0
	for _round: int in range(160):
		var brutes: int = 0
		var heralds: int = 0
		for e: Node in _living(enemies):
			var sf: String = String(e.scene_file_path)
			if sf.ends_with("brute.tscn"):
				brutes += 1
				if brute_wave < 0:
					brute_wave = waves_seen.back() if not waves_seen.is_empty() else -1
					brute_x = (e as Node3D).global_position.x
			elif sf.ends_with("herald.tscn"):
				heralds += 1
				if herald_wave < 0:
					herald_wave = waves_seen.back() if not waves_seen.is_empty() else -1
		max_brutes = maxi(max_brutes, brutes)
		max_heralds = maxi(max_heralds, heralds)
		for e: Node in _living(enemies):
			var dmg: Node = e.get_node_or_null(^"Damageable")
			if dmg != null:
				dmg.call(&"apply_damage", 5000.0, player, false)
		await _ticks(tree, 6)
		if waves_seen.size() >= 4 and _living(enemies).is_empty() and not bool(entrance.call("is_locked")):
			break
	Events.wave_started.disconnect(on_wave)
	if waves_seen != [1, 2, 3, 4]:
		fail("expected waves 1,2,3,4 in order, saw %s" % str(waves_seen))
	for w: int in [1, 2]:
		if not bunker_locked_at_wave.get(w, false):
			fail("east bunker must stay shut during Wave %d" % w)
	for w: int in [3, 4]:
		if bunker_locked_at_wave.get(w, true):
			fail("east bunker should be open once Wave %d starts" % w)
	if brute_wave != 3 or herald_wave != 3:
		fail("Brute and Herald should both arrive in Wave 3 (brute wave %d, herald wave %d)" % [brute_wave, herald_wave])
	if brute_x < 30.0:
		fail("Brute should stride out of the east bunker (x>30), spawned at x=%.1f" % brute_x)
	if max_brutes > 1 or max_heralds > 1:
		fail("at most 1 Brute and 1 Herald alive, saw %d / %d" % [max_brutes, max_heralds])
	await _ticks(tree, 12)
	if bool(entrance.call("is_locked")) or bool(exit_door.call("is_locked")):
		fail("doors should unlock after wave 4 is cleared")
	_cleanup(tree, scene)


func test_containment_before_and_after_expansion() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	if scene == null:
		fail("failed to load %s" % SCENE_PATH)
		return
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	var y: float = HIGHEST_WALKABLE_Y + 10.0
	# Before: bunker shut. Rays from the yard centre at 10 m above the gantry must hit a wall.
	_check_rays(space, Vector3(0.0, y, 0.0), 48.0, "before")
	# The closed shutters stop a walker: a ray at head height from the yard into each bunker opening is blocked.
	for zc: float in [-8.4, 8.4]:
		var q := PhysicsRayQueryParameters3D.create(Vector3(24.0, 1.5, zc), Vector3(40.0, 1.5, zc))
		q.collide_with_areas = false
		if space.intersect_ray(q).is_empty():
			fail("closed bunker opening at z=%.1f is not blocked" % zc)
	var probe_names_before: Array = [
		["deck_west", Vector3(-15.0, 7.1, 0.0), Vector3(-1, 0, 0)], ["deck_east", Vector3(15.0, 7.1, 0.0), Vector3(1, 0, 0)],
		["roof_west", Vector3(-20.0, 6.6, -15.0), Vector3(-1, 0, -1)], ["roof_north", Vector3(14.0, 6.1, -17.5), Vector3(1, 0, -1)],
		["floor_south", Vector3(0.0, 0.1, 18.0), Vector3(0, 0, 1)], ["floor_north", Vector3(10.0, 0.1, -10.0), Vector3(0, 0, -1)],
		["floor_west", Vector3(-12.0, 0.1, 4.0), Vector3(-1, 0, 0)], ["floor_east_n", Vector3(20.0, 0.1, -8.4), Vector3(1, 0, 0)],
		["floor_east_s", Vector3(20.0, 0.1, 8.4), Vector3(1, 0, 0)], ["terrace_sw", Vector3(-24.0, 3.3, 19.0), Vector3(-1, 0, 1)],
		["terrace_se", Vector3(24.0, 3.3, 19.0), Vector3(1, 0, 1)]]
	await _run_probes(tree, scene, probe_names_before, -30.5, 30.5, -26.0, 27.0, "before")
	# After: open both shutters instantly. The yard grew 15 m: still contained.
	var roof_q := PhysicsRayQueryParameters3D.create(Vector3(37.0, 17.0, 0.0), Vector3(37.0, -2.0, 4.5))
	var roof_hit: Dictionary = space.intersect_ray(roof_q)
	if roof_hit.is_empty() or (roof_hit["position"] as Vector3).y < 5.0:
		fail("the closed bunker should be roofed (ray from above must hit the roof slab)")
	scene.call("open_bunker", true)
	await _ticks(tree, 6)
	var open_hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(37.0, 17.0, 0.0), Vector3(37.0, -2.0, 4.5)))
	if open_hit.is_empty() or (open_hit["position"] as Vector3).y > 3.0:
		fail("the blown-open bunker should have no roof (ray from above must reach the floor)")
	if not bool(scene.call("is_bunker_open")):
		fail("controller should report the bunker open")
	_check_rays(space, Vector3(0.0, y, 0.0), 60.0, "after (yard centre)")
	_check_rays(space, Vector3(37.0, y, 0.0), 30.0, "after (annex centre)")
	for zc: float in [-8.4, 8.4]:
		var q2 := PhysicsRayQueryParameters3D.create(Vector3(24.0, 1.5, zc), Vector3(40.0, 1.5, zc))
		q2.collide_with_areas = false
		if not space.intersect_ray(q2).is_empty():
			fail("opened bunker opening at z=%.1f is still blocked" % zc)
	var probe_names_after: Array = [
		["annex_east", Vector3(33.0, 0.1, -8.4), Vector3(1, 0, 0)], ["annex_east_s", Vector3(33.0, 0.1, 8.4), Vector3(1, 0, 0)],
		["annex_north", Vector3(40.0, 0.1, -3.0), Vector3(0, 0, -1)], ["annex_south", Vector3(40.0, 0.1, 3.0), Vector3(0, 0, 1)],
		["annex_loop_ne", Vector3(31.0, 0.1, -9.0), Vector3(1, 0, -1)], ["annex_loop_se", Vector3(31.0, 0.1, 9.0), Vector3(1, 0, 1)],
		["yard_east", Vector3(20.0, 0.1, 0.0), Vector3(1, 0, 0)], ["yard_ne", Vector3(22.0, 0.1, -14.0), Vector3(1, 0, -1)],
		["yard_se", Vector3(22.0, 0.1, 14.0), Vector3(1, 0, 1)]]
	await _run_probes(tree, scene, probe_names_after, -30.5, 46.5, -26.0, 27.0, "after")
	# One-way drop-in: nothing is within a running jump of the entry lip.
	var g: float = Tune.data.player_gravity_mps2
	var jv: float = sqrt(2.0 * g * Tune.data.player_jump_height_m)
	var drop_q := PhysicsRayQueryParameters3D.create(Vector3(0.0, 8.0, 25.6), Vector3(0.0, -2.0, 25.6))
	var drop_hit: Dictionary = space.intersect_ray(drop_q)
	if drop_hit.is_empty():
		fail("no drop-in surface at the south wall opening")
	else:
		var lip_y: float = (drop_hit["position"] as Vector3).y
		if lip_y < 2.5:
			fail("entry drop is only %.1f m, need a one-way drop-in" % lip_y)
		for group: String in ["Geometry/TankTraps", "Geometry/Cover"]:
			for n: String in _names_under(group):
				var b: Dictionary = _box(scene, n)
				if b.is_empty():
					continue
				var bpos: Vector3 = b["position"]
				var bsize: Vector3 = b["size"]
				var rise: float = lip_y - (bpos.y + bsize.y * 0.5)
				var disc: float = jv * jv - 2.0 * g * rise
				if disc <= 0.0:
					continue
				var reach: float = Tune.data.player_run_speed * (jv + sqrt(disc)) / g
				var dist: float = Vector2(bpos.x, bpos.z - 24.8).length() - 0.5 * minf(bsize.x, bsize.z)
				if dist < reach:
					fail("%s is within a running jump of the drop-in lip" % n)
	_cleanup(tree, scene)


func test_grapple_points_and_line_of_sight() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	if scene == null:
		fail("failed to load %s" % SCENE_PATH)
		return
	var points: Array[Node3D] = []
	for n: Node in scene.get_node("GrapplePoints").get_children():
		points.append(n as Node3D)
	if points.size() < 5 or points.size() > 6:
		fail("expected 5-6 grapple hooks (wide arena, DESIGN Arena rules), got %d" % points.size())
	for p: Node3D in points:
		if not p.is_in_group(&"grapple_point"):
			fail("%s is not a GrapplePoint" % p.name)
	# Gantry hooks 18-24 m apart; every hook's NEAREST neighbour is 18-24 m away (shared rule: test_arena_hook_rules.gd).
	var east: Node3D = scene.get_node("GrapplePoints/Grapple_GantryEast") as Node3D
	var west: Node3D = scene.get_node("GrapplePoints/Grapple_GantryWest") as Node3D
	var gd: float = east.global_position.distance_to(west.global_position)
	if gd < 18.0 or gd > 24.0:
		fail("gantry hooks are %.1f m apart, need 18-24" % gd)
	for p: Node3D in points:
		var nearest: float = INF
		for o: Node3D in points:
			if o != p:
				nearest = minf(nearest, p.global_position.distance_to(o.global_position))
		if nearest < 18.0 or nearest > 24.0:
			fail("%s nearest hook is %.1f m away, need 18-24" % [p.name, nearest])
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	var entry_eye: Vector3 = (scene.get_node("PlayerSpawn") as Node3D).global_position + Vector3(0.0, 1.7, 0.0)
	var seen_from_entry: bool = false
	var samples: Array[Vector3] = []
	for z: float in range(-22, 23, 3):
		for x: float in range(-27, 28, 3):
			var s: Vector3 = _ground(space, float(x), float(z))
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
	if not seen_from_entry:
		fail("no grapple point is visible from the entry")
	_cleanup(tree, scene)


func test_both_ledges_reachable_by_blast_jump() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	if scene == null:
		fail("failed to load %s" % SCENE_PATH)
		return
	var player: Player = scene.get_node("Player") as Player
	var g: float = Tune.data.player_gravity_mps2
	var v_feet: float = sqrt(2.0 * g * Tune.data.satchel_blast_jump_m)
	for ledge_name: String in ["Ledge_WestBunker", "Ledge_NorthBunker"]:
		var ledge: Dictionary = _box(scene, ledge_name)
		var top_y: float = ledge["position"].y + ledge["size"].y * 0.5
		if top_y < 5.5 or top_y > 7.0:
			fail("%s top %.2f m should be 5.5-7 m" % [ledge_name, top_y])
		if top_y <= Tune.data.player_jump_height_m + 1.0:
			fail("%s is reachable without a satchel" % ledge_name)
		var landed: bool = false
		var best_y: float = -99.0
		for start_dz: float in [1.6, 2.4, 3.2, 4.0]:
			player.global_position = Vector3(ledge["position"].x, 0.05, ledge["position"].z + ledge["size"].z * 0.5 + start_dz)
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
			if pos.x < min_x or pos.x > max_x or pos.z < min_z or pos.z > max_z or pos.y > 19.0 or pos.y < -3.0:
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


func _ground(space: PhysicsDirectSpaceState3D, x: float, z: float) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 9.0, z), Vector3(x, -5.0, z))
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


## #792: the piece is baked, so a named box is its `BoxShape3D` collision shape under `BakedCollision`
## (same name, same transform). Returns {size, position} or {} when there is none.
func _box(scene: Node, node_name: String) -> Dictionary:
	for n: Node in scene.find_children(node_name, "CollisionShape3D", true, false):
		var cs := n as CollisionShape3D
		if cs.shape is BoxShape3D:
			return {"size": (cs.shape as BoxShape3D).size, "position": cs.global_position}
	return {}


## Names of the boxes that were under `group` in the CSG blockout (the baked piece has no nodes under it).
func _names_under(group: String) -> Array[String]:
	var out: Array[String] = []
	var root: Node = (load("res://levels/level4/blockout/l4_a2_killing_yard_blockout.tscn") as PackedScene).instantiate()
	var holder: Node = root.get_node_or_null(NodePath(group))
	if holder != null:
		for c: Node in holder.get_children():
			out.append(String(c.name))
	root.free()
	return out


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
