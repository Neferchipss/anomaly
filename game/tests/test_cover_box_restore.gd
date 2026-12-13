extends RefCounted
## #1904: a restart puts a broken cover crate's level box back, so the restored crate is not an
## invisible wall. Loads the real levels: the Slanted Bazaar is in Level 2, the Furnace Foundry in Level 3.

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_the_bazaar_box_comes_back_after_a_restart() -> void:
	await _check("res://levels/level2/level_2.tscn", "CoverCrate_A1_1",
			"A1SlantedBazaar/Geometry/Cover/BusHull_1_StepCrate", &"l3_a1_slanted_bazaar")


func test_the_foundry_box_comes_back_after_a_restart() -> void:
	await _check("res://levels/level3/level_3.tscn", "CoverCrate_N1",
			"A1Foundry/Geometry/Cover/Cover_N1", &"l5_a1_furnace_foundry")


func _check(scene_path: String, crate_name: String, box_path: String, arena: StringName) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = (load(scene_path) as PackedScene).instantiate() as Node3D
	tree.root.add_child(scene)
	tree.current_scene = scene
	for i: int in 4:
		await tree.physics_frame
	var crate := scene.find_child(crate_name, true, false) as Breakable
	var box := scene.get_node_or_null(box_path) as Node3D
	if crate == null or box == null:
		fail("%s or its box is missing from %s" % [crate_name, scene_path])
	else:
		# twice: a retry can follow a retry
		for run: int in 2:
			crate.apply_damage(10.0, null)
			await tree.physics_frame
			crate.apply_damage(10.0, null)
			if not crate.is_broken or box.visible:
				fail("run %d: two hits should break %s and hide its box" % [run, crate_name])
			Breakable.restore_arena(tree, arena)
			await tree.physics_frame
			if crate.is_broken or crate.collision_layer == 0:
				fail("run %d: %s did not come back" % [run, crate_name])
			if not box.visible:
				fail("run %d: the box of %s stayed hidden: an invisible wall" % [run, crate_name])
	tree.root.remove_child(scene)
	tree.current_scene = null
	scene.queue_free()
	await tree.process_frame
