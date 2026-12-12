extends RefCounted
## #1058: the Level 3 decals (about 8 per arena, painted palette only) and the fabric / tin bands on the stalls,
## awnings and market props that #1057 wired into the kit.

const L3Decals := preload("res://art/env/level3/l3_decals.gd")
const L3Detail := preload("res://art/env/level3/l3_detail.gd")

const RESERVED := {
	"amber": Color("ffb21f"), "cyan": Color("36f0ff"), "red": Color("ff2d3a"), "acid green": Color("9dff4a"),
}
## RGB distance (0-255 scale) under which a painted pixel would read as a gameplay signal colour.
const RESERVED_NEAR := 50.0

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_awnings_and_cloth_wear_the_fabric_sheet() -> void:
	for mat: String in ["bz_tarp", "bz_tarp_ochre", "bz_tarp_teal", "bz_cloth_a", "bz_cloth_b", "bz_cloth_c"]:
		var band: String = L3Detail.prop_band("l3_op_stall_a", mat)
		if band.is_empty() or str(L3Detail.BANDS[band][0]) != "l3_trim_fabric":
			fail("%s should be on the fabric sheet, got '%s'" % [mat, band])
	for mat: String in ["bz_plank", "bz_plank_dark", "bz_corr", "bz_corr_teal", "bz_rust"]:
		var band: String = L3Detail.prop_band("l3_cart_a", mat)
		if band.is_empty() or str(L3Detail.BANDS[band][0]) != "l3_trim_tin_wood":
			fail("%s should be on the tin and wood sheet, got '%s'" % [mat, band])


func test_decals_are_placed_in_both_arenas() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for which: String in ["a1", "a2"]:
		var rows: Array = L3Decals.rows(which)
		if rows.size() < 7 or rows.size() > 10:
			fail("%s has %d decals, wanted about 8" % [which, rows.size()])
		for r: Array in rows:
			if not ResourceLoader.exists(L3Decals.DIR % r[0]):
				fail("%s: missing decal image %s" % [which, r[0]])
	for n: String in ["res://levels/level3/l3_a1_slanted_bazaar.tscn", "res://levels/level3/l3_a2_overpass_plaza.tscn"]:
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
				fail("%s: only %d Decal nodes" % [n, count])
		root.queue_free()


func test_decals_never_use_reserved_colours() -> void:
	var seen := {}
	for which: String in ["a1", "a2"]:
		for r: Array in L3Decals.rows(which):
			seen[r[0]] = true
	for decal_name: String in seen:
		var img := Image.load_from_file(ProjectSettings.globalize_path(L3Decals.DIR % decal_name))
		if img == null:
			fail("cannot read decal %s" % decal_name)
			continue
		var opaque := 0
		var hits := {}
		for y in range(0, img.get_height(), 2):
			for x in range(0, img.get_width(), 2):
				var c: Color = img.get_pixel(x, y)
				if c.a < 0.5:
					continue
				opaque += 1
				for k: String in RESERVED:
					var rc: Color = RESERVED[k]
					var d: float = Vector3(c.r - rc.r, c.g - rc.g, c.b - rc.b).length() * 255.0
					if d < RESERVED_NEAR:
						hits[k] = int(hits.get(k, 0)) + 1
		for k: String in hits:
			if float(hits[k]) > 0.005 * float(maxi(opaque, 1)):
				fail("decal %s has %d pixels near reserved %s" % [decal_name, hits[k], k])
