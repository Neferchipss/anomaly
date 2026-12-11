extends RefCounted
## Enemy textures stay cheap (#784, perf audit finding 4): every texture import under art/enemies/ is VRAM
## compressed, the non-boss ones are at most 1024 px once imported, and no non-boss enemy model binds a
## normal or ORM map (the comic shader reads albedo only; the PNGs stay in the repo as source art).

const ENEMY_ART := "res://art/enemies"
const BOSS_ART := "res://art/enemies/boss"
const MAX_SIDE := 1024

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_enemy_texture_imports_are_compressed_and_sized() -> void:
	var imports: Array[String] = []
	_collect(ENEMY_ART, ".png.import", imports)
	if imports.is_empty():
		fail("no texture imports found under %s" % ENEMY_ART)
	for imp: String in imports:
		var cfg := ConfigFile.new()
		if cfg.load(imp) != OK:
			fail("%s: could not parse" % imp)
			continue
		if int(cfg.get_value("params", "compress/mode", 0)) != 2:
			fail("%s: compress/mode must be 2 (VRAM Compressed)" % imp)
		if not bool(cfg.get_value("params", "mipmaps/generate", false)):
			fail("%s: mipmaps/generate must be true" % imp)
		if imp.begins_with(BOSS_ART):
			continue
		var side: int = _effective_side(imp.trim_suffix(".import"), int(cfg.get_value("params", "process/size_limit", 0)))
		if side > MAX_SIDE:
			fail("%s: effective size %d is over %d (set process/size_limit=1024)" % [imp, side, MAX_SIDE])


func test_enemy_models_bind_no_normal_or_orm_map() -> void:
	var glbs: Array[String] = []
	_collect(ENEMY_ART, ".glb", glbs)
	var checked: int = 0
	for path: String in glbs:
		if path.begins_with(BOSS_ART):
			continue
		var packed: Resource = load(path)
		if not (packed is PackedScene):
			fail("%s did not load as a PackedScene" % path)
			continue
		var root: Node = (packed as PackedScene).instantiate()
		for mi: MeshInstance3D in _meshes(root):
			for i: int in mi.mesh.get_surface_count():
				var mat := mi.mesh.surface_get_material(i) as BaseMaterial3D
				if mat == null:
					continue
				checked += 1
				if mat.normal_texture != null or mat.ao_texture != null \
						or mat.roughness_texture != null or mat.metallic_texture != null:
					fail("%s: material %s binds a normal or ORM map (add the enemy_albedo_only.gd import script)" % [path, mat.resource_name])
		root.free()
	if checked == 0:
		fail("no enemy materials were checked")


func _effective_side(tex: String, size_limit: int) -> int:
	var f: FileAccess = FileAccess.open(tex, FileAccess.READ)
	if f == null:
		return 0
	f.big_endian = true
	f.seek(16)
	var side: int = maxi(f.get_32(), f.get_32())
	return mini(side, size_limit) if size_limit > 0 else side


func _meshes(node: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		out.append(node as MeshInstance3D)
	for child: Node in node.get_children():
		out.append_array(_meshes(child))
	return out


func _collect(dir_path: String, suffix: String, out: Array[String]) -> void:
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return
	for f: String in dir.get_files():
		if f.ends_with(suffix):
			out.append(dir_path.path_join(f))
	for d: String in dir.get_directories():
		if not d.begins_with("."):
			_collect(dir_path.path_join(d), suffix, out)
