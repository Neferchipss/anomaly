extends RefCounted
## Task #856: the Slanted Bazaar frontage uses all three facades, and facade C costs
## no more draw surfaces than the A/B copies it replaced.

const SCENE_PATH := "res://levels/level3/l3_a1_slanted_bazaar.tscn"
const FACADE_PREFIX := "res://art/env/level3/l3_facade_"
## Facade surfaces before C was placed: 10 x A (11 surfaces) + 8 x B (16 surfaces).
const OLD_FACADE_SURFACES := 238
const FACADE_SLOTS := 18

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_all_three_facades_without_extra_surfaces() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene := (load(SCENE_PATH) as PackedScene).instantiate() as Node3D
	tree.root.add_child(scene)
	await tree.process_frame

	var counts: Dictionary = {"a": 0, "b": 0, "c": 0}
	var surfaces: int = 0
	for shell: Node in scene.get_node("Geometry/Buildings").find_children("Facade*", "Node3D", true, false):
		var path: String = shell.get("glb_path")
		if not path.begins_with(FACADE_PREFIX):
			continue
		counts[path.trim_prefix(FACADE_PREFIX).trim_suffix(".glb")] += 1
		var own: int = 0
		for mi: Node in shell.find_children("*", "MeshInstance3D", true, false):
			own += (mi as MeshInstance3D).mesh.get_surface_count()
		if own == 0:
			fail("%s/%s loaded no mesh" % [shell.get_parent().name, shell.name])
		surfaces += own

	if counts["c"] < 4 or counts["c"] > 6:
		fail("expected 4-6 facade C, got %d" % counts["c"])
	if counts["a"] == 0 or counts["b"] == 0:
		fail("facades A and B must stay: %s" % counts)
	if counts["a"] + counts["b"] + counts["c"] != FACADE_SLOTS:
		fail("expected %d facades, got %s" % [FACADE_SLOTS, counts])
	if surfaces > OLD_FACADE_SURFACES:
		fail("facade surfaces rose from %d to %d" % [OLD_FACADE_SURFACES, surfaces])

	tree.root.remove_child(scene)
	scene.free()
