extends RefCounted
## Headless tests for #799: big fights stay smooth. 14 Claws alive for 120 physics ticks must
## not rescan their group, query nav regions or search the tree for the Player every tick, and
## a parry tell must not regenerate its glint QuadMesh every frame.

const ClawScene := preload("res://enemies/jackal_claw/jackal_claw.tscn")
const ParryTellScript := preload("res://enemies/base/parry_tell.gd")
const AttackTokenPoolScript := preload("res://enemies/base/attack_token_pool.gd")

const ENEMY_COUNT := 14
const TICKS := 120
const REFRESH_TICKS := 15

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_fourteen_claws_do_not_rescan_every_tick() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var root := Node3D.new()
	var pool := AttackTokenPoolScript.new()
	pool.name = "AttackTokenPool"
	pool.allow_when_no_camera = true
	root.add_child(pool)
	# Named "Player" but NOT in group `player`, so the by-name fallback is what finds it.
	var player := Node3D.new()
	player.name = "Player"
	root.add_child(player)
	tree.root.add_child(root)
	for i: int in ENEMY_COUNT:
		var claw: Node3D = ClawScene.instantiate()
		root.add_child(claw)
		claw.position =Vector3(-12.0 + 2.0 * float(i % 7), 0.0, -10.0 - 3.0 * float(i / 7))
	await tree.physics_frame
	await tree.physics_frame

	var scans_before: int = EnemyBase.group_scan_count
	var regions_before: int = EnemyBase.nav_region_query_count
	var finds_before: int = EnemyBase.player_find_child_count
	for _i: int in TICKS:
		await tree.physics_frame
	var scans: int = EnemyBase.group_scan_count - scans_before
	var regions: int = EnemyBase.nav_region_query_count - regions_before
	var finds: int = EnemyBase.player_find_child_count - finds_before

	var max_scans: int = int(ceil(float(TICKS) / float(REFRESH_TICKS))) + 1
	if scans > max_scans:
		fail("group scans over %d ticks: %d (allowed %d, one per refresh)" % [TICKS, scans, max_scans])
	if regions > 1:
		fail("nav region queries over %d ticks: %d (allowed 1 per map)" % [TICKS, regions])
	if finds > 0:
		fail("find_child ran %d times after the Player was already found" % finds)
	root.queue_free()
	await tree.process_frame


func test_player_lookup_calls_find_child_once() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var root := Node3D.new()
	var player := Node3D.new()
	player.name = "Player"
	root.add_child(player)
	tree.root.add_child(root)
	var prev_scene: Node = tree.current_scene
	tree.current_scene = root
	EnemyBase.reset_hot_path_caches()
	var before: int = EnemyBase.player_find_child_count
	var first: Node3D = EnemyBase.find_player_cached(tree)
	for _i: int in 50:
		EnemyBase.find_player_cached(tree)
	var calls: int = EnemyBase.player_find_child_count - before
	if first != player:
		fail("first lookup should find the Player node")
	if calls > 1:
		fail("find_child ran %d times for 51 lookups, expected at most 1" % calls)
	tree.current_scene = prev_scene
	root.queue_free()
	await tree.process_frame


func test_parry_tell_does_not_regenerate_glint_mesh() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var root := Node3D.new()
	tree.root.add_child(root)
	var tell: Node = ParryTellScript.new()
	root.add_child(tell)
	tell.call(&"start_tell", 1.0)
	await tree.process_frame
	var glint: MeshInstance3D = tell.get(&"_glint_mesh") as MeshInstance3D
	if glint == null or not (glint.mesh is QuadMesh):
		fail("tell should own a QuadMesh glint after starting")
	else:
		var changes: Array[int] = [0]
		glint.mesh.changed.connect(func() -> void: changes[0] += 1)
		for _i: int in 20:
			await tree.process_frame
		if changes[0] != 0:
			fail("glint QuadMesh changed %d times during a tell, expected 0" % changes[0])
	root.queue_free()
	await tree.process_frame
