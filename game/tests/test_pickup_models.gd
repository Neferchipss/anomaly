extends RefCounted
## #859: the five consumable pickups show modelled low-poly props, not stacked BoxMesh primitives.

const MAX_TRIS := 1500
const MODELS := {
	"res://pickups/health_small.tscn": "res://art/pickups/health_small.glb",
	"res://pickups/health_large.tscn": "res://art/pickups/health_large.glb",
	"res://pickups/ammo_rifle_pickup.tscn": "res://art/pickups/ammo_rifle.glb",
	"res://pickups/ammo_volley_pickup.tscn": "res://art/pickups/ammo_volley.glb",
	"res://pickups/satchel_pickup.tscn": "res://art/pickups/satchel.glb",
}

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _meshes(n: Node, out: Array[MeshInstance3D]) -> void:
	if n is MeshInstance3D:
		out.append(n)
	for c: Node in n.get_children():
		_meshes(c, out)


func test_glbs_load_with_one_surface_within_triangle_budget() -> void:
	for scene_path: String in MODELS:
		var glb_path: String = MODELS[scene_path]
		var packed := load(glb_path) as PackedScene
		if packed == null:
			fail("%s does not load" % glb_path)
			continue
		var root: Node = packed.instantiate()
		var meshes: Array[MeshInstance3D] = []
		_meshes(root, meshes)
		if meshes.size() != 1:
			fail("%s should hold one mesh, has %d" % [glb_path, meshes.size()])
		var tris := 0
		for mi: MeshInstance3D in meshes:
			if mi.mesh.get_surface_count() != 1:
				fail("%s should be one surface, has %d" % [glb_path, mi.mesh.get_surface_count()])
			for s: int in mi.mesh.get_surface_count():
				var arrays: Array = mi.mesh.surface_get_arrays(s)
				var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
				tris += (idx.size() if idx.size() > 0 else (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
		if tris <= 0 or tris > MAX_TRIS:
			fail("%s has %d tris (limit %d)" % [glb_path, tris, MAX_TRIS])
		root.free()


func test_scenes_show_the_glb_and_have_no_box_mesh() -> void:
	for scene_path: String in MODELS:
		var inst: Node = (load(scene_path) as PackedScene).instantiate()
		var visual: Node = inst.get_node_or_null(^"Visual")
		if visual == null:
			fail("%s lost its Visual node" % scene_path)
			inst.free()
			continue
		var meshes: Array[MeshInstance3D] = []
		_meshes(inst, meshes)
		var model_meshes := 0
		for mi: MeshInstance3D in meshes:
			if mi.mesh is BoxMesh:
				fail("%s still has a BoxMesh (%s)" % [scene_path, mi.name])
			if visual.is_ancestor_of(mi):
				model_meshes += 1
				if mi.get_surface_override_material_count() == 0 and mi.material_override == null:
					fail("%s model has no material" % scene_path)
		if model_meshes != 1:
			fail("%s Visual should hold exactly the one modelled mesh, has %d" % [scene_path, model_meshes])
		if inst.get_node_or_null(^"CollisionShape3D") == null or inst.get_node_or_null(^"BaseRing") == null:
			fail("%s lost its collision shape or base ring" % scene_path)
		inst.free()


func test_models_read_at_pickup_size() -> void:
	# Each prop sits inside the pickup radius and is big enough to read at 15 m (about 0.4 m or more).
	for scene_path: String in MODELS:
		var inst: Node = (load(scene_path) as PackedScene).instantiate()
		var meshes: Array[MeshInstance3D] = []
		_meshes(inst.get_node(^"Visual"), meshes)
		var size: Vector3 = meshes[0].get_aabb().size
		if size.length() < 0.55 or size.length() > 1.3:
			fail("%s model size %s is off" % [scene_path, size])
		inst.free()
