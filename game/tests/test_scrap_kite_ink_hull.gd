extends RefCounted
## #1234: the Kite's one skinned ink outline covers every shown part and drops a hidden one.

const VisualScript := preload("res://enemies/scrap_kite/scrap_kite_visual.gd")

var _failed: Array[String] = []


func fail(message: String) -> void:
	_failed.append(message)


func _hull_indices(hull: MeshInstance3D) -> int:
	return (hull.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size()


func _part_indices(visual: ScrapKiteVisual) -> int:
	var total: int = 0
	for part_name: String in VisualScript.PART_NAMES:
		var part := visual.get_model().find_child(part_name, true, false) as MeshInstance3D
		if not part.visible:
			continue
		for s: int in part.mesh.get_surface_count():
			total += (part.mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX] as PackedInt32Array).size()
	return total


func test_one_hull_follows_the_shown_parts() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var holder := Node3D.new()
	tree.root.add_child(holder)
	var visual: ScrapKiteVisual = VisualScript.new()
	holder.add_child(visual)
	await tree.process_frame
	var hull := visual.get_model().find_child("InkHull", true, false) as MeshInstance3D
	if hull == null or hull.skin == null:
		fail("the Kite must outline its parts with one skinned InkHull")
		holder.queue_free()
		return
	if _hull_indices(hull) != _part_indices(visual):
		fail("the hull must cover every part")
	var whole: int = _hull_indices(hull)
	visual.set_harpoon_visible(false)
	if _hull_indices(hull) >= whole or _hull_indices(hull) != _part_indices(visual):
		fail("a thrown harpoon must lose its outline")
	visual.set_harpoon_visible(true)
	if _hull_indices(hull) != whole:
		fail("the reeled-in harpoon must get its outline back")
	visual.burst_core()
	if _hull_indices(hull) >= whole or _hull_indices(hull) != _part_indices(visual):
		fail("a burst core must lose the intact core's outline")
	holder.queue_free()
