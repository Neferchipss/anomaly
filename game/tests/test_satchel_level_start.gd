extends RefCounted
## #1329: every level starts the player with `Tune.data.satchel_start` satchels, never the count carried out of the
## last one, and an arena restart gives back the count held at arena entry. A new level also resets the shared 15 s
## refund limit (`SatchelRefundLimit`, used by Return Charge and the parry drop).
## Levels change by `change_scene_to_file` in the real game (level_clear_screen.gd); here the previous level is freed
## and the next one is added to the root, which is what `test_level_no_skip.gd` does. Nothing emits
## `Events.level_completed`, so no save file is written.
## Not asserted: the 20 s satchel pickup return timer (DESIGN → Sources) and the parry satchel drop; neither exists
## in the code yet (grep `return` in game/pickups and `satchel` in game/player/abilities/parry.gd).

const LEVEL_3 := "res://levels/level3/level_3.tscn"
const LEVEL_4 := "res://levels/level4/level_4.tscn"
const LEVEL_5 := "res://levels/level5/level_5.tscn"
const PLAYER_SCENE := "res://player/player.tscn"
const LimitScript := preload("res://player/skills/satchel_refund_limit.gd")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_level_3_entry_starts_at_satchel_start() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	LimitScript.reset()
	var scene: Node3D = await _load(tree, LEVEL_3)
	if scene == null:
		fail("failed to load %s" % LEVEL_3)
		return
	var satchel: Node = _satchel_of(scene)
	if satchel == null:
		fail("Level 3 player has no Abilities/Satchel")
	elif satchel.call(&"get_satchel_count") != Tune.data.satchel_start:
		fail("Level 3 entry: expected %d satchels, got %s" % [Tune.data.satchel_start, satchel.call(&"get_satchel_count")])
	_free(tree, scene)
	LimitScript.reset()


func test_level_4_entry_after_level_3_carried_out_0_2_or_3() -> void:
	for carried: int in [0, 2, 3]:
		await _level_change_case(LEVEL_3, LEVEL_4, carried, "Level 4")
	LimitScript.reset()


func test_level_5_entry_after_level_4_carried_out_0_2_or_3() -> void:
	for carried: int in [0, 2, 3]:
		await _level_change_case(LEVEL_4, LEVEL_5, carried, "Level 5")
	LimitScript.reset()


func test_arena_restart_gives_back_the_count_held_at_arena_entry() -> void:
	# Enter an arena with 0, 2 or 3; spend down inside it; die; the restart must give back the entry count.
	for entry: int in [0, 2, 3]:
		LimitScript.reset()
		var world: Node3D = await _make_restart_world()
		var player: CharacterBody3D = world.get_node("Player") as CharacterBody3D
		var satchel: Node = player.get_node("Abilities/Satchel")
		satchel.call(&"set_satchel_count", entry)
		Events.arena_started.emit(&"a1")
		await _ticks(tree_of(world), 2)
		satchel.call(&"set_satchel_count", 0)
		player.call(&"apply_damage", 500.0, null)
		Events.restart_requested.emit()
		await _ticks(tree_of(world), 4)
		var after: int = satchel.call(&"get_satchel_count")
		if after != entry:
			fail("arena entered with %d, died with 0, restart gave %d (expected %d)" % [entry, after, entry])
		_free_world(world)
	LimitScript.reset()


func _level_change_case(from_path: String, to_path: String, carried: int, label: String) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	LimitScript.reset()
	var from_scene: Node3D = await _load(tree, from_path)
	if from_scene == null:
		fail("failed to load %s" % from_path)
		return
	var satchel: Node = _satchel_of(from_scene)
	if satchel == null:
		fail("%s: no Abilities/Satchel on the player" % from_path)
		_free(tree, from_scene)
		return
	var unlocks: Node = from_scene.get_node_or_null("Player/ToolUnlocks")
	if unlocks != null:
		unlocks.call(&"unlock", &"satchel")
	_throw_both(satchel, from_path)
	satchel.call(&"add_satchels", carried)
	# Start the 15 s shared limit, so the next level must be the thing that clears it.
	LimitScript.try_claim()
	_free(tree, from_scene)
	var to_scene: Node3D = await _load(tree, to_path)
	if to_scene == null:
		fail("failed to load %s" % to_path)
		LimitScript.reset()
		return
	var entry_satchel: Node = _satchel_of(to_scene)
	if entry_satchel == null:
		fail("%s: no Abilities/Satchel on the player" % label)
	else:
		var got: int = entry_satchel.call(&"get_satchel_count")
		if got != Tune.data.satchel_start:
			fail("%s entry after carrying %d out: expected %d satchels, got %d" % [label, carried, Tune.data.satchel_start, got])
	if not LimitScript.try_claim():
		fail("%s entry did not reset the shared 15 s refund limit" % label)
	_free(tree, to_scene)
	LimitScript.reset()


## Throws and detonates two charges, so the count goes from its start to 0 through the real ability.
func _throw_both(satchel: Node, where: String) -> void:
	var saved_cd: float = Tune.data.satchel_throw_cooldown_s
	Tune.data.satchel_throw_cooldown_s = 0.0
	for i: int in 2:
		if not bool(satchel.call(&"throw_charge")):
			fail("%s: throw %d failed (satchel locked or no ammo)" % [where, i + 1])
			break
		satchel.call(&"detonate")
	Tune.data.satchel_throw_cooldown_s = saved_cd


func _satchel_of(scene: Node3D) -> Node:
	var player: Node = scene.get_node_or_null("Player")
	if player == null:
		return null
	return player.get_node_or_null("Abilities/Satchel")


func _load(tree: SceneTree, path: String) -> Node3D:
	var packed: PackedScene = load(path) as PackedScene
	if packed == null:
		return null
	var inst: Node3D = packed.instantiate() as Node3D
	tree.root.add_child(inst)
	await _ticks(tree, 6)
	return inst


func _free(tree: SceneTree, node: Node) -> void:
	if node.get_parent() == tree.root:
		tree.root.remove_child(node)
	node.free()


## A flat floor, a player and a death screen (no fade, no countdown), as in test_restart_loadout.gd.
func _make_restart_world() -> Node3D:
	var tree := Engine.get_main_loop() as SceneTree
	var world := Node3D.new()
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(100, 1, 100)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position.y = -0.5
	world.add_child(floor_body)
	var screen := Node.new()
	screen.add_to_group(&"death_screen")
	world.add_child(screen)
	var player: Node = (load(PLAYER_SCENE) as PackedScene).instantiate()
	world.add_child(player)
	tree.root.add_child(world)
	await _ticks(tree, 10)
	return world


func _free_world(world: Node3D) -> void:
	_free(tree_of(world), world)


func tree_of(node: Node) -> SceneTree:
	return node.get_tree()


func _ticks(tree: SceneTree, count: int) -> void:
	for i: int in range(count):
		await tree.physics_frame
