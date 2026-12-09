extends RefCounted
## base08 kit (#439): every piece scene loads, holds its mesh with the kit material, and has the collision
## the README promises. The catalogue instantiates every piece.

const KIT_DIR := "res://art/env/kit_base08/"
const EXPECTED_PIECES := 151

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _piece_paths() -> Array[String]:
	var out: Array[String] = []
	for f: String in DirAccess.get_files_at(KIT_DIR):
		if f.begins_with("b08_") and f.ends_with(".tscn"):
			out.append(KIT_DIR + f)
	out.sort()
	return out


func _find_meshes(n: Node, acc: Array[MeshInstance3D]) -> void:
	if n is MeshInstance3D:
		acc.append(n as MeshInstance3D)
	for c: Node in n.get_children():
		_find_meshes(c, acc)


func test_every_piece_scene_instantiates_with_mesh_and_material() -> void:
	var paths := _piece_paths()
	if paths.size() != EXPECTED_PIECES:
		fail("expected %d piece scenes, found %d" % [EXPECTED_PIECES, paths.size()])
	for p: String in paths:
		var packed := load(p) as PackedScene
		if packed == null:
			fail("%s does not load" % p)
			continue
		var inst := packed.instantiate()
		if not (inst is StaticBody3D):
			fail("%s root is not a StaticBody3D" % p)
		var meshes: Array[MeshInstance3D] = []
		_find_meshes(inst, meshes)
		if meshes.is_empty() or meshes[0].mesh == null:
			fail("%s has no mesh" % p)
		elif not (meshes[0].material_override is ShaderMaterial):
			fail("%s mesh has no kit material" % p)
		else:
			var aabb := meshes[0].mesh.get_aabb()
			if absf(aabb.position.y) > 0.01:
				fail("%s origin is not at the base (aabb y %.3f)" % [p, aabb.position.y])
		var shapes := 0
		for c: Node in inst.get_children():
			if c is CollisionShape3D and (c as CollisionShape3D).shape != null:
				shapes += 1
		if shapes == 0 and (inst as CollisionObject3D).collision_layer != 0:
			fail("%s has neither collision nor the no-collision flag" % p)
		inst.free()


func test_trim_materials_use_the_kit_textures() -> void:
	for m: String in ["b08_trim", "b08_trim_orange"]:
		var mat := load(KIT_DIR + m + ".tres") as ShaderMaterial
		if mat == null:
			fail("%s.tres missing" % m)
			continue
		if mat.get_shader_parameter("albedo_texture") == null:
			fail("%s has no albedo texture" % m)
		if mat.get_shader_parameter("normal_texture") == null:
			fail("%s has no trim normal map" % m)


func test_catalogue_places_every_piece() -> void:
	var packed := load(KIT_DIR + "kit_base08_catalogue.tscn") as PackedScene
	if packed == null:
		fail("catalogue does not load")
		return
	var root := packed.instantiate()
	var count := 0
	for row: Node in root.get_children():
		for c: Node in row.get_children():
			if String(c.name).begins_with("b08_"):
				count += 1
	if count != EXPECTED_PIECES:
		fail("catalogue holds %d pieces, expected %d" % [count, EXPECTED_PIECES])
	root.free()
