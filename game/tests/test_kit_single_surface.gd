extends RefCounted
## #794: every Level 3 shanty stack is ONE surface that samples the shared kit palette, and all three
## stacks (and every instance) share one comic palette material. Colours on 10 sampled faces still
## match the Zone 3 look the old per-material stacks used (bazaar_prop.gd LOOK).

const STACKS: Array[String] = [
	"res://art/env/level3/l3_stack_a.glb",
	"res://art/env/level3/l3_stack_b.glb",
	"res://art/env/level3/l3_stack_c.glb",
]
const BazaarProp := preload("res://art/env/level3/bazaar_prop.gd")
const PALETTE_PATH := "res://art/env/level3/kit_palette.png"
const SWATCH_PX := 16
const COLOR_TOLERANCE := 0.02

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


func test_stacks_have_one_surface_and_one_material() -> void:
	for path: String in STACKS:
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
	var swatches: Array[String] = BazaarProp.KIT_SWATCHES
	for path: String in STACKS:
		var root: Node = _load_scene(path)
		if root == null:
			fail("%s: could not be loaded" % path)
			continue
		var mi: MeshInstance3D = _first_mesh(root)
		var arrays: Array = mi.mesh.surface_get_arrays(0)
		var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		if uvs.is_empty():
			fail("%s: has no UVs into the palette" % path)
			root.free()
			continue
		var faces: int = idx.size() / 3 if not idx.is_empty() else uvs.size() / 3
		var used := {}
		for n: int in 10:
			var face: int = int(float(n) / 10.0 * faces)
			var v: int = idx[face * 3] if not idx.is_empty() else face * 3
			var uv: Vector2 = uvs[v]
			var swatch: int = int(floor(uv.x * 256.0 / SWATCH_PX))
			if swatch < 0 or swatch >= swatches.size():
				fail("%s face %d: UV %s is outside the palette swatches" % [path, face, uv])
				continue
			used[swatch] = true
			var got: Color = img.get_pixel(int(uv.x * 256.0), int(uv.y * 16.0))
			var want: Color = BazaarProp.LOOK[swatches[swatch]]
			if not _close(got, want):
				fail("%s face %d: palette colour %s differs from %s %s" % [path, face, got.to_html(false), swatches[swatch], want.to_html(false)])
		if used.size() < 3:
			fail("%s: 10 sampled faces only touched %d swatches, expected a mix" % [path, used.size()])
		root.free()
	# Every swatch holds its LOOK colour across the whole 16x16 cell.
	for i: int in swatches.size():
		var want: Color = BazaarProp.LOOK[swatches[i]]
		for px: int in [0, SWATCH_PX / 2, SWATCH_PX - 1]:
			if not _close(img.get_pixel(i * SWATCH_PX + px, px), want):
				fail("swatch %d (%s) is not a flat %s" % [i, swatches[i], want.to_html(false)])


func test_three_stacks_share_one_palette_material() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var mats: Array = []
	for path: String in STACKS:
		var prop: Node3D = BazaarProp.new()
		prop.set("glb_path", path)
		tree.root.add_child(prop)
		await tree.process_frame
		var mi: MeshInstance3D = _first_mesh(prop)
		if mi == null:
			fail("%s: BazaarProp built no mesh" % path)
		else:
			mats.append(mi.get_surface_override_material(0))
		tree.root.remove_child(prop)
		prop.free()
	if mats.size() == STACKS.size():
		for m: Variant in mats:
			if m == null or m != mats[0]:
				fail("the three stacks should share one palette material instance")
		var sm := mats[0] as ShaderMaterial
		if sm == null or sm.get_shader_parameter("albedo_texture") == null:
			fail("the shared stack material should be a ShaderMaterial with the palette as albedo_texture")


## The Shanty Overpass batches its wall stacks by copying bazaar_prop's surface overrides onto a MultiMesh
## mesh (l3_stack_batch.gd); a surface without one renders as unpainted default material.
func test_batched_stacks_keep_their_materials() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var batch: Node3D = load("res://levels/level3/l3_stack_batch.gd").new()
	for path: String in STACKS:
		var prop: Node3D = BazaarProp.new()
		prop.set("glb_path", path)
		batch.add_child(prop)
	tree.root.add_child(batch)
	await tree.process_frame
	var checked: int = 0
	for n: Node in batch.find_children("*", "MultiMeshInstance3D", true, false):
		if n.name == &"InkHull":
			continue
		var mesh: Mesh = (n as MultiMeshInstance3D).multimesh.mesh
		for s: int in mesh.get_surface_count():
			checked += 1
			if mesh.surface_get_material(s) == null:
				fail("%s surface %d: batched stack has no material" % [n.name, s])
	if checked == 0:
		fail("the batch built no stack meshes")
	tree.root.remove_child(batch)
	batch.free()
