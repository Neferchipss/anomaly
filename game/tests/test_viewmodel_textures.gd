extends RefCounted
## #783: the Multi-F viewmodel's textures are VRAM compressed and only the albedo is loaded.

const WEAPONS_DIR := "res://art/weapons"
const PLAYER := "res://player/player.tscn"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_weapon_texture_imports_are_vram_compressed() -> void:
	var found := 0
	for f: String in DirAccess.get_files_at(WEAPONS_DIR):
		if not f.ends_with(".png.import"):
			continue
		found += 1
		var cfg := ConfigFile.new()
		if cfg.load("%s/%s" % [WEAPONS_DIR, f]) != OK:
			fail("%s: cannot read" % f)
			continue
		var mode: int = int(cfg.get_value("params", "compress/mode", -1))
		if mode != 2:
			fail("%s: compress/mode is %d, want 2 (VRAM Compressed)" % [f, mode])
		if not bool(cfg.get_value("params", "mipmaps/generate", false)):
			fail("%s: mipmaps/generate must stay true" % f)
	if found == 0:
		fail("no art/weapons/*.png.import found")


func test_viewmodel_material_binds_only_albedo() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var player := (load(PLAYER) as PackedScene).instantiate() as Node3D
	tree.root.add_child(player)
	await tree.physics_frame
	var gun := player.find_child("MultiF", true, false) as Node3D
	var model := gun.get_node_or_null("Viewmodel/Model") as Node3D if gun != null else null
	if model == null:
		fail("MultiF Viewmodel/Model missing")
		player.queue_free()
		return
	var surfaces := 0
	var albedo_bound := false
	for n: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for i: int in mi.mesh.get_surface_count():
			var mat: Material = mi.get_active_material(i)
			surfaces += 1
			if mat is BaseMaterial3D:
				var b := mat as BaseMaterial3D
				if b.normal_texture != null \
						or b.get_texture(BaseMaterial3D.TEXTURE_ROUGHNESS) != null \
						or b.get_texture(BaseMaterial3D.TEXTURE_METALLIC) != null \
						or b.get_texture(BaseMaterial3D.TEXTURE_AMBIENT_OCCLUSION) != null:
					fail("%s surface %d binds a normal/ORM texture" % [mi.name, i])
				albedo_bound = albedo_bound or b.albedo_texture != null
			elif mat is ShaderMaterial:
				var sm := mat as ShaderMaterial
				for u: Dictionary in sm.shader.get_shader_uniform_list():
					if u["type"] != TYPE_OBJECT:
						continue
					var v: Variant = sm.get_shader_parameter(u["name"])
					if v == null:
						continue
					var path: String = (v as Resource).resource_path
					if path.contains("_normal") or path.contains("_orm"):
						fail("%s surface %d binds %s" % [mi.name, i, path])
					if path.contains("_albedo"):
						albedo_bound = true
			else:
				fail("%s surface %d has no material" % [mi.name, i])
	if surfaces == 0:
		fail("viewmodel has no surfaces")
	if not albedo_bound:
		fail("viewmodel binds no albedo texture")
	player.queue_free()
