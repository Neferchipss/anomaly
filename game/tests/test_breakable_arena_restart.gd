extends RefCounted
## #1587: an arena restart puts the arena's broken cover crates back, resets its drop budget and
## clears floor drops; marked props and other arenas' crates stay broken.

const BreakableScript := preload("res://systems/breakable/breakable.gd")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_restart_restores_cover_crates_of_that_arena_only() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var world := Node3D.new()
	tree.root.add_child(world)
	BreakableScript.reset_arena_budget()
	var crates: Array = []
	for i: int in 3:
		crates.append(_make(world, "cover_crate", &"a", "c%d" % i))
	var marked: Node = _make(world, "crate", &"a", "m")
	var other: Node = _make(world, "cover_crate", &"b", "o")
	await tree.physics_frame
	for c: Node in crates + [marked, other]:
		c.call(&"_break", null)
	crates[0].call(&"_spawn_pickup", &"ammo_rifle")
	var drop: Node = world.get_child(world.get_child_count() - 1)
	BreakableScript._arena_drops[&"a"] = 2
	BreakableScript.restore_arena(tree, &"a")
	await tree.physics_frame
	await tree.physics_frame
	for c: Node in crates:
		if c.get(&"is_broken") or c.get(&"collision_layer") == 0 or c.call(&"hits_left") != 2:
			fail("a cover crate did not come back whole")
	if not marked.get(&"is_broken"):
		fail("the marked prop came back")
	if not other.get(&"is_broken"):
		fail("another arena's crate came back")
	if is_instance_valid(drop):
		fail("the floor drop is still there")
	if BreakableScript._arena_drops.has(&"a"):
		fail("the drop budget was not reset")
	world.get_parent().remove_child(world)
	world.free()


func _make(world: Node, kind: String, arena: StringName, nm: String) -> Node:
	var prop: StaticBody3D = BreakableScript.new()
	prop.set(&"kind", kind)
	prop.set(&"arena_id", arena)
	prop.set(&"use_kit_art", false)
	prop.name = nm
	world.add_child(prop)
	return prop
