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


func _disable_shadow_casting(root: Node) -> void:
	if root is GeometryInstance3D:
		(root as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child: Node in root.get_children():
		_disable_shadow_casting(child)
