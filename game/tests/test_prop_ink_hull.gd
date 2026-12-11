extends RefCounted
## #793: kit props draw their ink outline as a child mesh that disappears past 35 m, not as a
## `next_pass` on every surface; small scatter has no outline at all; breakable props keep theirs.

const CisternProp := preload("res://art/env/level1/dry_cistern_prop.gd")
const BazaarProp := preload("res://art/env/level3/bazaar_prop.gd")
const BreakableProp := preload("res://art/props/breakables/breakable_prop.gd")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_large_prop_has_one_hull_child_and_no_next_pass() -> void:
	var cistern := await _load(CisternProp, {"glb_path": "res://art/env/level1/cliff_face_a.glb"})
	_check_hulled(cistern, "cistern cliff_face_a")
	var bazaar := await _load(BazaarProp, {"glb_path": "res://art/env/level3/l3_facade_a.glb"})
	_check_hulled(bazaar, "bazaar facade_a")


func test_scatter_piece_has_no_hull() -> void:
	var scatter := await _load(CisternProp, {"glb_path": "res://art/env/level1/floor_scatter_a.glb"})
	if _meshes(scatter).is_empty():
		fail("floor_scatter_a loaded no meshes")
	if not _hulls(scatter).is_empty():
		fail("floor_scatter_a got an ink hull")
	for mi: MeshInstance3D in _meshes(scatter):
		if _has_next_pass(mi):
			fail("floor_scatter_a keeps a next_pass ink")
	var laundry := await _load(BazaarProp, {"glb_path": "res://art/env/level3/l3_laundry_8.glb"})
	if not _hulls(laundry).is_empty():
		fail("laundry got an ink hull")


func test_breakable_props_keep_their_hull() -> void:
	var crate := await _load(BreakableProp, {"kind": "crate"})
	_check_hulled(crate, "breakable crate")
	var broken := await _load(BreakableProp, {"kind": "crate", "broken": true})
	_check_hulled(broken, "breakable crate_broken")
	var flat := await _load(BreakableProp, {"kind": "crate", "outline": false})
	if not _hulls(flat).is_empty():
		fail("outline=false still adds a hull")


func _check_hulled(prop: Node, label: String) -> void:
	var meshes := _meshes(prop)
	if meshes.is_empty():
		fail("%s: no meshes loaded" % label)
		return
	var hulls := _hulls(prop)
	if hulls.is_empty():
		fail("%s: no InkHull child" % label)
		return
	for mi: MeshInstance3D in meshes:
		if _has_next_pass(mi):
			fail("%s: surface still has a next_pass ink" % label)
	for h: MultiMeshInstance3D in hulls:
		var src := h.get_parent() as MeshInstance3D
		if not is_equal_approx(h.visibility_range_end, 35.0):
			fail("%s: hull visibility_range_end %.1f, want 35" % [label, h.visibility_range_end])
		if not is_equal_approx(h.visibility_range_end_margin, 3.0):
			fail("%s: hull margin %.1f, want 3" % [label, h.visibility_range_end_margin])
		if h.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			fail("%s: hull casts shadows" % label)
		if h.material_override == null:
			fail("%s: hull has no material_override" % label)
		if src.mesh.get_surface_count() == h.multimesh.mesh.get_surface_count() and h.multimesh.mesh != src.mesh:
			fail("%s: hull does not share the mesh" % label)
		var count := 0
		for c: Node in src.get_children():
			if c.name == &"InkHull":
				count += 1
		if count != 1:
			fail("%s: %d hulls on one mesh, want 1" % [label, count])


func _has_next_pass(mi: MeshInstance3D) -> bool:
	for s: int in mi.mesh.get_surface_count():
		var m: Material = mi.get_surface_override_material(s)
		if m != null and m.next_pass != null:
			return true
	return false


func _meshes(prop: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for n: Node in prop.find_children("*", "MeshInstance3D", true, false):
		if n.name != &"InkHull":
			out.append(n as MeshInstance3D)
	return out


func _hulls(prop: Node) -> Array[MultiMeshInstance3D]:
	var out: Array[MultiMeshInstance3D] = []
	for n: Node in prop.find_children("InkHull", "MultiMeshInstance3D", true, false):
		out.append(n as MultiMeshInstance3D)
	return out


func _load(script: GDScript, props: Dictionary) -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	var prop: Node3D = script.new()
	for k: String in props:
		prop.set(k, props[k])
	tree.root.add_child(prop)
	await tree.process_frame
	return prop
