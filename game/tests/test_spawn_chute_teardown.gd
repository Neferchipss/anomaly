extends RefCounted
## A chute freed or cancelled mid-tell must still finish the caller's `await chute.spawn()` (#1998). A coroutine that
## is never resumed stays suspended with the enemy scene it holds, and Godot crashes on exit after it.

const CHUTE_PATH := "res://levels/props/spawn_chute.tscn"
const ENEMY_PATH := "res://enemies/jackal_claw/jackal_claw.tscn"
const ArenaScript := preload("res://levels/arena/arena.gd")
const ArenaWaveScript := preload("res://levels/arena/arena_wave.gd")
const ArenaWaveSpawnScript := preload("res://levels/arena/arena_wave_spawn.gd")

var _failed: Array[String] = []
var _returned: Array = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_freeing_the_chute_mid_tell_finishes_the_waiting_spawn() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var chute: SpawnChute = (load(CHUTE_PATH) as PackedScene).instantiate() as SpawnChute
	tree.root.add_child(chute)
	await tree.process_frame
	_returned.clear()
	_await_spawn(chute, load(ENEMY_PATH) as PackedScene)
	await tree.physics_frame
	if not _returned.is_empty():
		fail("the spawn finished before its tell ran out")
	# Freed at once, as a level change does: no further frame for the chute to notice.
	tree.root.remove_child(chute)
	chute.free()
	if _returned.size() != 1:
		fail("the caller of spawn() was left suspended")
	elif _returned[0] != null:
		fail("a cancelled spawn returned %s" % str(_returned[0]))


func test_cancel_pending_finishes_the_waiting_spawn() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var chute: SpawnChute = (load(CHUTE_PATH) as PackedScene).instantiate() as SpawnChute
	tree.root.add_child(chute)
	await tree.process_frame
	_returned.clear()
	_await_spawn(chute, load(ENEMY_PATH) as PackedScene)
	chute.cancel_pending()
	if _returned.size() != 1 or _returned[0] != null:
		fail("cancel_pending left the caller waiting: %s" % str(_returned))
	tree.root.remove_child(chute)
	chute.free()


## The chute leaves the tree before its arena does, so the resumed spawn must not look like a failed one: on the
## last wave that would clear the arena (saves, doors, music) while the level is being torn down.
func test_freeing_a_level_mid_tell_does_not_advance_the_arena() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var level := Node3D.new()
	tree.root.add_child(level)
	var arena: Node3D = ArenaScript.new()
	level.add_child(arena)
	var chute: SpawnChute = (load(CHUTE_PATH) as PackedScene).instantiate() as SpawnChute
	chute.name = "Chute"
	arena.add_child(chute)
	var entry := ArenaWaveSpawnScript.new()
	entry.enemy_scene = load(ENEMY_PATH) as PackedScene
	entry.count = 1
	entry.spawn_marker_names = [&"Chute"] as Array[StringName]
	var wave := ArenaWaveScript.new()
	wave.spawns = [entry]
	arena.waves = [wave] as Array[ArenaWaveScript]
	arena.call(&"refresh_references")
	await tree.process_frame
	var seen: Array[String] = []
	var on_wave := func(_id: StringName, index: int) -> void: seen.append("wave %d" % index)
	var on_clear := func(_id: StringName) -> void: seen.append("cleared")
	arena.call(&"start_arena", null)
	await tree.physics_frame
	await tree.process_frame
	if not chute.is_spawning():
		fail("setup: the chute is not mid-tell")
	Events.wave_started.connect(on_wave)
	Events.arena_cleared.connect(on_clear)
	tree.root.remove_child(level)
	level.free()
	await tree.process_frame
	await tree.process_frame
	if not seen.is_empty():
		fail("tearing the level down advanced the arena: %s" % str(seen))
	Events.wave_started.disconnect(on_wave)
	Events.arena_cleared.disconnect(on_clear)


func _await_spawn(chute: SpawnChute, scene: PackedScene) -> void:
	var node: Node3D = await chute.spawn(scene)
	_returned.append(node)
