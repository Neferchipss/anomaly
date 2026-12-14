extends RefCounted

const M2_SCENE_PATH := "res://levels/m2/m2_arena.tscn"
const DEMO_SCENE_PATH := "res://levels/test/arena_demo.tscn"
const HEALTH_SMALL_PATH := "res://pickups/health_small.tscn"
const PROJECTILE_SCRIPT := preload("res://combat/parryable_projectile.gd")
const ATTACK_SCRIPT := preload("res://combat/parryable_attack.gd")

var _failed: Array[String] = []
var _started_events: Array[StringName] = []
var _cleared_events: Array[StringName] = []
var _wave_events: Array = [] # [[arena_id, wave]]
var _respawned_count: int = 0


func fail(msg: String) -> void:
	_failed.append(msg)


func test_respawn_during_running_arena_resets_waves_enemies_projectiles_doors_and_pickups() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	_connect_events()
	var scene: Node3D = await _load_scene(tree, M2_SCENE_PATH)
	if scene == null:
		fail("failed to load %s" % M2_SCENE_PATH)
		_disconnect_events()
		return

	# Add a mock death_screen node (contract `restart`) so `Events.restart_requested` triggers immediate respawn.
	var death_screen := Node.new()
	death_screen.name = "MockDeathScreen"
	death_screen.add_to_group(&"death_screen")
	scene.add_child(death_screen)

	var arena: Node3D = scene.get_node("Arena")
	var entrance: Node3D = scene.get_node("Arena/Doors/EntranceDoor")
	var exit_door: Node3D = scene.get_node("Arena/Doors/ExitDoor")
	var enemies_container: Node = scene.get_node("Arena/Enemies")
	var pickup_spots: Node = scene.get_node("PickupSpots")
	var player: Node3D = scene.get_node("Player")

	var reset_count: Array[int] = [0]
	arena.connect(&"arena_reset", func() -> void: reset_count[0] += 1)

	# Collect one pickup BEFORE arena entry so we verify pre-entry collected pickups stay gone on reset.
	var pre_entry_pickup: Node3D = pickup_spots.get_node("HealthSmall_EastUnderbay") as Node3D
	player.call(&"apply_damage", 25.0, null)
	player.global_position = pre_entry_pickup.global_position
	await _ticks(tree, 5)
	if is_instance_valid(pre_entry_pickup):
		fail("pre-entry health pickup was not collected before arena start")

	# Move player into TriggerVolume to start the arena (Wave 1).
	player.global_position = Vector3(0.0, 0.05, 14.5)
	await _ticks(tree, 4)

	if not arena.call("is_active") or int(arena.call("get_current_wave")) != 1:
		fail("arena failed to start Wave 1 on entry")
		_cleanup_node(tree, scene)
		_disconnect_events()
		return

	# Advance to Wave 2 by killing 4 of 5 Wave 1 placeholders (1 Wave 1 straggler + 6 Wave 2 enemies = 7 alive).
	var w1_initial: Array[Node] = _living_children(enemies_container)
	for i: int in range(mini(4, w1_initial.size())):
		Events.hit_landed.emit(w1_initial[i], Vector3.ZERO, Vector3.UP, Tune.data.arena_standin_enemy_health, false, false)
	await _ticks(tree, 4)

	if int(arena.call("get_current_wave")) != 2:
		fail("expected Wave 2 before dying, got wave %d" % int(arena.call("get_current_wave")))

	var pre_reset_enemies: Array[Node] = _living_children(enemies_container)
	var pre_reset_enemy_ids: Array[int] = []
	for e: Node in pre_reset_enemies:
		pre_reset_enemy_ids.append(e.get_instance_id())
	if pre_reset_enemies.size() != 7:
		fail("expected 7 living enemies in Wave 2 (1 straggler + 6 new), got %d" % pre_reset_enemies.size())

	# Fire a live ParryableProjectile from an enemy so it is in group `&"enemy_projectile"`.
	var shooter: Node3D = pre_reset_enemies[0] as Node3D
	var proj := _spawn_enemy_projectile(scene, shooter, player)
	await _ticks(tree, 2)
	if tree.get_nodes_in_group(&"enemy_projectile").is_empty():
		fail("test setup failed: no enemy_projectile in tree before death")

	# Collect an arena-entry health pickup mid-fight, and spawn an extra mid-fight dropped pickup.
	var mid_fight_pickup: Node3D = pickup_spots.get_node("HealthSmall_WestBay") as Node3D
	var mid_fight_pos: Vector3 = mid_fight_pickup.global_position
	player.call(&"apply_damage", 30.0, null)
	player.global_position = mid_fight_pos
	await _ticks(tree, 5)
	if is_instance_valid(mid_fight_pickup):
		fail("mid-fight HealthSmall_WestBay was not collected")

	var dropped_pickup: Node3D = (load(HEALTH_SMALL_PATH) as PackedScene).instantiate() as Node3D
	dropped_pickup.name = "MidFightDrop"
	dropped_pickup.position = Vector3(2.0, 0.0, -4.0)
	pickup_spots.add_child(dropped_pickup)

	# Simulate a door having been opened mid-fight to prove reset restores doors to locked arena-entry state.
	exit_door.call("unlock", true)
	await _ticks(tree, 2)
	if exit_door.call("is_locked"):
		fail("test setup failed: ExitDoor did not unlock")

	# Kill the player and request restart (contract `restart` -> `Events.player_respawned`).
	player.call(&"apply_damage", 500.0, null)
	await _ticks(tree, 2)
	Events.restart_requested.emit()
	await _ticks(tree, 4)

	if _respawned_count != 1:
		fail("expected 1 player_respawned event, got %d" % _respawned_count)
	if reset_count[0] != 1:
		fail("expected 1 arena_reset signal, got %d" % reset_count[0])
	if not _cleared_events.is_empty():
		fail("arena_cleared fired unexpectedly during reset: %s" % [_cleared_events])
	if not arena.call("is_active") or arena.call("is_cleared"):
		fail("arena should remain active (not cleared) after reset")
	if int(arena.call("get_current_wave")) != 1:
		fail("expected wave reset to 1, got %d" % int(arena.call("get_current_wave")))
	if _wave_events != [[&"m2_arena", 1], [&"m2_arena", 2], [&"m2_arena", 1]]:
		fail("unexpected wave_started sequence after reset: %s" % [_wave_events])

	# Living enemies from the previous attempt must be gone; fresh Wave 1 (5 enemies) must be active.
	var post_reset_enemies: Array[Node] = _living_children(enemies_container)
	if post_reset_enemies.size() != 5:
		fail("expected 5 fresh Wave 1 enemies after reset, got %d" % post_reset_enemies.size())
	for e: Node in post_reset_enemies:
		if pre_reset_enemy_ids.has(e.get_instance_id()):
			fail("stale pre-reset enemy survived arena reset")
	if int(arena.call("get_alive_enemy_count")) != 5:
		fail("arena tracked enemy count expected 5, got %d" % int(arena.call("get_alive_enemy_count")))

	# Enemy projectiles must be removed.
	if is_instance_valid(proj) and proj.is_inside_tree():
		fail("enemy projectile was not removed from tree on reset")
	if not tree.get_nodes_in_group(&"enemy_projectile").is_empty():
		fail("leftover nodes in enemy_projectile group after reset: %d" % tree.get_nodes_in_group(&"enemy_projectile").size())

	# Doors must be back in their locked arena-entry state and physically blocking passage.
	if not entrance.call("is_locked") or not exit_door.call("is_locked"):
		fail("expected both doors locked after reset")
	if not entrance.call("is_fully_closed") or not exit_door.call("is_fully_closed"):
		fail("expected both doors fully closed immediately after reset")
	if not _ray_hits_door(scene, Vector3(0.0, 1.2, 22.0), Vector3(0.0, 1.2, 18.0), entrance):
		fail("EntranceDoor did not physically block raycast after reset")
	if not _ray_hits_door(scene, Vector3(0.0, 1.2, -18.0), Vector3(0.0, 1.2, -22.0), exit_door):
		fail("ExitDoor did not physically block raycast after reset")

	# Pickups must match their arena-entry state:
	# - HealthSmall_WestBay (collected mid-fight) restored at its original position
	# - HealthSmall_EastUnderbay (collected before arena entry) still absent
	# - MidFightDrop (spawned mid-fight) removed
	# - Uncollected arena-entry pickups still present
	var restored_west: Node3D = pickup_spots.get_node_or_null("HealthSmall_WestBay") as Node3D
	if restored_west == null or restored_west.is_queued_for_deletion():
		var names: Array[String] = []
		for ch: Node in pickup_spots.get_children():
			names.append(String(ch.name))
		fail("mid-fight collected pickup HealthSmall_WestBay was not restored on reset (children=%s, player_hp=%s)" % [
			str(names), str(player.get_node("Health").get("health"))])
	elif restored_west.global_position.distance_to(mid_fight_pos) > 0.05:
		fail("restored pickup moved from %s to %s" % [str(mid_fight_pos), str(restored_west.global_position)])
	var hp_after_respawn: float = float(player.get_node("Health").get("health"))
	if not is_equal_approx(hp_after_respawn, 90.0):
		fail("expected player health restored to arena-entry 90.0 (not silently healed by respawned pickup), got %.1f" % hp_after_respawn)
	if pickup_spots.get_node_or_null("HealthSmall_EastUnderbay") != null:
		fail("pre-entry collected pickup HealthSmall_EastUnderbay should not respawn on arena reset")
	if pickup_spots.get_node_or_null("MidFightDrop") != null:
		fail("mid-fight dropped pickup should be removed on arena reset")
	if pickup_spots.get_node_or_null("HealthLarge_CenterCranePerch") == null \
			or pickup_spots.get_node_or_null("HealthLarge_NorthEdge") == null:
		fail("uncollected arena-entry pickups disappeared on reset")

	# Verify the restarted fight still plays through to completion cleanly (Waves 1 -> 2 -> 3 -> clear).
	for i: int in range(4):
		Events.hit_landed.emit(post_reset_enemies[i], Vector3.ZERO, Vector3.UP, Tune.data.arena_standin_enemy_health, false, false)
	await _ticks(tree, 4)
	if int(arena.call("get_current_wave")) != 2:
		fail("restarted Wave 1 failed to advance to Wave 2")

	var w1_straggler: Node = post_reset_enemies[4]
	var w2_enemies: Array[Node] = []
	for child: Node in _living_children(enemies_container):
		if child != w1_straggler:
			w2_enemies.append(child)
	for i: int in range(mini(5, w2_enemies.size())):
		Events.hit_landed.emit(w2_enemies[i], Vector3.ZERO, Vector3.UP, Tune.data.arena_standin_enemy_health, false, false)
	# #2041: the Wave 1 straggler counts toward the live threat.
	Events.hit_landed.emit(w1_straggler, Vector3.ZERO, Vector3.UP, Tune.data.arena_standin_enemy_health, false, false)
	await _ticks(tree, 4)
	if int(arena.call("get_current_wave")) != 3:
		fail("restarted Wave 2 failed to advance to Wave 3")

	for child: Node in _living_children(enemies_container):
		Events.hit_landed.emit(child, Vector3.ZERO, Vector3.UP, Tune.data.arena_standin_enemy_health, false, false)
	await _ticks(tree, 4)
	if _cleared_events != [&"m2_arena"] or not arena.call("is_cleared"):
		fail("restarted arena failed to clear after killing all 3 waves: %s" % [_cleared_events])

	_cleanup_node(tree, scene)
	_disconnect_events()


func test_cleared_arena_is_not_reset_on_player_respawned() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	_connect_events()
	var demo: Node3D = await _load_scene(tree, DEMO_SCENE_PATH)
	if demo == null:
		fail("failed to load %s" % DEMO_SCENE_PATH)
		_disconnect_events()
		return

	var death_screen := Node.new()
	death_screen.name = "MockDeathScreen"
	death_screen.add_to_group(&"death_screen")
	demo.add_child(death_screen)

	var arena: Node3D = demo.get_node("Arena")
	var entrance: Node3D = demo.get_node("Arena/Doors/EntranceDoor")
	var exit_door: Node3D = demo.get_node("Arena/Doors/ExitDoor")
	var enemies_container: Node = demo.get_node("Arena/Enemies")
	var player: Node3D = demo.get_node("Player")

	var reset_count: Array[int] = [0]
	arena.connect(&"arena_reset", func() -> void: reset_count[0] += 1)

	# Start and clear all 3 waves of arena_demo.
	arena.call("start_arena", player)
	await _ticks(tree, 2)
	for _guard: int in range(6):
		if arena.call("is_cleared"):
			break
		for enemy: Node in _living_children(enemies_container):
			enemy.call("kill", player)
		await _ticks(tree, 2)

	if not arena.call("is_cleared") or _cleared_events != [&"arena_demo"]:
		fail("test setup failed: arena_demo did not clear")
		_cleanup_node(tree, demo)
		_disconnect_events()
		return

	var open_ticks: int = ceili(Tune.data.arena_door_open_s * Engine.physics_ticks_per_second) + 6
	await _ticks(tree, open_ticks)
	if entrance.call("is_locked") or exit_door.call("is_locked"):
		fail("test setup failed: doors did not unlock on clear")

	var wave_count_before: int = _wave_events.size()
	var started_count_before: int = _started_events.size()

	# Die and respawn AFTER the arena is cleared -> cleared arena must NOT reset.
	player.call(&"apply_damage", 500.0, null)
	await _ticks(tree, 2)
	Events.restart_requested.emit()
	await _ticks(tree, 4)

	if _respawned_count != 1:
		fail("expected player_respawned to fire after post-clear death")
	if reset_count[0] != 0:
		fail("cleared arena emitted arena_reset (%d times)" % reset_count[0])
	if not arena.call("is_cleared") or arena.call("is_active"):
		fail("cleared arena changed state on player_respawned")
	if not _living_children(enemies_container).is_empty():
		fail("cleared arena respawned %d enemies on player_respawned" % _living_children(enemies_container).size())
	if _wave_events.size() != wave_count_before or _started_events.size() != started_count_before:
		fail("cleared arena emitted new wave/start events on player_respawned")
	if entrance.call("is_locked") or exit_door.call("is_locked"):
		fail("cleared arena re-locked doors on player_respawned")

	_cleanup_node(tree, demo)
	_disconnect_events()


func test_idle_arena_ignores_respawn_and_multiple_retries_restore_pickups() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	_connect_events()
	var scene: Node3D = await _load_scene(tree, M2_SCENE_PATH)
	if scene == null:
		fail("failed to load %s" % M2_SCENE_PATH)
		_disconnect_events()
		return

	var arena: Node3D = scene.get_node("Arena")
	var entrance: Node3D = scene.get_node("Arena/Doors/EntranceDoor")
	var enemies_container: Node = scene.get_node("Arena/Enemies")
	var pickup_spots: Node = scene.get_node("PickupSpots")
	var player: Node3D = scene.get_node("Player")

	# Respawning before entering an IDLE arena must not start it or lock EntranceDoor.
	Events.player_respawned.emit()
	await _ticks(tree, 2)
	if arena.call("is_active") or arena.call("is_cleared"):
		fail("idle arena changed state on player_respawned")
	if not _living_children(enemies_container).is_empty():
		fail("idle arena spawned enemies on player_respawned")
	if entrance.call("is_locked"):
		fail("idle arena locked EntranceDoor on player_respawned")

	# Start arena and verify two consecutive deaths each restore a collected pickup cleanly.
	arena.call("start_arena", player)
	await _ticks(tree, 2)

	for attempt: int in range(2):
		var west_pickup: Node3D = pickup_spots.get_node_or_null("HealthSmall_WestBay") as Node3D
		if west_pickup == null:
			fail("attempt %d: HealthSmall_WestBay missing before collection" % (attempt + 1))
			break
		var pos: Vector3 = west_pickup.global_position
		player.call(&"apply_damage", 25.0, null)
		player.global_position = pos
		await _ticks(tree, 5)
		if is_instance_valid(west_pickup):
			fail("attempt %d: failed to collect HealthSmall_WestBay" % (attempt + 1))
			break
		player.global_position = Vector3(0.0, 0.05, 14.5)
		Events.player_respawned.emit()
		await _ticks(tree, 3)
		var restored: Node3D = pickup_spots.get_node_or_null("HealthSmall_WestBay") as Node3D
		if restored == null or restored.is_queued_for_deletion():
			fail("attempt %d: HealthSmall_WestBay was not restored after respawn" % (attempt + 1))

	_cleanup_node(tree, scene)
	_disconnect_events()


func _spawn_enemy_projectile(parent_node: Node, shooter: Node3D, target: Node3D) -> Node3D:
	var proj: Node3D = PROJECTILE_SCRIPT.new()
	proj.name = "TestEnemyProjectile"
	var atk: Node = ATTACK_SCRIPT.new()
	atk.name = "Attack"
	atk.set(&"kind", ATTACK_SCRIPT.Kind.PROJECTILE)
	atk.set(&"damage", 15.0)
	proj.add_child(atk)
	parent_node.add_child(proj)
	var from: Vector3 = shooter.global_position + Vector3(0.0, 1.2, 0.0)
	proj.call(&"fire", shooter, from, target, 4.0)
	return proj


func _load_scene(tree: SceneTree, path: String) -> Node3D:
	var packed: PackedScene = load(path) as PackedScene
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


func _ray_hits_door(world: Node3D, from: Vector3, to: Vector3, door: Node3D) -> bool:
	var space: PhysicsDirectSpaceState3D = world.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(from, to)
	var hit: Dictionary = space.intersect_ray(query)
	if hit.is_empty():
		return false
	var collider: Node = hit["collider"] as Node
	return collider == door or door.is_ancestor_of(collider)


func _ticks(tree: SceneTree, count: int) -> void:
	for i: int in range(count):
		await tree.physics_frame


func _connect_events() -> void:
	_started_events.clear()
	_cleared_events.clear()
	_wave_events.clear()
	_respawned_count = 0
	Events.arena_started.connect(_on_arena_started)
	Events.arena_cleared.connect(_on_arena_cleared)
	Events.wave_started.connect(_on_wave_started)
	Events.player_respawned.connect(_on_player_respawned)


func _disconnect_events() -> void:
	if Events.arena_started.is_connected(_on_arena_started):
		Events.arena_started.disconnect(_on_arena_started)
	if Events.arena_cleared.is_connected(_on_arena_cleared):
		Events.arena_cleared.disconnect(_on_arena_cleared)
	if Events.wave_started.is_connected(_on_wave_started):
		Events.wave_started.disconnect(_on_wave_started)
	if Events.player_respawned.is_connected(_on_player_respawned):
		Events.player_respawned.disconnect(_on_player_respawned)


func _on_arena_started(arena_id: StringName) -> void:
	_started_events.append(arena_id)


func _on_arena_cleared(arena_id: StringName) -> void:
	_cleared_events.append(arena_id)


func _on_wave_started(arena_id: StringName, wave: int) -> void:
	_wave_events.append([arena_id, wave])


func _on_player_respawned() -> void:
	_respawned_count += 1
