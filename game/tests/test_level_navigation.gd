extends RefCounted
## Arena navigation (#800): every combat arena has a baked navmesh, and every ground enemy spawn point has a
## walkable way to the player spawn that goes around cover instead of through it, at most twice the straight line.
## "Player spawn" on the floor is `Arena/CheckpointSpawn`: `PlayerSpawn` itself sits on a one-way drop-in ledge no
## ground enemy can climb (`FLOOR_GOALS` in the bake overrides it where it is off the floor). The boss stage has no Arena node and its `PlayerSpawn` is on the walkable gallery.

const Bake := preload("res://levels/nav/bake_navmesh.gd")
const ARENAS: Array[String] = [
	"res://levels/level1/l1_onboarding.tscn",
	"res://levels/level1/l1_a1_dry_cistern.tscn",
	"res://levels/level1/l1_a2_windmill_basin.tscn",
	"res://levels/level2/l2_a1_crusher_pit.tscn",
	"res://levels/level2/l2_a2_hanging_derrick.tscn",
	"res://levels/level3/l3_a1_slanted_bazaar.tscn",
	"res://levels/level3/l3_a2_overpass_plaza.tscn",
	"res://levels/level4/l4_a1_checkpoint_rampart.tscn",
	"res://levels/level4/l4_a2_killing_yard.tscn",
	"res://levels/level5/l5_a1_furnace_foundry.tscn",
	"res://levels/level5/l5_boss_heart.tscn",
]
## Each assembled level is one World3D, so one navigation map: a scene without its own navmesh would path on its
## neighbour's and walk its enemies into a wall.
const LEVELS: Array[String] = [
	"res://levels/level1/level_1.tscn",
	"res://levels/level2/level_2.tscn",
	"res://levels/level3/level_3.tscn",
	"res://levels/level4/level_4.tscn",
	"res://levels/level5/level_5.tscn",
]
## Arenas left without a navmesh on purpose: their enemies keep walking straight at the player.
## None today: the Hanging Derrick got its navmesh after the 2026-12-13 playtest (enemies jammed behind its ramps).
const NO_NAVMESH: Dictionary = {}
const CLAW := preload("res://enemies/jackal_claw/jackal_claw.tscn")
const MAX_DETOUR := 2.0
## How far the end of a path may stay from the player spawn, measured flat.
const END_SLACK_M := 1.0
const COVER_PROBE_HEIGHT_M := 0.9
const SYNC_FRAMES := 40

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_every_arena_spawn_has_a_path_around_cover_to_the_player_spawn() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var covered_paths: int = 0
	for scene_path: String in ARENAS:
		var arena: Node3D = (load(scene_path) as PackedScene).instantiate() as Node3D
		tree.root.add_child(arena)
		for i: int in SYNC_FRAMES:
			await tree.physics_frame
		covered_paths += _check_arena(scene_path.get_file().get_basename(), arena)
		arena.queue_free()
		for i: int in 2:
			await tree.physics_frame
	if covered_paths < ARENAS.size():
		fail("only %d spawn points have cover between them and the player spawn; the probe is broken" % covered_paths)


func test_every_fighting_part_of_an_assembled_level_paths_within_itself() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	for level_path: String in LEVELS:
		var level: Node3D = (load(level_path) as PackedScene).instantiate() as Node3D
		tree.root.add_child(level)
		for i: int in SYNC_FRAMES:
			await tree.physics_frame
		var checked: int = 0
		for part: Node in level.get_children():
			if part.get_node_or_null(^"Arena") == null and part.get_node_or_null(^"SpawnChutes") == null \
					and part.get_node_or_null(^"ClawSpots") == null:
				continue
			checked += 1
			var label: String = "%s/%s" % [level_path.get_file().get_basename(), part.name]
			await _stand_player_in(level, part as Node3D)
			if NO_NAVMESH.has(part.scene_file_path.get_file().get_basename()):
				await _check_walks_straight(label, part as Node3D)
				continue
			var map: RID = (part as Node3D).get_world_3d().navigation_map
			var regions: int = NavigationServer3D.map_get_regions(map).size()
			if regions != 1:
				fail("%s: the map should hold this arena's navmesh only, not %d" % [label, regions])
			_check_arena(label, part as Node3D)
		if checked == 0:
			fail("%s: found no fighting part; the probe is broken" % level_path.get_file())
		level.queue_free()
		for i: int in 2:
			await tree.physics_frame


## Moves the level's player to the arena's floor, frozen so it neither falls nor starts the waves.
func _stand_player_in(level: Node3D, arena: Node3D) -> void:
	var player: Node3D = level.get_node(^"Player") as Node3D
	player.process_mode = Node.PROCESS_MODE_DISABLED
	player.global_position = _floor_target(arena)
	for i: int in SYNC_FRAMES:
		await (Engine.get_main_loop() as SceneTree).physics_frame


## A Claw at each spawn point must head straight for the player, not for a neighbour's navmesh.
func _check_walks_straight(label: String, arena: Node3D) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var target: Vector3 = _floor_target(arena)
	var spawns: Array[Node3D] = _ground_spawns(arena)
	if spawns.size() < 3:
		fail("%s: found only %d ground spawn points" % [label, spawns.size()])
	for spawn: Node3D in spawns:
		var claw: Node3D = CLAW.instantiate() as Node3D
		arena.add_child(claw)
		claw.set_physics_process(false)
		claw.global_position = spawn.global_position
		await tree.physics_frame
		var waypoint: Vector3 = claw.call(&"_resolve_navigation_waypoint", target, 0.016)
		if waypoint.distance_to(target) > 0.01:
			fail("%s/%s: walks toward %s instead of straight to the player at %s" % [label, spawn.name, waypoint, target])
		claw.queue_free()


func _floor_target(arena: Node3D) -> Vector3:
	var piece_name: String = arena.scene_file_path.get_file().get_basename()
	if Bake.FLOOR_GOALS.has(piece_name):
		return arena.to_global(Bake.FLOOR_GOALS[piece_name])
	var goal: Node3D = arena.get_node_or_null(^"Arena/CheckpointSpawn") as Node3D
	if goal == null:
		goal = arena.get_node_or_null(^"PlayerSpawn") as Node3D
	return goal.global_position if goal != null else _standalone_player_spawn(arena)


## Returns how many spawns had cover between them and the player spawn.
func _check_arena(label: String, arena: Node3D) -> int:
	var region: NavigationRegion3D = arena.get_node_or_null(^"NavRegion") as NavigationRegion3D
	if region == null or region.navigation_mesh == null or region.navigation_mesh.get_polygon_count() == 0:
		fail("%s has no NavigationRegion3D with a baked navmesh" % label)
		return 0
	var map: RID = arena.get_world_3d().navigation_map
	var target: Vector3 = _floor_target(arena)
	var spawns: Array[Node3D] = _ground_spawns(arena)
	if spawns.size() < 3:
		fail("%s: found only %d ground spawn points" % [label, spawns.size()])
	var covered: int = 0
	for spawn: Node3D in spawns:
		var from: Vector3 = spawn.global_position
		var path: PackedVector3Array = NavigationServer3D.map_get_path(map, from, target, true)
		if path.size() < 2:
			fail("%s/%s: no path" % [label, spawn.name])
			continue
		var end: Vector3 = path[path.size() - 1]
		var gap: float = Vector2(end.x - target.x, end.z - target.z).length()
		if gap > END_SLACK_M or absf(end.y - target.y) > 1.2:
			fail("%s/%s %s: path stops %.1f m short of the player spawn %s at %s" % [label, spawn.name, from, gap, target, end])
			continue
		var length: float = 0.0
		for i: int in path.size() - 1:
			length += path[i].distance_to(path[i + 1])
		var straight: float = from.distance_to(target)
		if length > straight * MAX_DETOUR:
			fail("%s/%s: path %.1f m is more than %.1fx the straight %.1f m" % [label, spawn.name, length, MAX_DETOUR, straight])
		if _cover_between(arena, from, target):
			covered += 1
			if path.size() < 3:
				fail("%s/%s: cover is in the way but the path is a straight line" % [label, spawn.name])
	return covered


## Level 5 strips the boss hall's own `PlayerSpawn`; take the spot from the piece scene.
func _standalone_player_spawn(arena: Node3D) -> Vector3:
	var piece: Node3D = (load(arena.scene_file_path) as PackedScene).instantiate() as Node3D
	var local: Vector3 = (piece.get_node(^"PlayerSpawn") as Node3D).position
	piece.free()
	return arena.to_global(local)


func _cover_between(arena: Node3D, from: Vector3, to: Vector3) -> bool:
	var up: Vector3 = Vector3.UP * COVER_PROBE_HEIGHT_M
	var query := PhysicsRayQueryParameters3D.create(from + up, to + up, 1)
	return not arena.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## Spawn markers that a wave uses for anything but a flying Scrap Kite; the boss stage has chutes instead.
func _ground_spawns(arena: Node3D) -> Array[Node3D]:
	var spawns: Array[Node3D] = []
	var chutes: Node = arena.get_node_or_null(^"SpawnChutes")
	if chutes != null:
		for child: Node in chutes.get_children():
			spawns.append(child as Node3D)
		return spawns
	var claw_spots: Node = arena.get_node_or_null(^"ClawSpots")
	if claw_spots != null:
		for child: Node in claw_spots.get_children():
			spawns.append(child as Node3D)
		return spawns
	var controller: Node = arena.get_node(^"Arena")
	for wave: Resource in controller.get("waves"):
		for entry: Resource in wave.get("spawns"):
			if (entry.get("enemy_scene") as PackedScene).resource_path.contains("kite"):
				continue
			for marker_name: StringName in entry.get("spawn_marker_names"):
				var marker: Node3D = controller.get_node_or_null("SpawnPoints/%s" % marker_name) as Node3D
				if marker == null:
					marker = controller.find_child(String(marker_name), true, false) as Node3D
				if marker != null and not spawns.has(marker):
					spawns.append(marker)
	return spawns
