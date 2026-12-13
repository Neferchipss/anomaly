extends RefCounted
## Arena navigation (#800): every combat arena has a baked navmesh, and every ground enemy spawn point has a
## walkable way to the player spawn that goes around cover instead of through it, at most twice the straight line.
## "Player spawn" on the floor is `Arena/CheckpointSpawn`: `PlayerSpawn` itself sits on a one-way drop-in ledge no
## ground enemy can climb. The boss stage has no Arena node and its `PlayerSpawn` is on the walkable gallery.

const ARENAS: Array[String] = [
	"res://levels/level1/l1_a1_dry_cistern.tscn",
	"res://levels/level1/l1_a2_windmill_basin.tscn",
	"res://levels/level2/l2_a1_crusher_pit.tscn",
	"res://levels/level2/l2_a2_hanging_derrick.tscn",
	"res://levels/level3/l3_a1_slanted_bazaar.tscn",
	"res://levels/level3/l3_a2_overpass_plaza.tscn",
	"res://levels/level4/l4_a2_killing_yard.tscn",
	"res://levels/level5/l5_boss_heart.tscn",
]
const MAX_DETOUR := 2.0
## How far the end of a path may stay from the player spawn, measured flat.
const END_SLACK_M := 1.0
const COVER_PROBE_HEIGHT_M := 0.9
const SYNC_FRAMES := 8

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


## Returns how many spawns had cover between them and the player spawn.
func _check_arena(label: String, arena: Node3D) -> int:
	var region: NavigationRegion3D = arena.get_node_or_null(^"NavRegion") as NavigationRegion3D
	if region == null or region.navigation_mesh == null or region.navigation_mesh.get_polygon_count() == 0:
		fail("%s has no NavigationRegion3D with a baked navmesh" % label)
		return 0
	var map: RID = arena.get_world_3d().navigation_map
	var goal: Node3D = arena.get_node_or_null(^"Arena/CheckpointSpawn") as Node3D
	if goal == null:
		goal = arena.get_node(^"PlayerSpawn") as Node3D
	var target: Vector3 = goal.global_position
	var spawns: Array[Node3D] = _ground_spawns(arena)
	if spawns.size() < 4:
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
