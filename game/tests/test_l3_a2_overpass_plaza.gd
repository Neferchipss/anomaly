extends RefCounted
## Headless tests for Level 3 Arena 2: The Overpass Plaza (Task #394).
## Scene loads, 3 waves, the Brute bursts out of the opened north tunnel in Wave 2, containment holds,
## doors present, every GrapplePoint is visible from walkable ground within 25 m, and both
## satchel ledges are reachable by a scripted blast-jump.

const SCENE_PATH := "res://levels/level3/l3_a2_overpass_plaza.tscn"
const HIGHEST_WALKABLE_Y := 6.5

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
	if not (scene.get_node_or_null("KiteOrbit1") is Marker3D):
		fail("missing KiteOrbit1 Marker3D")
	if scene.get_node_or_null("Geometry/StoryProps/StoryBeat_ScorchedBusHull") == null:
		fail("missing the scorched centaur-tread story-beat placeholder")
	if arena == null or entrance == null or exit_door == null:
		fail("missing Arena / EntranceDoor / ExitDoor")
	else:
		if int(arena.call("get_wave_count")) != 3:
			fail("expected 3 waves, got %d" % int(arena.call("get_wave_count")))
		var doors: Array = arena.call("get_doors")
		if not doors.has(entrance) or not doors.has(exit_door):
			fail("Arena did not register both doors")
		if not (exit_door is BlastShutter):
			fail("ExitDoor should be a BlastShutter")
		if bool(entrance.call("is_locked")):
			fail("EntranceDoor should start open")
		if not bool(exit_door.call("is_locked")):
			fail("ExitDoor should start locked")
	# Overpass deck at 6.5 m, piers at 2.2 m (4+), cover heights 1.1 / 2.2 only.
	var deck: Dictionary = _box(scene, "Geometry/Overpass/OverpassWestSpan")
	if absf((deck["pos"] as Vector3).y + (deck["size"] as Vector3).y * 0.5 - HIGHEST_WALKABLE_Y) > 0.05:
		fail("overpass deck top should be 6.5 m")
	var piers: Array[Dictionary] = _boxes(scene, "Geometry/ConcretePiers")
	if piers.size() < 4:
		fail("need 4+ concrete piers, got %d" % piers.size())
	for p: Dictionary in piers:
		if not is_equal_approx((p["size"] as Vector3).y, 2.2):
			fail("pier %s height %.2f must be 2.2" % [p["name"], (p["size"] as Vector3).y])
	for c: Dictionary in _boxes(scene, "Geometry/Cover"):
		var height: float = (c["size"] as Vector3).y
		if not (is_equal_approx(height, 1.1) or is_equal_approx(height, 2.2)):
			fail("cover %s height %.2f must be 1.1 or 2.2" % [c["name"], height])
	# Piers break a gatling line: a ray from the tunnel mouth to a pier-sheltered spot is blocked.
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	var brute_eye: Vector3 = (scene.get_node("Arena/SpawnPoints/brute_north_tunnel") as Node3D).global_position + Vector3(0.0, 1.6, 0.0)
	var shelters: int = 0
	for p: Dictionary in piers:
		var pier_pos: Vector3 = p["pos"]
		var behind: Vector3 = pier_pos + (pier_pos - brute_eye).normalized() * 2.0
		behind.y = 1.2
		var q := PhysicsRayQueryParameters3D.create(brute_eye, behind)
		if not space.intersect_ray(q).is_empty():
			shelters += 1
	if shelters < 3:
		fail("only %d piers shelter a player from a Brute at the tunnel mouth" % shelters)
	# Pickups: health on the deck and one ledge, ammo incl. volley on the outer rim.
	var health_deck: bool = false
	var health_ledge: bool = false
	var volley: bool = false
	var ammo: bool = false
	for p: Node in scene.get_node("PickupSpots").get_children():
		var kind: Variant = p.get("pickup_kind")
		var pos: Vector3 = (p as Node3D).global_position
		if kind == &"health" and absf(pos.y - 6.5) < 0.6 and absf(pos.z) < 3.0:
			health_deck = true
		elif kind == &"health" and absf(pos.y - 6.0) < 0.6 and pos.z < -8.0:
			health_ledge = true
		elif kind == &"ammo_volley" and pos.y < 1.0 and Vector2(pos.x, pos.z).length() > 12.0:
			volley = true
		elif kind == &"ammo_rifle" and pos.y < 1.0 and Vector2(pos.x, pos.z).length() > 12.0:
			ammo = true
	if not health_deck:
		fail("expected health on the overpass deck")
	if not health_ledge:
		fail("expected health on a ledge")
	if not volley or not ammo:
		fail("expected rifle + volley ammo on the outer rim")
	_cleanup(tree, scene)


func test_waves_composition_and_chutes() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	if scene == null:
		fail("failed to load %s" % SCENE_PATH)
		return
	var arena: Node = scene.get_node("Arena")
	var spawn_root: Node = scene.get_node("Arena/SpawnPoints")
	# [claws, pouncers, brutes] per wave.
	var expected: Array = [[7, 0, 0], [3, 0, 1], [4, 2, 0]]
	for i: int in range(3):
		var wave: Resource = arena.get("waves")[i]
		var claws: int = 0
		var pouncers: int = 0
		var brutes: int = 0
		for entry: Resource in wave.get("spawns"):
			var scn: PackedScene = entry.get("enemy_scene")
			var count: int = int(entry.get("count"))
			if scn.resource_path.ends_with("jackal_claw.tscn"):
				claws += count
			elif scn.resource_path.ends_with("jackal_pouncer.tscn"):
				pouncers += count
			elif scn.resource_path.ends_with("brute.tscn"):
				brutes += count
			else:
				fail("wave %d uses an unexpected enemy %s" % [i + 1, scn.resource_path])
			for n: StringName in entry.get("spawn_marker_names"):
				var m: Node = spawn_root.get_node_or_null(NodePath(String(n)))
				if m == null:
					fail("wave %d marker %s missing" % [i + 1, n])
				elif not (m is SpawnChute) and n != &"brute_north_tunnel":
					fail("wave %d marker %s is not a SpawnChute" % [i + 1, n])
		if [claws, pouncers, brutes] != expected[i]:
			fail("wave %d expected %s (claws, pouncers, brutes), got %s" % [i + 1, expected[i], str([claws, pouncers, brutes])])
	# Out of view: no sight line from the entry eye to any chute opening.
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	var eye: Vector3 = (scene.get_node("PlayerSpawn") as Node3D).global_position + Vector3(0.0, 1.7, 0.0)
	for chute: Node in spawn_root.get_children():
		if not (chute is SpawnChute):
			continue
		var c3 := chute as Node3D
		var opening: Vector3 = c3.global_position + Vector3(0.0, 1.2, 0.0) - c3.global_basis.z * 0.3
		var q := PhysicsRayQueryParameters3D.create(eye, opening)
		q.collide_with_areas = false
		if _clear(space, eye, opening):
			fail("chute %s is visible from the entry" % chute.name)
	_cleanup(tree, scene)


func test_lockdown_brute_tunnel_and_clear() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	if scene == null:
		fail("failed to load %s" % SCENE_PATH)
		return
	var arena: Node = scene.get_node("Arena")
	var player: Node3D = scene.get_node("Player")
	var entrance: Node = scene.get_node("Arena/Doors/EntranceDoor")
	var exit_door: Node = scene.get_node("Arena/Doors/ExitDoor")
	var tunnel: Node = scene.get_node("NorthTunnelShutter")
	var enemies: Node = scene.get_node("Arena/Enemies")
	var waves_seen: Array[int] = []
	var on_wave := func(_id: StringName, wave: int) -> void:
		waves_seen.append(wave)
	Events.wave_started.connect(on_wave)
	player.global_position = (scene.get_node("PlayerSpawn") as Node3D).global_position
	await _ticks(tree, 4)
	if bool(arena.call("is_active")):
		fail("arena locked while the player is still in the entry alcove")
	if not bool(tunnel.call("is_locked")):
		fail("north tunnel should be shut before the fight")
	player.global_position = (scene.get_node("Arena/TriggerVolume") as Node3D).global_position
	await _ticks(tree, 4)
	if not bool(arena.call("is_active")) or not bool(entrance.call("is_locked")) or not bool(exit_door.call("is_locked")):
		fail("dropping in should lock the entrance and exit doors")
	if not bool(tunnel.call("is_locked")):
		fail("north tunnel must stay shut during Wave 1")
	var brute_seen: bool = false
	var brute_wave: int = -1
	for _round: int in range(60):
		for e: Node in _living(enemies):
			if String(e.scene_file_path).ends_with("brute.tscn") and not brute_seen:
				brute_seen = true
				brute_wave = waves_seen.back() if not waves_seen.is_empty() else -1
				if bool(tunnel.call("is_locked")):
					fail("north tunnel BlastShutter should be open once the Brute's wave starts")
				if (e as Node3D).global_position.z > -17.0:
					fail("Brute should spawn behind the tunnel shutter (z<=-17), got z=%.1f" % (e as Node3D).global_position.z)
		for e: Node in _living(enemies):
			var dmg: Node = e.get_node_or_null(^"Damageable")
			if dmg != null:
				dmg.call(&"apply_damage", 5000.0, player, false)
		await _ticks(tree, 6)
		if waves_seen.size() >= 3 and _living(enemies).is_empty() and not bool(entrance.call("is_locked")):
			break
	Events.wave_started.disconnect(on_wave)
	if waves_seen.size() != 3:
		fail("expected 3 waves to start, saw %s" % str(waves_seen))
	if not brute_seen:
		fail("the Brute never spawned")
	elif brute_wave != 2:
		fail("the Brute should spawn in Wave 2, spawned in wave %d" % brute_wave)
	await _ticks(tree, 12)
	if bool(entrance.call("is_locked")) or bool(exit_door.call("is_locked")):
		fail("doors should unlock after wave 3 is cleared")
	_cleanup(tree, scene)


func test_containment_and_one_way_drop_in() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	if scene == null:
		fail("failed to load %s" % SCENE_PATH)
		return
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	var y: float = HIGHEST_WALKABLE_Y + 10.0
	# 16 radial rays from the plaza centre at 10 m above the deck must all hit a wall within 32 m.
	for i: int in range(16):
		var ang: float = TAU * float(i) / 16.0
		var from := Vector3(0.0, y, 0.0)
		var to := Vector3(cos(ang) * 32.0, y, sin(ang) * 32.0)
		if _clear(space, from, to):
			fail("containment ray %d (%.0f deg) does not reach %.1f m (10 m above the highest tier)" % [i, rad_to_deg(ang), y])
	# Inward lips: a ray straight down above each side wall hits the lip.
	for lip: Array in [["west", Vector3(-20.5, 19.5, 0.0)], ["east", Vector3(20.5, 19.5, 0.0)]]:
		var q2 := PhysicsRayQueryParameters3D.create(lip[1], lip[1] + Vector3(0, -5, 0))
		if space.intersect_ray(q2).is_empty():
			fail("missing inward lip on the %s wall" % lip[0])
	# Capsule probes run and jump at the perimeter from every tier and never leave the footprint.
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
	var probes: Array = [["deck_west", Vector3(-19.0, 6.6, 0.0), Vector3(-1, 0, 0)], ["deck_east", Vector3(19.0, 6.6, 0.0), Vector3(1, 0, 0)],
			["ledge_nw", Vector3(-14.0, 6.0, -13.3), Vector3(-1, 0, -1)], ["ledge_ne", Vector3(14.0, 6.0, -13.3), Vector3(1, 0, -1)],
			["floor_south", Vector3(0.0, 0.1, 10.0), Vector3(0, 0, 1)], ["floor_north", Vector3(10.0, 0.1, -10.0), Vector3(0, 0, -1)],
			["floor_west", Vector3(-12.0, 0.1, 4.0), Vector3(-1, 0, 0)], ["floor_east", Vector3(12.0, 0.1, 4.0), Vector3(1, 0, 0)]]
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
			if absf(pos.x) > 23.0 or pos.z < -23.0 or pos.z > 27.0 or pos.y > 18.0 or pos.y < -3.0:
				fail("containment breach on %s at %s" % [p[0], str(pos)])
				break
	probe.queue_free()
	# One-way drop-in: nothing in the plaza is within a running jump of the entry lip, so nobody climbs back.
	var g: float = Tune.data.player_gravity_mps2
	var jv: float = sqrt(2.0 * g * Tune.data.player_jump_height_m)
	var lip_pos := Vector3(0.0, 0.0, 19.4)
	var drop_q := PhysicsRayQueryParameters3D.create(Vector3(0.0, 8.0, 21.5), Vector3(0.0, -2.0, 21.5))
	var drop_hit: Dictionary = space.intersect_ray(drop_q)
	if drop_hit.is_empty():
		fail("no drop-in surface at the south wall opening")
	else:
		var lip_y: float = (drop_hit["position"] as Vector3).y
		if lip_y < 2.5:
			fail("entry drop is only %.1f m, need a one-way drop-in" % lip_y)
		# Floor pocket directly below: highest cover the player could jump back up from.
		for b: Dictionary in _boxes(scene, "Geometry/ConcretePiers"):
			var pos_b: Vector3 = b["pos"]
			var size_b: Vector3 = b["size"]
			var rise: float = lip_y - (pos_b.y + size_b.y * 0.5)
			var disc: float = jv * jv - 2.0 * g * rise
			if disc <= 0.0:
				continue
			var reach: float = Tune.data.player_run_speed * (jv + sqrt(disc)) / g
			var dist: float = Vector2(pos_b.x - lip_pos.x, pos_b.z - lip_pos.z).length() - 0.5 * minf(size_b.x, size_b.z)
			if dist < reach:
				fail("%s is within a running jump of the drop-in lip" % b["name"])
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
		fail("expected 5-6 grapple points, got %d" % points.size())
	for p: Node3D in points:
		if not p.is_in_group(&"grapple_point"):
			fail("%s is not a GrapplePoint" % p.name)
	# Each point has a neighbour 18-24 m away (a chain exists; not every pair has to be).
	for p: Node3D in points:
		var has_neighbour: bool = false
		for o: Node3D in points:
			if o == p:
				continue
			var d: float = p.global_position.distance_to(o.global_position)
			if d >= 18.0 and d <= 24.0:
				has_neighbour = true
		if not has_neighbour:
			fail("%s has no grapple neighbour 18-24 m away" % p.name)
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	var entry_eye: Vector3 = (scene.get_node("PlayerSpawn") as Node3D).global_position + Vector3(0.0, 1.7, 0.0)
	var seen_from_entry: bool = false
	var samples: Array[Vector3] = []
	for z: float in range(-18, 19, 3):
		for x: float in range(-18, 19, 3):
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
	if not seen_from_entry:
		fail("no grapple point is visible from the entry")
	# Two points let the player get behind a Brute that faces the piers: each sits on the far side
	# of the piers from the tunnel (south of z=-6.4), i.e. behind a Brute that stands north of them.
	var behind: int = 0
	for p: Node3D in points:
		if p.global_position.z > -6.0:
			behind += 1
	if behind < 2:
		fail("need 2+ grapple points that land the player behind a Brute facing the piers, got %d" % behind)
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
	for ledge_name: String in ["Ledge_NW", "Ledge_NE"]:
		var ledge: Dictionary = _box(scene, "Geometry/SatchelLedges/%s" % ledge_name)
		var ledge_pos: Vector3 = ledge["pos"]
		var ledge_size: Vector3 = ledge["size"]
		var top_y: float = ledge_pos.y + ledge_size.y * 0.5
		if top_y < 5.5 or top_y > 7.0:
			fail("%s top %.2f m should be 5.5-7 m" % [ledge_name, top_y])
		# Without the satchel a standing jump cannot reach it.
		if top_y <= Tune.data.player_jump_height_m + 1.0:
			fail("%s is reachable without a satchel" % ledge_name)
		var landed: bool = false
		var best_y: float = -99.0
		# Charge on the floor a little behind the player: the blast sends them up and toward the ledge.
		for start_dz: float in [1.6, 2.4, 3.2, 4.0]:
			player.global_position = Vector3(ledge_pos.x, 0.05, ledge_pos.z + ledge_size.z * 0.5 + start_dz)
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


func _living(enemies: Node) -> Array[Node]:
	var living: Array[Node] = []
	for e: Node in enemies.get_children():
		if not e.is_queued_for_deletion() and not bool(e.get("is_dead")):
			living.append(e)
	return living


func _ground(space: PhysicsDirectSpaceState3D, x: float, z: float) -> Vector3:
	# Highest solid surface under (x, z) below the containment lip.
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


## Box colliders of the baked arena (#791) recorded from the CSG nodes directly under `group`, as {name, pos, size}.
func _boxes(scene: Node3D, group: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for n: Node in scene.find_children("*", "CollisionShape3D", true, false):
		var cs := n as CollisionShape3D
		var src: String = String(cs.get_meta(&"csg_path", ""))
		if src.get_base_dir() == group and cs.shape is BoxShape3D:
			out.append({"name": src.get_file(), "pos": cs.global_position, "size": (cs.shape as BoxShape3D).size})
	return out


## The one box baked from the CSG node at `path`.
func _box(scene: Node3D, path: String) -> Dictionary:
	for b: Dictionary in _boxes(scene, path.get_base_dir()):
		if b["name"] == path.get_file():
			return b
	fail("no baked box for %s" % path)
	return {"name": path.get_file(), "pos": Vector3.ZERO, "size": Vector3.ZERO}
