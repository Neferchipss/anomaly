extends RefCounted
## #781: a Slanted Bazaar prop stops drawing when it is far (its size class range), and a chunk of batched
## shanty stacks is hidden past 120 m.

const BazaarProp := preload("res://art/env/level3/bazaar_prop.gd")
const StackBatch := preload("res://levels/level3/l3_stack_batch.gd")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_bazaar_prop_meshes_have_a_visibility_range() -> void:
	var prop: Node3D = BazaarProp.new()
	prop.set(&"glb_path", "res://art/env/level3/l3_chute_tarp.glb")
	var tree := Engine.get_main_loop() as SceneTree
	tree.root.add_child(prop)
	await tree.process_frame
	var checked := 0
	for n: Node in prop.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		checked += 1
		if mi.visibility_range_end <= 0.0:
			fail("prop mesh %s has no visibility range" % mi.name)
	if checked == 0:
		fail("chute tarp loaded no meshes")
	prop.free()


func test_stack_chunk_is_hidden_past_120_m() -> void:
	var batch: Node3D = StackBatch.new()
	var stack: Node3D = BazaarProp.new()
	stack.set(&"glb_path", "res://art/env/level3/l3_stack_a.glb")
	batch.add_child(stack)
	var tree := Engine.get_main_loop() as SceneTree
	tree.root.add_child(batch)
	await tree.process_frame
	var checked := 0
	for n: Node in batch.get_children():
		var inst := n as MultiMeshInstance3D
		if inst == null:
			continue
		checked += 1
		# 120 m to the near stacks: the range is measured to the chunk centre, so half a 60 m chunk on top.
		if not is_equal_approx(inst.visibility_range_end, 120.0 + 30.0):
			fail("stack chunk %s range %.1f, want 150" % [inst.name, inst.visibility_range_end])
	if checked == 0:
		fail("no stack chunk was built")
	batch.free()
