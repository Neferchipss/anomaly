extends RefCounted
## #1238: Level 1 draws each ink outline as ONE surface (one hull pass), on the same props as before.

const LEVEL := "res://levels/level1/level_1.tscn"
const CisternProp := preload("res://art/env/level1/dry_cistern_prop.gd")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_every_level_1_hull_is_one_surface_with_all_its_triangles() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	# What a multi-surface kit prop outlines on its own: the merge must lose none of it.
	var lone: Node3D = CisternProp.new()
	lone.set("glb_path", "res://art/env/level1/wall_panel_a.glb")
	tree.root.add_child(lone)
	await tree.process_frame
	var want: int = 0
	for h: Node in lone.find_children("InkHull", "MultiMeshInstance3D", true, false):
		want += (h as MultiMeshInstance3D).multimesh.mesh.get_faces().size() / 3
	tree.root.remove_child(lone)
	lone.free()

	var level: Node = (load(LEVEL) as PackedScene).instantiate()
	tree.root.add_child(level)
	await tree.process_frame
	var hulls: Array[Node] = level.find_children("InkHull", "MultiMeshInstance3D", true, false)
	if hulls.size() < 300:
		fail("only %d hulls in Level 1: props lost their outline" % hulls.size())
	var panels: int = 0
	for n: Node in hulls:
		var h := n as MultiMeshInstance3D
		var mesh: Mesh = h.multimesh.mesh
		if mesh.get_surface_count() != 1:
			fail("%s: hull has %d surfaces, want 1" % [level.get_path_to(h), mesh.get_surface_count()])
			break
		if String(h.get_parent().name) == "wall_panel_a":
			panels += 1
			if mesh.get_faces().size() / 3 != want:
				fail("wall_panel_a hull has %d triangles, want %d" % [mesh.get_faces().size() / 3, want])
				break
	if panels == 0:
		fail("no wall_panel_a hull found in Level 1")
	tree.root.remove_child(level)
	level.free()
