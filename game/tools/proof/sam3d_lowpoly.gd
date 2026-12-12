extends SceneTree
## #928: low-poly copies of the SAM 3D anchor, hatch and vent for the gameplay props.
## The lifts are 5,800 triangles each; a level places up to 20 grapple anchors, which pushed four
## arenas and four levels over test_perf_budget. This keeps each lift's vertices, UVs and comic
## material and swaps its index list for one of Godot's own LOD index lists (meshoptimizer, the same
## simplifier the importer uses for distance LODs), then drops unused vertices.
## Run from the repo root:  godot --headless --path game -s res://tools/proof/sam3d_lowpoly.gd
## The mesh keeps meta `sam3d_source` (the lift's name) so tests can tell which model it came from.

## lift name -> [output scene, LOD index (0 = half the triangles, 1 = a quarter, 2 = an eighth)]
const JOBS := {
	"grapple_anchor": ["res://levels/props/grapple_point_anchor.tscn", 2],
	"hatch": ["res://systems/secret/secret_hatch_model.tscn", 0],
	"sealed_vent": ["res://systems/secret/secret_vent_model.tscn", 0],
}
const PER_VERTEX := [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_COLOR,
	Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]


func _init() -> void:
	for lift: String in JOBS:
		var job: Array = JOBS[lift]
		_make(lift, str(job[0]), int(job[1]))
	quit()


func _make(lift: String, out_path: String, lod: int) -> void:
	var src: Node = (load("res://art/props/sam3d/%s.tscn" % lift) as PackedScene).instantiate()
	var mi: MeshInstance3D = src.find_children("*", "MeshInstance3D", true, false)[0]
	# The mesh's transform inside the lift scene: product from the root (exclusive) down to the mesh.
	var xf := Transform3D.IDENTITY
	var chain: Array[Node3D] = []
	var n: Node = mi
	while n != src:
		chain.push_front(n as Node3D)
		n = n.get_parent()
	for c: Node3D in chain:
		xf = xf * c.transform
	var am: ArrayMesh = mi.mesh
	var arrays: Array = am.surface_get_arrays(0)
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
	im.generate_lods(25.0, 60.0, [])
	var idx: PackedInt32Array = im.get_surface_lod_indices(0, lod)
	# Keep only the vertices the reduced index list uses.
	var remap := {}
	var new_idx := PackedInt32Array()
	var order: Array[int] = []
	for i: int in idx:
		if not remap.has(i):
			remap[i] = order.size()
			order.append(i)
		new_idx.append(int(remap[i]))
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	for a: int in PER_VERTEX:
		if arrays[a] == null:
			continue
		var width: int = 4 if a == Mesh.ARRAY_TANGENT else 1
		var src_arr = arrays[a]
		var dst = src_arr.duplicate()
		dst.resize(order.size() * width)
		for k: int in order.size():
			for w: int in width:
				dst[k * width + w] = src_arr[order[k] * width + w]
		out[a] = dst
	out[Mesh.ARRAY_INDEX] = new_idx
	var low := ArrayMesh.new()
	low.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	low.resource_name = lift + "_low"
	low.set_meta(&"sam3d_source", lift)
	var root := Node3D.new()
	root.name = src.name
	var low_mi := MeshInstance3D.new()
	low_mi.name = mi.name
	low_mi.transform = xf
	low_mi.mesh = low
	low_mi.set_surface_override_material(0, mi.get_active_material(0))
	root.add_child(low_mi)
	low_mi.owner = root
	var packed := PackedScene.new()
	packed.pack(root)
	var err: int = ResourceSaver.save(packed, out_path)
	print("%s: %d -> %d triangles, %d -> %d vertices, saved %s (%s)" % [lift, arrays[Mesh.ARRAY_INDEX].size() / 3,
		new_idx.size() / 3, (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size(), order.size(), out_path, error_string(err)])
	root.free()
	src.free()
