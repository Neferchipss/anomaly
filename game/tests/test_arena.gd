extends RefCounted

const DEMO_SCENE := "res://levels/test/arena_demo.tscn"
const ARENA_SCRIPT := preload("res://levels/arena/arena.gd")
const WAVE_SCRIPT := preload("res://levels/arena/arena_wave.gd")
const SPAWN_SCRIPT := preload("res://levels/arena/arena_wave_spawn.gd")
const DOOR_SCENE := preload("res://levels/arena/arena_door.tscn")

var _failed: Array[String] = []
var _started_events: Array[StringName] = []
var _cleared_events: Array[StringName] = []
var _wave_events: Array = [] # [[arena_id, wave]]
var _killed_enemy_ids: Array[int] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_trigger_entry_locks_doors_saves_checkpoint_and_starts_wave_1() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	_connect_events()
	var demo: Node3D = await _load_demo(tree)
	var arena: Node3D = demo.get_node("Arena")
	var entrance: Node3D = demo.get_node("Arena/Doors/EntranceDoor")
	var exit_door: Node3D = demo.get_node("Arena/Doors/ExitDoor")
	var player: Node3D = demo.get_node("Player")

	# Announce health before entering so the checkpoint snapshot should capture it.
	Events.player_health_changed.emit(75.0, 100.0)

	if entrance.call("is_locked"):
		fail("EntranceDoor should start open before arena entry")
	if not exit_door.call("is_locked"):
		fail("ExitDoor should start locked before arena entry")
	if _ray_hits_door(demo, Vector3(0.0, 1.2, 17.5), Vector3(0.0, 1.2, 13.0), entrance):
		fail("open EntranceDoor unexpectedly blocked a chest-height raycast")
	if not _ray_hits_door(demo, Vector3(0.0, 1.2, -13.0), Vector3(0.0, 1.2, -17.5), exit_door):
		fail("locked ExitDoor failed to block a chest-height raycast")

	var checkpoint_signals: Array = []
	arena.connect(&"checkpoint_saved", func(cp: Resource) -> void: checkpoint_signals.append(cp))

	# Move player into TriggerVolume (at z = 9.5).
	player.global_position = Vector3(0.0, 0.05, 9.5)
	await _ticks(tree, 4)

	if _started_events != [&"arena_demo"]:
		fail("expected one arena_started(&'arena_demo'), got %s" % [_started_events])
	if _wave_events != [[&"arena_demo", 1]]:
		fail("expected wave_started 1, got %s" % [_wave_events])
	if not entrance.call("is_locked") or not exit_door.call("is_locked"):
		fail("expected both doors locked immediately after entry")
	if not arena.call("has_checkpoint") or checkpoint_signals.size() != 1:
		fail("expected entry checkpoint to be saved and emitted once")
	else:
		var cp: Resource = arena.call("get_checkpoint")
		if cp.get("arena_id") != &"arena_demo":
			fail("checkpoint arena_id mismatch: %s" % str(cp.get("arena_id")))
		if not is_equal_approx(float(cp.get("player_health")), 75.0):
			fail("checkpoint player_health expected 75.0, got %s" % str(cp.get("player_health")))
		var cp_xf: Transform3D = cp.get("spawn_transform")
		if cp_xf.origin.distance_to(Vector3(0.0, 0.0, 12.5)) > 0.05:
			fail("checkpoint spawn_transform did not match CheckpointSpawn: %s" % str(cp_xf.origin))
		var ammo_in_mag: Dictionary = cp.get("ammo_in_mag")
		if not ammo_in_mag.has(&"pistol"):
			fail("checkpoint did not capture pistol ammo snapshot: %s" % [ammo_in_mag])

	# Wait for door close slide to finish and verify physical raycast blockage on both doors.
	var close_ticks: int = ceili(Tune.data.arena_door_close_s * Engine.physics_ticks_per_second) + 6
	await _ticks(tree, close_ticks)
	if not _ray_hits_door(demo, Vector3(0.0, 1.2, 17.5), Vector3(0.0, 1.2, 13.0), entrance):
		fail("closed EntranceDoor did not physically block passage during fight")
	if not _ray_hits_door(demo, Vector3(0.0, 1.2, -13.0), Vector3(0.0, 1.2, -17.5), exit_door):
		fail("closed ExitDoor did not physically block passage during fight")

	# Re-entering the trigger must not re-fire arena_started.
	player.global_position = Vector3(0.0, 0.05, 2.0)
	await _ticks(tree, 3)
	player.global_position = Vector3(0.0, 0.05, 9.5)
	await _ticks(tree, 3)
	if _started_events.size() != 1:
		fail("arena_started fired %d times on re-entry, expected 1" % _started_events.size())

	_cleanup_node(tree, demo)
	_disconnect_events()


func test_wave_advance_at_20_percent_and_arena_cleared_once_and_doors_unlock() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	_connect_events()
	var demo: Node3D = await _load_demo(tree)
	var arena: Node3D = demo.get_node("Arena")
	var entrance: Node3D = demo.get_node("Arena/Doors/EntranceDoor")
	var exit_door: Node3D = demo.get_node("Arena/Doors/ExitDoor")
	var enemies_container: Node = demo.get_node("Arena/Enemies")
	var player: Node3D = demo.get_node("Player")

	arena.call("start_arena", player)
	await _ticks(tree, 2)

	# Wave 1 spawns 5 enemies (20% threshold = 1 left).
	var wave1_enemies: Array[Node] = _living_children(enemies_container)
	if wave1_enemies.size() != 5:
		fail("Wave 1 expected 5 enemies, got %d" % wave1_enemies.size())
		_cleanup_node(tree, demo)
		_disconnect_events()
		return

	# Kill 3 of 5 (2 left = 40%): Wave 2 must NOT start yet.
	for i: int in range(3):
		wave1_enemies[i].call("kill", player)
	await _ticks(tree, 2)
	if int(arena.call("get_current_wave")) != 1:
		fail("Wave advanced too early with 2/5 (40%%) left: wave=%d" % int(arena.call("get_current_wave")))
	if not entrance.call("is_locked") or not exit_door.call("is_locked"):
		fail("doors unlocked mid-wave 1")

	# Kill 4th of 5 (1 left = 20%): Wave 2 MUST start immediately.
	wave1_enemies[3].call("kill", player)
	await _ticks(tree, 2)
	if int(arena.call("get_current_wave")) != 2:
		fail("Wave 2 did not start at 1/5 (20%%) remaining")
	if _wave_events.size() != 2 or _wave_events[1] != [&"arena_demo", 2]:
		fail("expected wave_started 2, got %s" % [_wave_events])

	var wave1_straggler: Node = wave1_enemies[4]
	var wave2_enemies: Array[Node] = []
	for child: Node in _living_children(enemies_container):
		if child != wave1_straggler:
			wave2_enemies.append(child)
	if wave2_enemies.size() != 5:
		fail("Wave 2 expected 5 new enemies, got %d" % wave2_enemies.size())

	# Killing Wave 1's straggler must NOT advance Wave 2 (Wave 2 still has 5/5 alive).
	wave1_straggler.call("kill", player)
	await _ticks(tree, 2)
	if int(arena.call("get_current_wave")) != 2:
		fail("Killing Wave 1 straggler prematurely advanced Wave 2")

	# Kill 3 of Wave 2 (40% left) -> still Wave 2; kill 4th (20% left) -> Wave 3 starts.
	for i: int in range(3):
		wave2_enemies[i].call("kill", player)
	await _ticks(tree, 2)
	if int(arena.call("get_current_wave")) != 2:
		fail("Wave 3 started early with 2/5 left in Wave 2")

	wave2_enemies[3].call("kill", player)
	await _ticks(tree, 2)
	if int(arena.call("get_current_wave")) != 3:
		fail("Wave 3 did not start at 1/5 (20%%) remaining in Wave 2")
	if _wave_events.size() != 3 or _wave_events[2] != [&"arena_demo", 3]:
		fail("expected wave_started 3, got %s" % [_wave_events])
	if not entrance.call("is_locked") or not exit_door.call("is_locked"):
		fail("doors unlocked before final wave cleared")

	var wave2_straggler: Node = wave2_enemies[4]
	var wave3_enemies: Array[Node] = []
	for child: Node in _living_children(enemies_container):
		if child != wave2_straggler:
			wave3_enemies.append(child)
	if wave3_enemies.size() != 6:
		fail("Wave 3 expected 6 new enemies, got %d" % wave3_enemies.size())

	# Kill all 6 Wave 3 enemies while Wave 2's straggler is still alive: arena must NOT clear yet!
	for enemy: Node in wave3_enemies:
		enemy.call("kill", player)
	await _ticks(tree, 2)
	if not _cleared_events.is_empty():
		fail("arena_cleared fired while a Wave 2 straggler was still alive")
	if not entrance.call("is_locked") or not exit_door.call("is_locked"):
		fail("doors opened while an enemy was still alive")

	# Kill the final remaining enemy: arena_cleared fires ONCE and doors unlock.
	wave2_straggler.call("kill", player)
	await _ticks(tree, 2)
	if _cleared_events != [&"arena_demo"]:
		fail("expected arena_cleared once for arena_demo, got %s" % [_cleared_events])
	if not arena.call("is_cleared"):
		fail("arena.is_cleared() returned false after final kill")

	# Extra kill events after clear must never re-emit arena_cleared.
	var decoy := Node.new()
	Events.enemy_killed.emit(decoy, false)
	decoy.free()
	await _ticks(tree, 2)
	if _cleared_events.size() != 1:
		fail("arena_cleared fired %d times, expected exactly 1" % _cleared_events.size())

	# Doors open and no longer block chest-height raycasts.
	var open_ticks: int = ceili(Tune.data.arena_door_open_s * Engine.physics_ticks_per_second) + 6
	await _ticks(tree, open_ticks)
	if entrance.call("is_locked") or exit_door.call("is_locked"):
		fail("doors remained locked after arena cleared")
	if _ray_hits_door(demo, Vector3(0.0, 1.2, 17.5), Vector3(0.0, 1.2, 13.0), entrance):
		fail("EntranceDoor still physically blocked passage after clear")
	if _ray_hits_door(demo, Vector3(0.0, 1.2, -13.0), Vector3(0.0, 1.2, -17.5), exit_door):
		fail("ExitDoor still physically blocked passage after clear")

	_cleanup_node(tree, demo)
	_disconnect_events()


func test_enemy_agnostic_damageable_child_and_idempotent_deaths() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	_connect_events()

	# Build a minimal PackedScene whose enemy has a `Damageable` child with `signal died(source)`
	# and never emits `Events.enemy_killed` on its own.
	var dmg_script := GDScript.new()
	dmg_script.source_code = "extends Node\nsignal died(source: Node)\nfunc trigger_death() -> void:\n\tdied.emit(null)\n"
	dmg_script.reload()

	var enemy_template := Node3D.new()
	enemy_template.name = "MockDamageableEnemy"
	var dmg_child := Node.new()
	dmg_child.name = "Damageable"
	dmg_child.set_script(dmg_script)
	enemy_template.add_child(dmg_child)
	dmg_child.owner = enemy_template
	var packed := PackedScene.new()
	packed.pack(enemy_template)
	enemy_template.free()

	var arena: Node3D = ARENA_SCRIPT.new()
	arena.name = "DamageableArena"
	arena.set("arena_id", &"damageable_test")
	var door: Node3D = DOOR_SCENE.instantiate()
	var doors_node := Node3D.new()
	doors_node.name = "Doors"
	doors_node.add_child(door)
	arena.add_child(doors_node)
	var spawns_node := Node3D.new()
	spawns_node.name = "SpawnPoints"
	var marker := Marker3D.new()
	marker.name = "S1"
	spawns_node.add_child(marker)
	arena.add_child(spawns_node)
	var enemies_node := Node3D.new()
	enemies_node.name = "Enemies"
	arena.add_child(enemies_node)

	var spawn_entry: Resource = SPAWN_SCRIPT.new()
	spawn_entry.set("enemy_scene", packed)
	spawn_entry.set("count", 2)
	var wave: Resource = WAVE_SCRIPT.new()
	(wave.get("spawns") as Array).append(spawn_entry)
	(arena.get("waves") as Array).append(wave)

	tree.root.add_child(arena)
	await _ticks(tree, 2)

	arena.call("start_arena", null)
	await _ticks(tree, 2)

	var spawned: Array[Node] = enemies_node.get_children()
	if spawned.size() != 2:
		fail("expected 2 mock Damageable enemies, got %d" % spawned.size())
	else:
		# Kill enemy 0 via Damageable.died AND also fire Events.enemy_killed: must count once!
		spawned[0].get_node("Damageable").call("trigger_death")
		Events.enemy_killed.emit(spawned[0], true)
		await _ticks(tree, 1)
		if int(arena.call("get_alive_enemy_count")) != 1:
			fail("duplicate death signal double-counted enemy: alive=%d" % int(arena.call("get_alive_enemy_count")))
		if not _cleared_events.is_empty():
			fail("arena cleared prematurely after killing 1 of 2 enemies")

		# Kill enemy 1 via Damageable.died only: must clear once and unlock door.
		spawned[1].get_node("Damageable").call("trigger_death")
		await _ticks(tree, 1)
		if _cleared_events != [&"damageable_test"]:
			fail("Damageable.died did not clear arena: %s" % [_cleared_events])
		if door.call("is_locked"):
			fail("door stayed locked after Damageable enemy clear")

	_cleanup_node(tree, arena)
	_disconnect_events()


func test_demo_standin_capsules_walk_toward_player_and_die_from_damage() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	_connect_events()
	var demo: Node3D = await _load_demo(tree)
	var arena: Node3D = demo.get_node("Arena")
	var player: Node3D = demo.get_node("Player")
	var enemies_container: Node = demo.get_node("Arena/Enemies")

	player.global_position = Vector3(0.0, 0.05, 9.5)
	await _ticks(tree, 4)

	var capsules: Array[Node] = _living_children(enemies_container)
	if capsules.is_empty():
		fail("no stand-in capsules spawned on demo trigger")
		_cleanup_node(tree, demo)
		_disconnect_events()
		return

	var first: Node3D = capsules[0] as Node3D
	var start_dist: float = _flat_distance(first.global_position, player.global_position)
	await _ticks(tree, 30)
	var end_dist: float = _flat_distance(first.global_position, player.global_position)
	if end_dist >= start_dist - 0.5:
		fail("stand-in capsule did not walk toward player (dist %.2f -> %.2f)" % [start_dist, end_dist])

	# Applying lethal damage via apply_damage must emit Events.enemy_killed and decrement alive count.
	var before_alive: int = int(arena.call("get_alive_enemy_count"))
	var first_id: int = first.get_instance_id()
	first.call("apply_damage", Tune.data.arena_standin_enemy_health, player)
	await _ticks(tree, 2)
	if _killed_enemy_ids.size() != 1 or _killed_enemy_ids[0] != first_id:
		fail("apply_damage lethal hit did not emit Events.enemy_killed for stand-in capsule")
	if int(arena.call("get_alive_enemy_count")) != before_alive - 1:
		fail("arena alive count did not decrement after apply_damage kill")

	_cleanup_node(tree, demo)
	_disconnect_events()


func _load_demo(tree: SceneTree) -> Node3D:
	var packed: PackedScene = load(DEMO_SCENE) as PackedScene
	var demo: Node3D = packed.instantiate() as Node3D
	tree.root.add_child(demo)
	# CSG collision and deferred weapon ammo announcements settle after a few physics frames.
	await _ticks(tree, 4)
	return demo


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


func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _ticks(tree: SceneTree, count: int) -> void:
	for i: int in range(count):
		await tree.physics_frame


func _connect_events() -> void:
	_started_events.clear()
	_cleared_events.clear()
	_wave_events.clear()
	_killed_enemy_ids.clear()
	Events.arena_started.connect(_on_arena_started)
	Events.arena_cleared.connect(_on_arena_cleared)
	Events.wave_started.connect(_on_wave_started)
	Events.enemy_killed.connect(_on_enemy_killed)


func _disconnect_events() -> void:
	if Events.arena_started.is_connected(_on_arena_started):
		Events.arena_started.disconnect(_on_arena_started)
	if Events.arena_cleared.is_connected(_on_arena_cleared):
		Events.arena_cleared.disconnect(_on_arena_cleared)
	if Events.wave_started.is_connected(_on_wave_started):
		Events.wave_started.disconnect(_on_wave_started)
	if Events.enemy_killed.is_connected(_on_enemy_killed):
		Events.enemy_killed.disconnect(_on_enemy_killed)


func _on_arena_started(arena_id: StringName) -> void:
	_started_events.append(arena_id)


func _on_arena_cleared(arena_id: StringName) -> void:
	_cleared_events.append(arena_id)


func _on_wave_started(arena_id: StringName, wave: int) -> void:
	_wave_events.append([arena_id, wave])


func _on_enemy_killed(enemy: Node, _by_weakpoint: bool) -> void:
	if enemy != null and is_instance_valid(enemy):
		_killed_enemy_ids.append(enemy.get_instance_id())
