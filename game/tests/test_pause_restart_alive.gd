extends RefCounted
## #1212: Pause > RESTART ARENA while alive uses the respawn path; RESTART LEVEL re-opens the tree.

const PAUSE_MENU := preload("res://ui/pause/pause_menu.tscn")
const M2_SCENE_PATH := "res://levels/m2/m2_arena.tscn"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _ticks(tree: SceneTree, count: int) -> void:
	for i: int in range(count):
		await tree.physics_frame


func test_restart_arena_while_alive_resets_to_entry() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	tree.paused = false
	var scene: Node3D = (load(M2_SCENE_PATH) as PackedScene).instantiate() as Node3D
	tree.root.add_child(scene)
	await _ticks(tree, 4)
	var arena: Node3D = scene.get_node("Arena")
	var player: Node3D = scene.get_node("Player")
	player.global_position = Vector3(0.0, 0.05, 14.5)
	await _ticks(tree, 4)
	if not arena.call("is_active"):
		fail("arena did not start")
	var entry_pos: Vector3 = player.global_position
	var entry_health: float = float(player.get_node("Health").health)
	var container: Node = scene.get_node("Arena/Enemies")
	var old_ids: Array[int] = []
	for e: Node in container.get_children():
		if not e.is_queued_for_deletion():
			old_ids.append(e.get_instance_id())
	for i: int in range(mini(4, old_ids.size())):
		var e: Node = instance_from_id(old_ids[i])
		Events.hit_landed.emit(e, Vector3.ZERO, Vector3.UP, Tune.data.arena_standin_enemy_health, false, false)
	await _ticks(tree, 4)
	if int(arena.call("get_current_wave")) != 2:
		fail("setup: expected wave 2")
	player.call(&"apply_damage", 20.0, null)
	player.global_position = entry_pos + Vector3(3.0, 0.0, 0.0)

	var menu: Node = PAUSE_MENU.instantiate()
	tree.root.add_child(menu)
	await tree.process_frame
	menu.call("restart_arena")
	await _ticks(tree, 4)

	if int(arena.call("get_current_wave")) != 1:
		fail("wave must return to 1, got %d" % int(arena.call("get_current_wave")))
	if player.global_position.distance_to(entry_pos) > 0.5:
		fail("player must be back at the arena entry, at %s" % str(player.global_position))
	if not is_equal_approx(float(player.get_node("Health").health), entry_health):
		fail("health must be the entry health %s, got %s" % [entry_health, player.get_node("Health").health])
	var fresh: int = 0
	for e: Node in container.get_children():
		if e.is_queued_for_deletion():
			continue
		fresh += 1
		if old_ids.has(e.get_instance_id()):
			fail("stale enemy survived the restart")
	if fresh != 5:
		fail("expected 5 fresh wave 1 enemies, got %d" % fresh)
	menu.get_parent().remove_child(menu)
	menu.free()
	scene.get_parent().remove_child(scene)
	scene.free()


func test_restart_level_reopens_skills() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	tree.paused = false
	var menu: Node = PAUSE_MENU.instantiate()
	menu.allow_scene_change = false
	tree.root.add_child(menu)
	await tree.process_frame
	var was_open: bool = Skills.is_open()
	Skills.set(&"_open", false)
	menu.call("restart_scene")
	if not Skills.is_open():
		fail("Skills must be open after RESTART LEVEL")
	Skills.set(&"_open", was_open)
	menu.get_parent().remove_child(menu)
	menu.free()
