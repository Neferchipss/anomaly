extends RefCounted
## #787: enemy types are prewarmed once per arena, and a wave spawns at most `arena_spawns_per_frame` enemies per frame.

const ARENA_SCRIPT := preload("res://levels/arena/arena.gd")
const WAVE_SCRIPT := preload("res://levels/arena/arena_wave.gd")
const SPAWN_SCRIPT := preload("res://levels/arena/arena_wave_spawn.gd")
const STANDIN_SCENE := preload("res://levels/arena/arena_standin_enemy.tscn")

var _failed: Array[String] = []
var _kills: int = 0
## Frames below are physics frames: the arena drains its spawn queue once per physics tick.
## Prewarm instances seen entering the tree, by scene key ("standin" or "typeb").
var _prewarmed: Dictionary = {}


func fail(msg: String) -> void:
	_failed.append(msg)


func test_tuning_default_is_two_per_frame() -> void:
	if Tune.data.arena_spawns_per_frame != 2:
		fail("arena_spawns_per_frame should default to 2, got %d" % Tune.data.arena_spawns_per_frame)


func test_seven_enemy_wave_spawns_two_per_frame_and_all_by_frame_4() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var rig: Dictionary = _build([[STANDIN_SCENE, 7]])
	var arena: Node = rig["arena"]
	var enemies: Node = rig["enemies"]
	tree.root.add_child(rig["root"])
	await tree.physics_frame
	arena.call("start_arena", null)
	var counts: Array[int] = [enemies.get_child_count()]
	if int(arena.call("get_alive_enemy_count")) != 7:
		fail("alive count must include queued enemies at once: expected 7, got %d" % int(arena.call("get_alive_enemy_count")))
	for i: int in range(4):
		await tree.physics_frame
		counts.append(enemies.get_child_count())
	for i: int in range(1, counts.size()):
		if counts[i] - counts[i - 1] > 2:
			fail("more than 2 enemies spawned in one frame: %s" % [counts])
	if counts[0] < 1 or counts[0] > 2:
		fail("the wave should start with its first batch (1-2), got %d" % counts[0])
	if counts[counts.size() - 1] != 7:
		fail("all 7 enemies should be in by frame 4: %s" % [counts])
	if int(arena.call("get_alive_enemy_count")) != 7:
		fail("alive count should stay 7 after the spawns, got %d" % int(arena.call("get_alive_enemy_count")))
	_cleanup(tree, rig)


func test_clear_fires_only_after_last_queued_enemy_dies() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var rig: Dictionary = _build([[STANDIN_SCENE, 7]])
	var arena: Node = rig["arena"]
	var enemies: Node = rig["enemies"]
	tree.root.add_child(rig["root"])
	await tree.physics_frame
	arena.call("start_arena", null)
	# Kill whatever is in on every frame while the queue is still filling: no clear until all 7 died.
	var killed: int = 0
	for i: int in range(12):
		for e: Node in enemies.get_children():
			if not e.is_queued_for_deletion():
				e.queue_free()
				killed += 1
		if killed < 7 and arena.call("is_cleared"):
			fail("arena cleared after only %d of 7 enemies died" % killed)
		await tree.physics_frame
	if killed != 7:
		fail("expected 7 enemies to spawn and die, got %d" % killed)
	if not arena.call("is_cleared"):
		fail("arena should clear after the last queued enemy died")
	_cleanup(tree, rig)


func test_prewarm_one_per_type_once_freed_and_not_counted() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var type_b := Node3D.new()
	type_b.name = "TypeB"
	var scene_b := PackedScene.new()
	scene_b.pack(type_b)
	type_b.free()
	var rig: Dictionary = _build([[STANDIN_SCENE, 3], [scene_b, 2], [STANDIN_SCENE, 1]], true)
	var arena: Node = rig["arena"]
	var enemies: Node = rig["enemies"]
	_prewarmed.clear()
	_kills = 0
	tree.node_added.connect(_on_node_added)
	Events.enemy_killed.connect(_on_killed)
	tree.root.add_child(rig["root"])
	for i: int in range(5):
		await tree.physics_frame
	if int(_prewarmed.get("standin", 0)) != 1 or int(_prewarmed.get("typeb", 0)) != 1:
		fail("prewarm should instantiate one of each type: %s" % [_prewarmed])
	if arena.get_node_or_null("PrewarmHolder") != null:
		fail("prewarm instances should be freed after 2 frames")
	if enemies.get_child_count() != 0 or int(arena.call("get_alive_enemy_count")) != 0:
		fail("prewarm instances must not count as enemies")
	if _kills != 0:
		fail("prewarm emitted enemy_killed")
	arena.call("start_arena", null)
	for i: int in range(6):
		await tree.physics_frame
	arena.call("reset_arena")
	for i: int in range(6):
		await tree.physics_frame
	if int(_prewarmed.get("standin", 0)) != 1 or int(_prewarmed.get("typeb", 0)) != 1:
		fail("restart must not prewarm again: %s" % [_prewarmed])
	tree.node_added.disconnect(_on_node_added)
	Events.enemy_killed.disconnect(_on_killed)
	_cleanup(tree, rig)


func _on_node_added(node: Node) -> void:
	var parent: Node = node.get_parent()
	if parent == null or parent.name != &"PrewarmHolder":
		return
	var key: String = "typeb" if node.name == &"TypeB" else "standin"
	_prewarmed[key] = int(_prewarmed.get(key, 0)) + 1


func _on_killed(_enemy: Node, _weak: bool) -> void:
	_kills += 1


## `specs` = [[PackedScene, count], ...]. Returns {root, arena, enemies}.
func _build(specs: Array, prewarm: bool = false) -> Dictionary:
	var root := Node3D.new()
	var arena: Node3D = ARENA_SCRIPT.new()
	arena.name = "Arena"
	arena.set("prewarm_in_headless", true) # headless would otherwise skip the spread and the prewarm
	arena.set("prewarm_enabled", prewarm) # tests that do not look at prewarm skip it
	var points := Node3D.new()
	points.name = "SpawnPoints"
	for i: int in range(2):
		var m := Marker3D.new()
		m.name = "S%d" % i
		m.position = Vector3(float(i) * 4.0, 0.0, 0.0)
		points.add_child(m)
	arena.add_child(points)
	var enemies := Node3D.new()
	enemies.name = "Enemies"
	arena.add_child(enemies)
	var wave: Resource = WAVE_SCRIPT.new()
	var spawns: Array[SPAWN_SCRIPT] = []
	for spec: Array in specs:
		var sp: Resource = SPAWN_SCRIPT.new()
		sp.set("enemy_scene", spec[0])
		sp.set("count", int(spec[1]))
		spawns.append(sp)
	wave.set("spawns", spawns)
	var typed_waves: Array[WAVE_SCRIPT] = [wave]
	arena.set("waves", typed_waves)
	root.add_child(arena)
	return {"root": root, "arena": arena, "enemies": enemies}


func _cleanup(tree: SceneTree, rig: Dictionary) -> void:
	var root: Node = rig["root"]
	if is_instance_valid(root):
		tree.root.remove_child(root)
		root.free()
