extends Node3D
## Many copies of one Slanted Bazaar kit piece drawn as a few MultiMeshes (#1051). A `bazaar_prop` costs one draw
## per surface plus one for its ink hull; two hundred wall stacks cost five thousand draw items. This node loads
## the piece's `.glb` once, restyles it exactly as `bazaar_prop.gd` does, and draws `transforms` (in this node's
## space) in z-bands of CHUNK_M metres: one MultiMesh per band, plus one ink-hull MultiMesh per band that keeps
## the 35 m distance cull (InkHull). The hull is a single merged surface, so a band costs surfaces + 1 draws.
## Visual only: no collision is created.

const PROP := preload("res://art/env/level3/bazaar_prop.gd")
const CHUNK_M := 30.0

@export_file("*.glb") var glb_path: String = ""
## One entry per copy, in this node's space.
@export var transforms: Array[Transform3D] = []
## Big shapes (walls, stacks) keep casting into the sun's shadow map; small litter does not.
@export var casts_shadow: bool = true

static var _sources: Dictionary = {}


func _ready() -> void:
	if glb_path.is_empty() or transforms.is_empty() or get_child_count() > 0:
		return
	var src: Dictionary = _source(glb_path)
	if src.is_empty():
		push_error("bazaar_batch: failed to load %s" % glb_path)
		return
	var bands := {}
	for t: Transform3D in transforms:
		var band: int = int(floor(t.origin.z / CHUNK_M))
		if not bands.has(band):
			bands[band] = [] as Array[Transform3D]
		(bands[band] as Array[Transform3D]).append(t * (src["xf"] as Transform3D))
	var keys: Array = bands.keys()
	keys.sort()
	for band: int in keys:
		var chunk := Node3D.new()
		chunk.name = "Band%d" % band
		add_child(chunk)
		var list: Array[Transform3D] = bands[band]
		var body := MultiMeshInstance3D.new()
		body.name = "Pieces"
		body.multimesh = _multimesh(src["mesh"] as Mesh, list)
		if not casts_shadow:
			body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		chunk.add_child(body)
		if src["hull"] != null:
			var hull := MultiMeshInstance3D.new()
			hull.name = InkHull.HULL_NAME
			hull.multimesh = _multimesh(src["hull"] as Mesh, list)
			hull.material_override = InkHull.ink_material(PROP.OUTLINE_GROW_M)
			hull.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			hull.visibility_range_end = InkHull.RANGE_END_M
			hull.visibility_range_end_margin = InkHull.RANGE_MARGIN_M
			hull.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
			chunk.add_child(hull)


static func _multimesh(mesh: Mesh, list: Array[Transform3D]) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = list.size()
	for i: int in list.size():
		mm.set_instance_transform(i, list[i])
	return mm


## {"mesh": restyled mesh, "hull": one-surface outline mesh or null, "xf": the mesh's transform in the glb}.
static func _source(path: String) -> Dictionary:
	if _sources.has(path):
		return _sources[path]
	var root: Node = PROP._instantiate_glb(path)
	if root == null:
		return {}
	var found: Array[Node] = root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D:
		found.push_front(root)
	var out := {}
	for n: Node in found:
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		var xf := Transform3D.IDENTITY
		var cur: Node = mi
		while cur != null and cur != root:
			xf = (cur as Node3D).transform * xf
			cur = cur.get_parent()
		var mesh: ArrayMesh = mi.mesh.duplicate() as ArrayMesh
		var keys: Array[String] = []
		for s: int in mesh.get_surface_count():
			var src_mat: Material = mesh.surface_get_material(s)
			var key: String = src_mat.resource_name if src_mat != null else ""
			keys.append(key)
		var hull: Mesh = _merged_hull(mesh, keys)
		for s: int in mesh.get_surface_count():
			mesh.surface_set_material(s, PROP._material_for(keys[s]))
		out = {"mesh": mesh, "hull": hull, "xf": xf}
		break
	root.free()
	if not out.is_empty():
		_sources[path] = out
	return out


## Every outlined surface (not `_nl` flat paint) folded into one surface: one hull draw per band.
static func _merged_hull(src: Mesh, keys: Array[String]) -> Mesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var idx := PackedInt32Array()
	for s: int in src.get_surface_count():
		if keys[s].ends_with("_nl"):
			continue
		var a: Array = src.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var base: int = verts.size()
		verts.append_array(v)
		norms.append_array(a[Mesh.ARRAY_NORMAL])
		var ind: Variant = a[Mesh.ARRAY_INDEX]
		if ind is PackedInt32Array and (ind as PackedInt32Array).size() > 0:
			for i: int in (ind as PackedInt32Array):
				idx.append(base + i)
		else:
			for i: int in v.size():
				idx.append(base + i)
	if verts.is_empty():
		return null
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_INDEX] = idx
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out
