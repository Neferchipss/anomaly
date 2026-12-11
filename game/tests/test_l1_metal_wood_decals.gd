extends RefCounted
## #965: metal and wood trim bands on the Level 1 kit pieces, and the sliced decals placed in both arenas.

const L1Detail := preload("res://art/env/level1/l1_detail.gd")
const L1Decals := preload("res://art/env/level1/l1_decals.gd")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_cistern_metal_and_wood_bands() -> void:
	var cases := [
		["pipe_run_straight", "iron_dark", "m_pipe"],
		["pipe_run_elbow", "rust_dull", "m_pipe"],
		["drain_grate", "iron_dark", "m_tread"],
		["pump_head_broken", "iron_dark", "m_plates"],
		["sluice_gate_stuck", "iron_dark", "m_plates"],
		["fence_posts_run", "wood_dead", "w_vplanks"],
		["dead_tree_a", "wood_dead", "w_log"],
	]
	for c: Array in cases:
		var got: String = L1Detail.cistern_band(c[0], c[1])
		if got != c[2]:
			fail("cistern_band(%s, %s) = '%s', wanted '%s'" % [c[0], c[1], got, c[2]])
	if L1Detail.cistern_band("wall_panel_a", "concrete_stained") != "blocks":
		fail("masonry bands from #964 must stay")


func test_windmill_metal_and_wood_bands() -> void:
	var cases := [
		["wb_pipe_run", "wb_iron", "m_pipe"],
		["wb_wall_bay_a", "wb_iron", "m_corrug"],
		["wb_tank_high", "wb_steel", "m_plates"],
		["wb_fence", "wb_wood", "w_vplanks"],
		["wb_crates", "wb_wood", "w_hplanks"],
		["wb_mill_tower", "wb_wood", "w_hplanks"],
	]
	for c: Array in cases:
		var got: String = L1Detail.windmill_band(c[0], c[1])
		if got != c[2]:
			fail("windmill_band(%s, %s) = '%s', wanted '%s'" % [c[0], c[1], got, c[2]])


func test_every_band_points_at_a_real_sheet() -> void:
	for id: String in L1Detail.BANDS:
		var b: Array = L1Detail.BANDS[id]
		if not ResourceLoader.exists(L1Detail.TEX_DIR + b[0] + ".png"):
			fail("band %s: missing sheet %s" % [id, b[0]])
		if float(b[2]) <= float(b[1]) or float(b[2]) > 1024.0:
			fail("band %s: bad pixel rows" % id)


func test_decals_are_placed_in_both_arenas() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for which: String in ["a1", "a2"]:
		var rows: Array = L1Decals.rows(which)
		if rows.size() < 7 or rows.size() > 10:
			fail("%s has %d decals, wanted about 8" % [which, rows.size()])
		for r: Array in rows:
			if not ResourceLoader.exists(L1Decals.DIR % r[0]):
				fail("%s: missing decal image %s" % [which, r[0]])
	for n: String in ["res://art/env/level1/l1_detail_proof_a1.tscn", "res://art/env/level1/l1_detail_proof_a2.tscn"]:
		var scene := load(n) as PackedScene
		var root: Node = scene.instantiate()
		tree.root.add_child(root)
		await tree.process_frame
		await tree.process_frame
		var holder: Node = root.find_child("Decals", true, false)
		if holder == null:
			fail("%s has no Decals node" % n)
		else:
			var count := 0
			for c: Node in holder.get_children():
				if c is Decal:
					count += 1
					if (c as Decal).texture_albedo == null:
						fail("%s: %s has no albedo" % [n, c.name])
			if count < 7:
				fail("%s: only %d Decal nodes (children %d, script %s)" % [n, count, holder.get_child_count(), str(holder.get_script())])
		root.queue_free()
