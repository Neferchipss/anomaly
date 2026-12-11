@tool
extends Node3D
## Loads a `.glb` model both when Godot's editor import cache is present and in fresh
## headless / screenshot-rig runs where `--import` has not populated `.godot/imported/`.

@export_file("*.glb") var glb_path: String = ""
@export var disable_shadows: bool = true


func _ready() -> void:
	if glb_path.is_empty() or get_child_count() > 0:
		return
	var instance := _instantiate_glb(glb_path)
	if instance == null:
		push_error("glb_loader: failed to load %s" % glb_path)
		return
	_use_albedo_only(instance)
	add_child(instance)
	if disable_shadows:
		_disable_shadow_casting(instance)


func _instantiate_glb(path: String) -> Node:
	if ResourceLoader.exists(path, "PackedScene"):
		var packed := ResourceLoader.load(path, "PackedScene") as PackedScene
		if packed != null:
			return packed.instantiate()
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
	if bytes.is_empty():
		return null
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err: Error = doc.append_from_buffer(bytes, path.get_base_dir(), state)
	if err != OK:
		return null
	return doc.generate_scene(state)


## The gun is flat comic-lit, so only the albedo is ever sampled. Drop the normal map and the packed
## ORM map from each glb material, on the mesh's own material, so those textures lose their last
## reference and are freed instead of sitting in video memory. The PNGs stay in the repo as source
## art; they are just not loaded at runtime (#783).
func _use_albedo_only(root: Node) -> void:
	if root is MeshInstance3D:
		var mesh: Mesh = (root as MeshInstance3D).mesh
		if mesh != null:
			for i: int in mesh.get_surface_count():
				var mat := mesh.surface_get_material(i) as BaseMaterial3D
				if mat != null:
					_strip_non_albedo(mat)
	for child: Node in root.get_children():
		_use_albedo_only(child)


func _strip_non_albedo(mat: BaseMaterial3D) -> void:
	mat.normal_enabled = false
	mat.normal_texture = null
	mat.ao_enabled = false
	mat.set_texture(BaseMaterial3D.TEXTURE_AMBIENT_OCCLUSION, null)
	mat.set_texture(BaseMaterial3D.TEXTURE_ROUGHNESS, null)
	mat.set_texture(BaseMaterial3D.TEXTURE_METALLIC, null)
	# The glb's factors (metallic 1.0) were meant to be scaled by the ORM map; use the comic shader's
	# own defaults (spatial_comic_surface.gdshader) now that the map is gone.
	mat.metallic = 0.0
	mat.roughness = 0.85


func _disable_shadow_casting(root: Node) -> void:
	if root is GeometryInstance3D:
		(root as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child: Node in root.get_children():
		_disable_shadow_casting(child)
