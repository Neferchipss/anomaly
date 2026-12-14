extends RefCounted
## The gloved hands on the gun (#2045): Nine's forearm from the opening (#2026) at a quarter of its
## triangles (two hands plus their ink hulls are on screen in every fight), tinted dark so it
## never competes with the gun. Positions are in the gun model's space (real size, -Z forward).

const COMIC := preload("res://shaders/comic/spatial_comic_surface.gdshader")
const ARM_PATH := "res://art/weapons/gloves/glove_arm.glb"
const GLOVE := Color("2a2326")
const SLEEVE := Color("3a2a24")
## The hand's middle, along the arm from its wrist.
const PALM_M := 0.06
const INK_M := 0.004

## The hand's root; move this one. `arm` under it holds the mesh.
var root := Node3D.new()


## `fingers` points from wrist to fingertips, `back` out of the back of the hand. `mirror` makes a
## left hand from the right forearm.
func _init(parent: Node3D, fingers: Vector3, back: Vector3, mirror: bool) -> void:
	parent.add_child(root)
	var f: Vector3 = fingers.normalized()
	var n: Vector3 = (back - f * back.dot(f)).normalized()
	var z: Vector3 = f.cross(n)
	if mirror:
		z = -z
	var arm := _load_arm()
	if arm == null:
		return
	arm.transform = Transform3D(Basis(f, n, z), -f * PALM_M)
	root.add_child(arm)
	_dress(arm)
	InkHull.add_hulls(arm, INK_M, func(_s: int, key: String) -> bool: return key != "lab_vein", 0.0)


static func _load_arm() -> Node3D:
	if ResourceLoader.exists(ARM_PATH, "PackedScene"):
		var packed := ResourceLoader.load(ARM_PATH, "PackedScene") as PackedScene
		if packed != null:
			return packed.instantiate() as Node3D
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(ARM_PATH)
	if bytes.is_empty() or doc.append_from_buffer(bytes, ARM_PATH.get_base_dir(), state) != OK:
		return null
	return doc.generate_scene(state) as Node3D


func _dress(node: Node) -> void:
	var mi := node as MeshInstance3D
	if mi != null and mi.mesh != null:
		if String(mi.name).begins_with("vein"):
			mi.visible = false
		else:
			var mat := ShaderMaterial.new()
			mat.shader = COMIC
			mat.set_shader_parameter("albedo_color", SLEEVE if String(mi.name).begins_with("sheet") else GLOVE)
			mat.set_shader_parameter("roughness_value", 0.9)
			mat.set_shader_parameter("specular_strength", 0.08)
			for s: int in mi.mesh.get_surface_count():
				mi.set_surface_override_material(s, mat)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child: Node in node.get_children():
		_dress(child)
