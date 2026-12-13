extends RefCounted
## Level 1 arenas (Dry Cistern, Windmill Basin) use the modelled BlastShutter doors and SpawnChute
## spawn points, and a wave start plays the clang/dust tell before any Claw is in the tree (#1085).

const SCENES: Array[String] = [
	"res://levels/level1/l1_a1_dry_cistern.tscn",
	"res://levels/level1/l1_a2_windmill_basin.tscn",
]
const WAVES: Array[String] = [
	"res://levels/level1/l1_a1_wave_1.tres",
	"res://levels/level1/l1_a1_wave_2.tres",
	"res://levels/level1/l1_a2_wave_1.tres",
	"res://levels/level1/l1_a2_wave_2.tres",
	"res://levels/level1/l1_a2_wave_3.tres",
]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_doors_are_blast_shutters_and_spawns_are_chutes() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for path: String in SCENES:
		var scene: Node3D = await _load(tree, path)
		if scene == null:
			continue
		var doors: Node = scene.get_node_or_null("Arena/Doors")
		var points: Node = scene.get_node_or_null("Arena/SpawnPoints")
		if doors == null or points == null:
			fail("%s: missing Arena/Doors or Arena/SpawnPoints" % path)
		else:
			if doors.get_child_count() < 2:
				fail("%s: expected entrance and exit doors" % path)
			for d: Node in doors.get_children():
				if not (d is BlastShutter):
					fail("%s: door %s is not a BlastShutter" % [path, d.name])
			for p: Node in points.get_children():
				if not (p is SpawnChute):
					fail("%s: spawn point %s is not a SpawnChute" % [path, p.name])
		if path.contains("windmill") and not (scene.get_node_or_null("NorthBreachShutter") is BlastShutter):
			fail("NorthBreachShutter is not a BlastShutter")
		_cleanup(tree, scene)
	for wpath: String in WAVES:
		var wave: Resource = load(wpath)
		var scene_path: String = SCENES[0] if wpath.contains("_a1_") else SCENES[1]
		var scene: Node3D = await _load(tree, scene_path)
		if wave == null or scene == null:
			fail("cannot load %s" % wpath)
			continue
		for entry: Resource in wave.get("spawns"):
			for n: StringName in entry.get("spawn_marker_names"):
				var node: Node = scene.get_node_or_null("Arena/SpawnPoints/%s" % n)
				if not (node is SpawnChute):
					fail("%s: marker %s does not resolve to a SpawnChute" % [wpath, n])
		_cleanup(tree, scene)
	_assert_ok()


func test_wave_start_plays_one_clang_per_chute_before_enemy_exists() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for path: String in SCENES:
		var scene: Node3D = await _load(tree, path)
		if scene == null:
			continue
		var arena: Arena = scene.get_node("Arena") as Arena
		var player: Node = scene.get_node_or_null("Player")
		if player != null:
			player.queue_free()
		arena.start_arena(null)
		for _i: int in 6:
			await tree.physics_frame
		var enemies: Node = scene.get_node("Arena/Enemies")
		if enemies.get_child_count() != 0:
			fail("%s: enemy in the tree during the chute tell" % path)
		var ticking: int = 0
		for c: Node in scene.get_node("Arena/SpawnPoints").get_children():
			var chute: SpawnChute = c as SpawnChute
			var n: int = chute.get_clang_play_count()
			if n > 1:
				fail("%s: chute %s clanged %d times" % [path, c.name, n])
			ticking += n
		if ticking == 0:
			fail("%s: no chute clanged at wave start" % path)
		var guard: int = 0
		while arena.get_pending_spawn_count() > 0 and guard < 400:
			guard += 1
			await tree.physics_frame
		if enemies.get_child_count() == 0:
			fail("%s: no Claw arrived after the tell" % path)
		_cleanup(tree, scene)
	_assert_ok()


## A chute stands in front of its wall: nothing solid inside the casing, the mouth or just ahead of it,
## and there is floor under the mouth, so a Claw never spawns half inside geometry.
func test_chutes_stand_clear_of_level_geometry() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	# [size, centre] in chute space; the mouth faces -Z. The casing box is shrunk so flush contact passes.
	var boxes: Dictionary = {
		"casing": [Vector3(2.4, 2.5, 1.55), Vector3(0.0, 1.45, 0.88)],
		"mouth": [Vector3(0.9, 1.6, 0.9), Vector3(0.0, 1.0, 0.0)],
		"front": [Vector3(1.9, 1.6, 0.6), Vector3(0.0, 1.0, -0.8)],
	}
	for path: String in SCENES:
		var scene: Node3D = await _load(tree, path)
		if scene == null:
			continue
		var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
		for chute: Node3D in scene.get_node("Arena/SpawnPoints").get_children():
			var own: Array[RID] = [(chute.get_node("Casing") as StaticBody3D).get_rid()]
			for key: String in boxes:
				var shape := BoxShape3D.new()
				shape.size = boxes[key][0]
				var query := PhysicsShapeQueryParameters3D.new()
				query.shape = shape
				query.transform = chute.global_transform * Transform3D(Basis(), boxes[key][1])
				query.exclude = own
				query.collision_mask = 1
				var hits: Array[String] = []
				for hit: Dictionary in space.intersect_shape(query, 8):
					hits.append(str(scene.get_path_to(hit["collider"])))
				if not hits.is_empty():
					fail("%s: chute %s %s is inside %s" % [path.get_file(), chute.name, key, hits])
			var down := PhysicsRayQueryParameters3D.create(
				chute.global_position + Vector3(0.0, 0.3, 0.0), chute.global_position + Vector3(0.0, -0.5, 0.0), 1)
			down.exclude = own
			if space.intersect_ray(down).is_empty():
				fail("%s: chute %s has no floor under its mouth" % [path.get_file(), chute.name])
		_cleanup(tree, scene)
	_assert_ok()


func _assert_ok() -> void:
	assert(_failed.is_empty(), "\n".join(_failed))


func _load(tree: SceneTree, path: String) -> Node3D:
	var packed: PackedScene = load(path) as PackedScene
	if packed == null:
		fail("cannot load %s" % path)
		return null
	var inst: Node3D = packed.instantiate() as Node3D
	tree.root.add_child(inst)
	for _i: int in 4:
		await tree.physics_frame
	return inst


func _cleanup(tree: SceneTree, node: Node) -> void:
	if node.get_parent() == tree.root:
		tree.root.remove_child(node)
	node.free()
