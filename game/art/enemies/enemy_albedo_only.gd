@tool
extends EditorScenePostImport
## Import script for the enemy .glb files (#784): drops the normal and ORM (occlusion / roughness /
## metallic) maps from every material. The comic shader reads albedo only, so the enemy visuals
## replace these materials anyway; without the maps the scene never loads (or uploads) them.
## The PNGs stay in the repo as source art. Set it as `import_script/path` in the glb's .import.


func _post_import(scene: Node) -> Object:
	_strip(scene)
	return scene


func _strip(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		var mesh: Mesh = mi.mesh
		if mesh != null:
			for i: int in mesh.get_surface_count():
				_clean(mesh.surface_get_material(i))
				_clean(mi.get_surface_override_material(i))
	for child: Node in node.get_children():
		_strip(child)


func _clean(m: Material) -> void:
	var mat := m as BaseMaterial3D
	if mat == null:
		return
	mat.normal_enabled = false
	mat.normal_texture = null
	mat.ao_enabled = false
	mat.ao_texture = null
	mat.roughness_texture = null
	mat.metallic_texture = null
