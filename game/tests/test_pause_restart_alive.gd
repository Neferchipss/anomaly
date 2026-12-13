extends RefCounted
## #1212: Pause > RESTART ARENA while alive uses the respawn path; RESTART LEVEL re-opens the tree.

const PAUSE_MENU := preload("res://ui/pause/pause_menu.tscn")
const M2_SCENE_PATH := "res://levels/m2/m2_arena.tscn"
const LimitScript := preload("res://player/skills/satchel_refund_limit.gd")
const AttackScript := preload("res://combat/parryable_attack.gd")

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
	var spawn_pos: Vector3 = (scene.get_node("Arena/CheckpointSpawn") as Node3D).global_position
	if player.global_position.distance_to(spawn_pos) > 0.5:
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


## #1544: nothing of the old attempt is carried into the new one.
func test_restart_arena_while_alive_leaves_nothing_of_the_old_attempt() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	tree.paused = false
	var saved_delay: float = Tune.data.rage_drain_delay_s
	# 40 is under the drain floor and would drain on its own after 6 s; only an old Rage may change it here
	Tune.data.rage_drain_delay_s = 60.0
	var scene: Node3D = (load(M2_SCENE_PATH) as PackedScene).instantiate() as Node3D
	tree.root.add_child(scene)
	await _ticks(tree, 4)
	var player: Node3D = scene.get_node("Player")
	var rage: Node = player.get_node("Rage")
	var satchel: Node = player.get_node("Abilities/Satchel")
	var grapple: Node = player.get_node("Abilities/Grapple")
	player.get_node("ToolUnlocks").call(&"unlock", &"satchel")
	rage.call(&"restore", 40.0)
	player.global_position = Vector3(0.0, 0.05, 14.5)
	await _ticks(tree, 4)
	if not scene.get_node("Arena").call("is_active"):
		fail("arena did not start")

	rage.call(&"restore", Tune.data.rage_max)
	if not rage.call(&"try_activate"):
		fail("setup: Rage did not activate")
	satchel.call(&"set_satchel_count", 2)
	if not satchel.call(&"throw_charge"):
		fail("setup: satchel was not thrown")
	var drops: Array[Node] = [
		player.get_node("HealthDrops"), player.get_node("AmmoDrops"), player.get_node("SatchelDrops")]
	drops[0].call(&"_drop", player.global_position + Vector3(4.0, 1.0, 0.0))
	drops[1].call(&"_drop_ammo", player.global_position + Vector3(-4.0, 1.0, 0.0), &"rifle", false)
	drops[2].call(&"_drop_satchel", player.global_position + Vector3(0.0, 1.0, -4.0))
	for holder: Node in drops:
		if holder.get_child_count() != 1:
			fail("setup: %s left no drop on the floor" % holder.name)
	LimitScript.try_claim()
	var hook := Node3D.new()
	scene.add_child(hook)
	hook.global_position = player.global_position + Vector3(0.0, 8.0, -10.0)
	grapple.call(&"_start_pull", hook)

	var menu: Node = PAUSE_MENU.instantiate()
	tree.root.add_child(menu)
	await tree.process_frame
	menu.call("restart_arena")
	await _ticks(tree, 4)

	if rage.get(&"is_active"):
		fail("Rage is still active after the restart")
	if not is_equal_approx(float(rage.get(&"meter")), 40.0):
		fail("Rage must be the entry value 40, got %s" % rage.get(&"meter"))
	rage.call(&"step", 9.0)
	if not is_equal_approx(float(rage.get(&"meter")), 40.0):
		fail("Rage must still be 40 after 9 s, got %s" % rage.get(&"meter"))
	if satchel.call(&"has_live_charge"):
		fail("the thrown satchel is still out")
	for holder: Node in drops:
		for drop: Node in holder.get_children():
			if not drop.is_queued_for_deletion():
				fail("a drop from the old attempt is still on the floor (%s)" % holder.name)
	if grapple.call(&"is_pulling"):
		fail("the grapple is still pulling")
	if not LimitScript.try_claim():
		fail("the satchel drop cooldown survived the restart")

	LimitScript.reset()
	Tune.data.rage_drain_delay_s = saved_delay
	menu.get_parent().remove_child(menu)
	menu.free()
	scene.get_parent().remove_child(scene)
	scene.free()


## #1544: Return Charge and the parry drop share one limit, counted in game time.
func test_refund_and_parry_drop_share_one_limit_that_pause_does_not_run_down() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	tree.paused = false
	LimitScript.reset()
	var scene: Node3D = (load(M2_SCENE_PATH) as PackedScene).instantiate() as Node3D
	tree.root.add_child(scene)
	await _ticks(tree, 4)
	var player: Node3D = scene.get_node("Player")
	var satchel: Node = player.get_node("Abilities/Satchel")
	var drops: Node = player.get_node("SatchelDrops")
	var saved_owned: Dictionary = (Skills.get(&"_owned") as Dictionary).duplicate()
	Skills.set(&"_owned", {&"return_charge": true})
	satchel.call(&"set_satchel_count", 0)
	var enemy := Node3D.new()
	enemy.set_meta(AttackScript.PARRY_STAGGER_META, true)
	scene.add_child(enemy)
	enemy.global_position = player.global_position + Vector3(0.0, 1.0, -4.0)
	player.set(&"_cause", &"blast")
	Events.enemy_killed.emit(enemy, true)
	await _ticks(tree, 2)
	var given: int = int(satchel.call(&"get_satchel_count")) + drops.get_child_count()
	if given != 1:
		fail("one kill inside the limit must give one satchel, got %d" % given)

	var saved_limit: float = Tune.data.skill_return_charge_limit_s
	Tune.data.skill_return_charge_limit_s = 0.5
	LimitScript.reset()
	LimitScript.try_claim()
	tree.paused = true
	await tree.create_timer(1.0, true, false, true).timeout
	tree.paused = false
	if LimitScript.try_claim():
		fail("pausing ran the shared limit down")
	await _ticks(tree, 45)
	if not LimitScript.try_claim():
		fail("the limit must run out in game time")

	Tune.data.skill_return_charge_limit_s = saved_limit
	LimitScript.reset()
	Skills.set(&"_owned", saved_owned)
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
