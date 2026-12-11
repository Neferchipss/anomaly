extends RefCounted

const ARENA_SCRIPT := preload("res://levels/arena/arena.gd")
const ARENA_DOOR_SCRIPT := preload("res://levels/arena/arena_door.gd")
const WAVE_SCRIPT := preload("res://levels/arena/arena_wave.gd")
const SPAWN_SCRIPT := preload("res://levels/arena/arena_wave_spawn.gd")
const BLAST_SHUTTER_SCENE := preload("res://levels/props/blast_shutter.tscn")
const SPAWN_CHUTE_SCENE := preload("res://levels/props/spawn_chute.tscn")
const GRAPPLE_POINT_SCENE := preload("res://levels/props/grapple_point.tscn")
const PLAYER_SCENE := preload("res://player/player.tscn")
const SFX_SYNTH := preload("res://levels/props/arena_prop_sfx_synth.gd")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_tuning_values_and_sfx_streams() -> void:
	if Tune.data.blast_shutter_open_time_s <= 0.0:
		fail("Tune.data.blast_shutter_open_time_s must be > 0, got %s" % str(Tune.data.blast_shutter_open_time_s))
	if not is_equal_approx(Tune.data.spawn_chute_tell_s, 0.7):
		fail("Tune.data.spawn_chute_tell_s expected 0.7, got %s" % str(Tune.data.spawn_chute_tell_s))

	var hiss: AudioStreamWAV = SFX_SYNTH.get_shutter_hiss_stream()
	var hiss_metrics: Dictionary = SFX_SYNTH.measure_stream(hiss)
	if float(hiss_metrics.get("peak", 0.0)) < 0.1 or float(hiss_metrics.get("duration_s", 0.0)) < 0.1:
		fail("BlastShutter hiss stream is empty or silent: %s" % [hiss_metrics])

	var clang: AudioStreamWAV = SFX_SYNTH.get_chute_clang_stream()
	var clang_metrics: Dictionary = SFX_SYNTH.measure_stream(clang)
	if float(clang_metrics.get("peak", 0.0)) < 0.1 or float(clang_metrics.get("duration_s", 0.0)) < 0.1:
		fail("SpawnChute clang stream is empty or silent: %s" % [clang_metrics])


func test_blast_shutter_blocks_player_and_grapple_until_arena_cleared_then_opens() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var root := Node3D.new()
	root.name = "BlastShutterTestRoot"

	# Floor spanning both sides of the shutter so the player can walk straight through.
	var floor_body := StaticBody3D.new()
	var floor_col := CollisionShape3D.new()
	var floor_shape := BoxShape3D.new()
	floor_shape.size = Vector3(12.0, 1.0, 20.0)
	floor_col.shape = floor_shape
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(floor_col)
	root.add_child(floor_body)

	var shutter: Node3D = BLAST_SHUTTER_SCENE.instantiate() as Node3D
	shutter.set("arena_id", &"shutter_test_arena")
	root.add_child(shutter)

	var grapple_point: Node3D = GRAPPLE_POINT_SCENE.instantiate() as Node3D
	grapple_point.position = Vector3(0.0, 1.7, -5.0)
	root.add_child(grapple_point)

	var player: CharacterBody3D = PLAYER_SCENE.instantiate() as CharacterBody3D
	player.position = Vector3(0.0, 0.05, 3.0)
	root.add_child(player)

	tree.root.add_child(root)
	await _ticks(tree, 4)

	if not (shutter is ARENA_DOOR_SCRIPT):
		fail("BlastShutter must extend ArenaDoor")
	if not shutter.call("is_locked") or not shutter.call("is_fully_closed"):
		fail("BlastShutter must start closed and locked")
	if shutter.call("get_hiss_audio_bus") != &"SFX":
		fail("BlastShutter hiss audio must route to SFX bus, got %s" % str(shutter.call("get_hiss_audio_bus")))

	# Closed shutter blocks raycasts across the 2.4 m opening.
	if not _ray_hits_node(root, Vector3(0.0, 1.4, 2.5), Vector3(0.0, 1.4, -2.5), shutter):
		fail("Closed BlastShutter failed to block center chest-height raycast")
	if not _ray_hits_node(root, Vector3(1.05, 1.4, 2.5), Vector3(1.05, 1.4, -2.5), shutter):
		fail("Closed BlastShutter failed to block near-edge raycast within 2.4 m span")

	# Closed shutter blocks grapple line-of-sight to a grapple point directly behind it.
	var grapple: Node = player.get_node("Abilities/Grapple")
	var blocked_target: Node3D = grapple.call("refresh_target") as Node3D
	if blocked_target != null:
		fail("Closed BlastShutter failed to block grapple line of sight (targeted %s)" % blocked_target.name)

	# Closed shutter physically blocks the player from walking through.
	for i: int in range(30):
		player.velocity = Vector3(0.0, 0.0, -10.0)
		player.move_and_slide()
		await tree.physics_frame
	if player.global_position.z < 0.2:
		fail("Player passed through closed BlastShutter (z = %.2f)" % player.global_position.z)

	# Wrong arena_cleared ID must leave the shutter sealed.
	Events.arena_cleared.emit(&"unrelated_arena")
	await _ticks(tree, 4)
	if not shutter.call("is_locked"):
		fail("BlastShutter opened for unrelated arena_cleared event")
	if int(shutter.call("get_hiss_play_count")) != 0:
		fail("BlastShutter played hiss for unrelated arena_cleared event")

	# Matching arena_cleared opens the shutter upward with a hiss.
	player.global_position = Vector3(0.0, 0.05, 3.0)
	player.velocity = Vector3.ZERO
	Events.arena_cleared.emit(&"shutter_test_arena")
	await _ticks(tree, 2)
	if int(shutter.call("get_hiss_play_count")) != 1:
		fail("Expected 1 hiss playback on arena_cleared, got %d" % int(shutter.call("get_hiss_play_count")))

	var open_ticks: int = ceili(Tune.data.blast_shutter_open_time_s * Engine.physics_ticks_per_second) + 6
	await _ticks(tree, open_ticks)

	if shutter.call("is_locked") or not shutter.call("is_fully_open"):
		fail("BlastShutter did not finish opening after blast_shutter_open_time_s")
	var slab: Node3D = shutter.get_node("Slab") as Node3D
	if slab.position.y < 2.4:
		fail("BlastShutter slab did not open upward (slab.position.y = %.2f)" % slab.position.y)

	# Once open, chest-height raycast, grapple line of sight, and player movement all clear the doorway.
	if _ray_hits_node(root, Vector3(0.0, 1.4, 2.5), Vector3(0.0, 1.4, -2.5), shutter):
		fail("Open BlastShutter still blocked chest-height raycast")

	var open_target: Node3D = grapple.call("refresh_target") as Node3D
	if open_target != grapple_point:
		fail("Open BlastShutter still blocked grapple line of sight (expected GrapplePoint, got %s)" % [open_target])

	for i: int in range(36):
		player.velocity = Vector3(0.0, 0.0, -10.0)
		player.move_and_slide()
		await tree.physics_frame
	if player.global_position.z > -0.5:
		fail("Player could not pass through open BlastShutter (z = %.2f)" % player.global_position.z)

	_cleanup_node(tree, root)


func test_blast_shutter_wired_into_arena_opens_once_without_double_hiss() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var enemy_packed: PackedScene = _make_mock_damageable_enemy()

	var arena: Node3D = ARENA_SCRIPT.new()
	arena.name = "ShutterArena"
	arena.set("arena_id", &"wired_shutter_arena")

	var doors_node := Node3D.new()
	doors_node.name = "Doors"
	var shutter: Node3D = BLAST_SHUTTER_SCENE.instantiate() as Node3D
	doors_node.add_child(shutter)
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
	spawn_entry.set("enemy_scene", enemy_packed)
	spawn_entry.set("count", 1)
	var wave: Resource = WAVE_SCRIPT.new()
	(wave.get("spawns") as Array).append(spawn_entry)
	(arena.get("waves") as Array).append(wave)

	tree.root.add_child(arena)
	await _ticks(tree, 2)

	var doors: Array = arena.call("get_doors")
	if not doors.has(shutter):
		fail("Arena did not auto-discover BlastShutter child under Doors")
	if shutter.call("resolved_arena_id") != &"wired_shutter_arena":
		fail("BlastShutter did not auto-resolve ancestor Arena id: %s" % str(shutter.call("resolved_arena_id")))

	arena.call("start_arena", null)
	await _ticks(tree, 2)
	if not shutter.call("is_locked"):
		fail("BlastShutter should stay locked while arena fight is active")

	var spawned: Array[Node] = enemies_node.get_children()
	if spawned.size() != 1:
		fail("Expected 1 enemy in wired shutter arena, got %d" % spawned.size())
	else:
		spawned[0].get_node("Damageable").call("trigger_death")
		await _ticks(tree, 2)
		if int(shutter.call("get_hiss_play_count")) != 1:
			fail("Wired BlastShutter should play hiss exactly once on arena clear, got %d" % int(shutter.call("get_hiss_play_count")))
		var open_ticks: int = ceili(Tune.data.blast_shutter_open_time_s * Engine.physics_ticks_per_second) + 6
		await _ticks(tree, open_ticks)
		if shutter.call("is_locked") or not shutter.call("is_fully_open"):
			fail("Wired BlastShutter did not open after arena clear")

	_cleanup_node(tree, arena)


func test_unlabelled_shutter_ignores_every_arena_cleared() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var root := Node3D.new()
	var shutter: Node3D = BLAST_SHUTTER_SCENE.instantiate() as Node3D
	root.add_child(shutter)
	tree.root.add_child(root)
	await _ticks(tree, 2)
	Events.arena_cleared.emit(&"some_other_arena")
	await _ticks(tree, 2)
	if not shutter.call("is_locked"):
		fail("Unlabelled BlastShutter opened for an unrelated arena_cleared")
	if int(shutter.call("get_hiss_play_count")) != 0:
		fail("Unlabelled BlastShutter hissed for an unrelated arena_cleared")
	_cleanup_node(tree, root)


func test_shutter_with_arena_id_opens_only_for_that_id() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var root := Node3D.new()
	var shutter: Node3D = BLAST_SHUTTER_SCENE.instantiate() as Node3D
	shutter.set("arena_id", &"mine")
	root.add_child(shutter)
	tree.root.add_child(root)
	await _ticks(tree, 2)
	Events.arena_cleared.emit(&"not_mine")
	await _ticks(tree, 2)
	if not shutter.call("is_locked"):
		fail("BlastShutter with arena_id opened for a different arena id")
	Events.arena_cleared.emit(&"mine")
	await _ticks(tree, 2)
	if shutter.call("is_locked"):
		fail("BlastShutter with arena_id did not open for its own arena id")
	_cleanup_node(tree, root)


func test_shutter_inside_arena_opens_for_its_arena_only() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var arena: Node3D = ARENA_SCRIPT.new()
	arena.set("arena_id", &"parent_arena")
	var shutter: Node3D = BLAST_SHUTTER_SCENE.instantiate() as Node3D
	arena.add_child(shutter)
	tree.root.add_child(arena)
	await _ticks(tree, 2)
	Events.arena_cleared.emit(&"other_arena")
	await _ticks(tree, 2)
	if not shutter.call("is_locked"):
		fail("BlastShutter inside an Arena opened for another arena's clear")
	Events.arena_cleared.emit(&"parent_arena")
	await _ticks(tree, 2)
	if shutter.call("is_locked"):
		fail("BlastShutter inside an Arena did not open for its parent arena")
	_cleanup_node(tree, arena)


func test_spawn_chute_spawns_exactly_one_enemy_after_tell_and_not_before() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var root := Node3D.new()
	root.name = "SpawnChuteTestRoot"

	var chute: Node3D = SPAWN_CHUTE_SCENE.instantiate() as Node3D
	chute.position = Vector3(3.0, 0.0, -4.0)
	chute.rotation_degrees = Vector3(0.0, 90.0, 0.0)
	root.add_child(chute)

	var enemies_container := Node3D.new()
	enemies_container.name = "SpawnedEnemies"
	root.add_child(enemies_container)
	chute.set("spawn_parent_path", NodePath("../SpawnedEnemies"))

	tree.root.add_child(root)
	await _ticks(tree, 2)

	if not (chute is Marker3D):
		fail("SpawnChute must extend Marker3D")
	if chute.call("get_clang_audio_bus") != &"SFX":
		fail("SpawnChute clang audio must route to SFX bus, got %s" % str(chute.call("get_clang_audio_bus")))

	var spawned_signals: Array[Node] = []
	chute.connect(&"spawned", func(node: Node) -> void: spawned_signals.append(node))

	var enemy_packed: PackedScene = _make_mock_damageable_enemy()
	# Fire-and-forget call: starts 0.7 s tell immediately, must not spawn early.
	chute.call("spawn", enemy_packed)
	await _ticks(tree, 1)

	if int(chute.call("get_clang_play_count")) != 1:
		fail("SpawnChute did not play hydraulic clang at start of tell")
	if int(chute.call("get_dust_trigger_count")) != 1:
		fail("SpawnChute did not trigger dust puff at start of tell")
	if not spawned_signals.is_empty() or enemies_container.get_child_count() != 0:
		fail("SpawnChute spawned immediately before tell elapsed")

	# Advance to ~0.65 s (39 ticks at 60 Hz, 1 tick already elapsed = 40 ticks -> 0.6667 s < 0.70 s): still must NOT spawn!
	var hz: int = Engine.physics_ticks_per_second
	var pre_ticks: int = maxi(1, int(floor(Tune.data.spawn_chute_tell_s * float(hz))) - 3)
	await _ticks(tree, pre_ticks)
	if not spawned_signals.is_empty() or enemies_container.get_child_count() != 0:
		fail("SpawnChute spawned early before %.2f s tell elapsed (count=%d)" % [Tune.data.spawn_chute_tell_s, enemies_container.get_child_count()])

	# Advance past 0.7 s tell: must spawn exactly one enemy at the chute.
	await _ticks(tree, 6)
	if spawned_signals.size() != 1:
		fail("Expected spawned signal once after tell, got %d" % spawned_signals.size())
	if enemies_container.get_child_count() != 1:
		fail("Expected exactly 1 spawned enemy after tell, got %d" % enemies_container.get_child_count())
	else:
		var enemy: Node3D = enemies_container.get_child(0) as Node3D
		if enemy == null:
			fail("Spawned child was not a Node3D")
		else:
			var expected_pos: Vector3 = (chute.call("get_spawn_transform") as Transform3D).origin
			if enemy.global_position.distance_to(expected_pos) > 0.05:
				fail("Spawned enemy position %s did not match chute origin %s" % [str(enemy.global_position), str(expected_pos)])

	# Wait an extra 0.5 s to verify no duplicate spawn occurs.
	await _ticks(tree, int(round(0.5 * float(hz))))
	if spawned_signals.size() != 1 or enemies_container.get_child_count() != 1:
		fail("SpawnChute double-spawned after tell (signals=%d, children=%d)" % [spawned_signals.size(), enemies_container.get_child_count()])

	_cleanup_node(tree, root)


func test_spawn_chute_await_returns_spawned_node3d() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var root := Node3D.new()
	root.name = "SpawnChuteAwaitRoot"
	var chute: Node3D = SPAWN_CHUTE_SCENE.instantiate() as Node3D
	root.add_child(chute)
	tree.root.add_child(root)
	await _ticks(tree, 2)

	var emitted: Array[Node] = []
	chute.connect(&"spawned", func(node: Node) -> void: emitted.append(node))

	var enemy_packed: PackedScene = _make_mock_damageable_enemy()
	var start_ticks: int = Engine.get_physics_frames()
	var returned_var: Variant = await chute.call("spawn", enemy_packed)
	var returned: Node3D = returned_var as Node3D
	var elapsed_ticks: int = Engine.get_physics_frames() - start_ticks
	var min_expected_ticks: int = int(floor(Tune.data.spawn_chute_tell_s * float(Engine.physics_ticks_per_second))) - 1

	if returned == null or not is_instance_valid(returned) or not returned.is_inside_tree():
		fail("await chute.spawn(scene) did not return an in-tree Node3D")
	if emitted.size() != 1 or emitted[0] != returned:
		fail("await chute.spawn(scene) return value did not match emitted spawned(node)")
	if elapsed_ticks < min_expected_ticks:
		fail("await chute.spawn(scene) resolved too early (%d physics ticks < %d)" % [elapsed_ticks, min_expected_ticks])

	_cleanup_node(tree, root)


func _make_mock_damageable_enemy() -> PackedScene:
	var dmg_script := GDScript.new()
	dmg_script.source_code = "extends Node\nsignal died(source: Node)\nfunc trigger_death() -> void:\n\tdied.emit(null)\n"
	dmg_script.reload()

	var enemy_template := Node3D.new()
	enemy_template.name = "MockChuteEnemy"
	var dmg_child := Node.new()
	dmg_child.name = "Damageable"
	dmg_child.set_script(dmg_script)
	enemy_template.add_child(dmg_child)
	dmg_child.owner = enemy_template
	var packed := PackedScene.new()
	packed.pack(enemy_template)
	enemy_template.free()
	return packed


func _ray_hits_node(world: Node3D, from: Vector3, to: Vector3, target: Node3D) -> bool:
	var space: PhysicsDirectSpaceState3D = world.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(from, to)
	var hit: Dictionary = space.intersect_ray(query)
	if hit.is_empty():
		return false
	var collider: Node = hit["collider"] as Node
	return collider == target or target.is_ancestor_of(collider)


func _cleanup_node(tree: SceneTree, node: Node) -> void:
	if node.get_parent() == tree.root:
		tree.root.remove_child(node)
	node.free()


func _ticks(tree: SceneTree, count: int) -> void:
	for i: int in range(count):
		await tree.physics_frame
