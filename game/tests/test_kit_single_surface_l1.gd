extends RefCounted
## #795: the Level 1 wall panels, culvert segments and floor tile are ONE surface each that samples the
## shared kit palette, every instance shares one comic palette material, and the colours on 10 sampled
## faces still match the Zone 1 look the old per-material pieces used (dry_cistern_prop.gd LOOK).

const PIECES: Array[String] = [
	"res://art/env/level1/shaft_panel.glb",
	"res://art/env/level1/culvert_segment_a.glb",
	"res://art/env/level1/culvert_segment_b.glb",
	"res://art/env/level1/dead_field_tile.glb",
	"res://art/env/level1/wall_panel_a.glb",
]
const CisternProp := preload("res://art/env/level1/dry_cistern_prop.gd")
const PALETTE_PATH := "res://art/env/level1/kit_palette.png"
const L1Detail := preload("res://art/env/level1/l1_detail.gd")
const SWATCH_PX := 16
const COLOR_TOLERANCE := 0.02

## 10 faces per piece read from the multi-material glbs before #795: [material, centre, metric UV centre].
const OLD_FACES := {
	"shaft_panel": [
		["concrete_bleached", Vector3(1.98, 7.0667, -0.0267), Vector2(0.0267, -6.0667)],
		["concrete_stained", Vector3(-0.66, 2.1333, -0.05), Vector2(-0.66, -1.1333)],
		["waterline_crust", Vector3(-0.66, 3.24, -0.1), Vector2(-0.66, -2.24)],
		["iron_dark", Vector3(0.9471, 7.6805, -0.0667), Vector2(0.9471, 0.9333)],
		["wood_dead", Vector3(0.8583, 8.6654, -0.065), Vector2(0.8583, -7.6654)],
		["concrete_bleached", Vector3(-1.99, 6.0, -0.0533), Vector2(0.0533, -5.0)],
		["concrete_stained", Vector3(0.66, 2.1333, 0.0), Vector2(0.66, -1.1333)],
		["waterline_crust", Vector3(0.66, 3.24, 0.0), Vector2(0.66, -2.24)],
		["iron_dark", Vector3(0.9902, 1.8236, -0.0667), Vector2(0.0667, -0.8236)],
		["wood_dead", Vector3(-1.0961, 8.2479, -0.065), Vector2(-1.0961, -7.2479)],
	],
	"culvert_segment_a": [
		["concrete_bleached", Vector3(-2.6079, 4.279, -0.66), Vector2(-2.6079, 0.34)],
		["concrete_stained", Vector3(-3.15, 1.7333, -0.66), Vector2(0.66, -0.7333)],
		["waterline_crust", Vector3(-3.11, 2.635, -0.66), Vector2(0.66, -1.635)],
		["iron_dark", Vector3(-3.18, 1.2667, 1.69), Vector2(-3.18, -0.2667)],
		["wood_dead", Vector3(-3.155, 3.3917, 0.3961), Vector2(-3.155, -2.3917)],
		["sand_drift", Vector3(-2.8198, -0.0061, 0.2129), Vector2(-0.2129, 1.0061)],
		["concrete_bleached", Vector3(3.1867, 2.6, -0.66), Vector2(3.1867, 0.34)],
		["concrete_stained", Vector3(3.15, 1.7333, 0.66), Vector2(-0.66, -0.7333)],
		["waterline_crust", Vector3(3.11, 2.635, 0.66), Vector2(-0.66, -1.635)],
		["iron_dark", Vector3(3.16, 1.2667, 1.69), Vector2(3.16, -0.2667)],
	],
	"culvert_segment_b": [
		["concrete_bleached", Vector3(-2.98, 2.5617, 1.8133), Vector2(-1.8133, -1.5617)],
		["concrete_stained", Vector3(-3.15, 1.7333, -0.66), Vector2(0.66, -0.7333)],
		["waterline_crust", Vector3(-3.11, 2.635, -0.66), Vector2(0.66, -1.635)],
		["rust_dull", Vector3(0.0425, 4.5134, -0.8743), Vector2(0.8743, -3.5134)],
		["iron_dark", Vector3(3.16, 2.5333, 1.63), Vector2(3.16, -1.5333)],
		["wood_dead", Vector3(-3.155, 3.2486, -0.4815), Vector2(-3.155, -2.2486)],
		["sand_drift", Vector3(-3.446, 0.0442, 0.6418), Vector2(-3.446, 1.6418)],
		["concrete_bleached", Vector3(2.45, 4.5333, 1.8133), Vector2(-1.8133, -3.5333)],
		["concrete_stained", Vector3(3.15, 1.7333, 0.66), Vector2(-0.66, -0.7333)],
		["waterline_crust", Vector3(3.11, 2.635, 0.66), Vector2(-0.66, -1.635)],
	],
	"dead_field_tile": [
		["waterline_crust", Vector3(-3.7048, 0.3921, 4.8476), Vector2(-4.8476, 0.6079)],
		["rubble_tan", Vector3(-2.0, -0.0333, -6.0), Vector2(-2.0, 1.0333)],
		["wood_dead", Vector3(-4.05, -0.0367, -2.0), Vector2(2.0, 1.0367)],
		["sand_drift", Vector3(-3.7967, 0.1233, 6.0), Vector2(-3.7967, 0.8767)],
		["waterline_crust", Vector3(0.9197, 0.4919, -4.5785), Vector2(0.9197, 0.5081)],
		["rubble_tan", Vector3(2.0, -0.0333, 6.0), Vector2(2.0, 1.0333)],
		["wood_dead", Vector3(0.85, -0.0367, -6.0), Vector2(0.85, 1.0367)],
		["sand_drift", Vector3(0.7967, 0.1233, -6.0), Vector2(0.7967, 0.8767)],
		["waterline_crust", Vector3(3.9196, 0.6084, 1.9007), Vector2(3.9196, 2.9007)],
		["rubble_tan", Vector3(-2.0, 0.0, -2.0), Vector2(-2.0, -1.0)],
	],
	"wall_panel_a": [
		["concrete_stained", Vector3(-1.3667, 0.0167, 0.25), Vector2(-1.3667, 1.25)],
		["concrete_bleached", Vector3(-1.3667, 3.4167, 0.25), Vector2(-1.3667, 1.25)],
		["waterline_crust", Vector3(-1.3367, 3.3467, -0.025), Vector2(-1.3367, 0.975)],
		["iron_dark", Vector3(-0.7407, 1.2593, -0.0067), Vector2(0.0067, -0.2593)],
		["sand_drift", Vector3(-1.3667, 0.0167, -0.0783), Vector2(-1.3667, 0.9217)],
		["concrete_stained", Vector3(1.3667, 0.0167, 0.15), Vector2(1.3667, 1.15)],
		["concrete_bleached", Vector3(1.3667, 3.4167, 0.15), Vector2(1.3667, 1.15)],
		["waterline_crust", Vector3(1.3367, 3.3467, -0.035), Vector2(1.3367, 0.965)],
		["iron_dark", Vector3(-0.8217, 4.0738, -0.0033), Vector2(-0.8217, -3.0738)],
		["sand_drift", Vector3(1.3667, 0.0167, -0.1617), Vector2(1.3667, 0.8383)],
	],
}

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _load_scene(path: String) -> Node:
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
	if bytes.is_empty():
		return null
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_buffer(bytes, path.get_base_dir(), state) != OK:
		return null
	return doc.generate_scene(state)


func _first_mesh(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D:
		return node as MeshInstance3D
	for c: Node in node.get_children():
		var found: MeshInstance3D = _first_mesh(c)
		if found != null:
			return found
	return null


func _close(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) <= COLOR_TOLERANCE and absf(a.g - b.g) <= COLOR_TOLERANCE and absf(a.b - b.b) <= COLOR_TOLERANCE


func test_pieces_have_one_surface_and_one_material() -> void:
	for path: String in PIECES:
		var root: Node = _load_scene(path)
		if root == null:
			fail("%s: could not be loaded" % path)
			continue
		var mi: MeshInstance3D = _first_mesh(root)
		if mi == null or mi.mesh == null:
			fail("%s: has no mesh" % path)
			root.free()
			continue
		if mi.mesh.get_surface_count() != 1:
			fail("%s: has %d surfaces, want exactly 1" % [path, mi.mesh.get_surface_count()])
		else:
			var mat: Material = mi.mesh.surface_get_material(0)
			if mat == null or mat.resource_name != "kit_palette":
				fail("%s: the one surface should use the material 'kit_palette'" % path)
		root.free()


func test_baked_colours_match_the_old_look() -> void:
	var img := Image.load_from_file(PALETTE_PATH)
	if img == null:
		fail("%s: could not be loaded" % PALETTE_PATH)
		return
	if img.get_width() != 256 or img.get_height() != 16:
		fail("kit_palette.png should be 256x16, is %dx%d" % [img.get_width(), img.get_height()])
		return
	var swatches: Array[String] = CisternProp.KIT_SWATCHES
	for path: String in PIECES:
		var root: Node = _load_scene(path)
		if root == null:
			fail("%s: could not be loaded" % path)
			continue
		var mi: MeshInstance3D = _first_mesh(root)
		var arrays: Array = mi.mesh.surface_get_arrays(0)
		var pos: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		if arrays[Mesh.ARRAY_TEX_UV] == null or arrays[Mesh.ARRAY_TEX_UV2] == null:
			fail("%s: needs metric UVs and swatch UV2s" % path)
			root.free()
			continue
		var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var uv2: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
		for sample: Array in OLD_FACES[path.get_file().get_basename()]:
			var mat_name: String = sample[0]
			var found := false
			for f: int in range(0, idx.size(), 3):
				var centre: Vector3 = (pos[idx[f]] + pos[idx[f + 1]] + pos[idx[f + 2]]) / 3.0
				if centre.distance_to(sample[1]) > 0.002:
					continue
				found = true
				var swatch_uv: Vector2 = uv2[idx[f]]
				var swatch: int = int(swatch_uv.x * 256.0 / SWATCH_PX)
				var got: Color = img.get_pixel(int(swatch_uv.x * 256.0), int(swatch_uv.y * 16.0))
				var want: Color = CisternProp.LOOK[mat_name][0]
				if swatch < 0 or swatch >= swatches.size() or swatches[swatch] != mat_name or not _close(got, want):
					fail("%s: the %s face at %s now shows %s" % [path, mat_name, sample[1], got.to_html(false)])
				var metric: Vector2 = (uvs[idx[f]] + uvs[idx[f + 1]] + uvs[idx[f + 2]]) / 3.0
				if metric.distance_to(sample[2]) > 0.01:
					fail("%s: the %s face at %s lost its metric UV (%s, was %s)" % [path, mat_name, sample[1], metric, sample[2]])
				break
			if not found:
				fail("%s: the old %s face at %s is gone" % [path, mat_name, sample[1]])
		root.free()
	# Every swatch holds its LOOK colour across the whole 16x16 cell.
	for i: int in swatches.size():
		var want: Color = CisternProp.LOOK[swatches[i]][0]
		for px: int in [0, SWATCH_PX / 2, SWATCH_PX - 1]:
			if not _close(img.get_pixel(i * SWATCH_PX + px, px), want):
				fail("swatch %d (%s) is not a flat %s" % [i, swatches[i], want.to_html(false)])


## The one material gives each swatch the band and specular its separate material had before.
func test_shared_material_keeps_each_swatch_band_and_specular() -> void:
	var m: ShaderMaterial = CisternProp.kit_material()
	var bands: Variant = m.get_shader_parameter("swatch_band")
	var opts: Variant = m.get_shader_parameter("swatch_opts")
	if bands == null or opts == null:
		fail("the shared material has no per-swatch bands")
		return
	# material -> [band it wore on these pieces, specular]
	var want := {
		"concrete_bleached": ["blocks", 0.12], "concrete_stained": ["blocks", 0.08],
		"waterline_crust": ["plain", 0.1], "rust_dull": ["m_plain", 0.18], "iron_dark": ["m_bolts", 0.22],
		"rubble_tan": ["slab", 0.08], "wood_dead": ["w_vplanks", 0.05], "sand_drift": ["ground", 0.0],
	}
	for i: int in CisternProp.KIT_SWATCHES.size():
		var key: String = CisternProp.KIT_SWATCHES[i]
		var band: Array = L1Detail.BANDS[want[key][0]]
		if not is_equal_approx(bands[i].x, band[1]) or not is_equal_approx(bands[i].y, band[2]):
			fail("%s: wrong trim band, want %s" % [key, want[key][0]])
		if not is_equal_approx(opts[i].z, want[key][1]):
			fail("%s: specular %s, want %s" % [key, opts[i].z, want[key][1]])


func test_pieces_share_one_palette_material() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var mats: Array = []
	for path: String in PIECES:
		var prop: Node3D = CisternProp.new()
		prop.set("glb_path", path)
		tree.root.add_child(prop)
		await tree.process_frame
		var mi: MeshInstance3D = _first_mesh(prop)
		if mi == null:
			fail("%s: dry_cistern_prop built no mesh" % path)
		else:
			mats.append(mi.get_surface_override_material(0))
		tree.root.remove_child(prop)
		prop.free()
	if mats.size() == PIECES.size():
		for m: Variant in mats:
			if m == null or m != mats[0]:
				fail("the pieces should share one palette material instance")
		var sm := mats[0] as ShaderMaterial
		if sm == null or sm.get_shader_parameter("albedo_texture") == null:
			fail("the shared material should be a ShaderMaterial with the palette as albedo_texture")
