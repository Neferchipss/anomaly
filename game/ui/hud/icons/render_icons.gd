extends Node3D
## One-off tool, not used at runtime: renders the three Multi-F mode silhouettes into
## `gun_<mode>.png` next to this script. Run (needs a window, not --headless):
##   godot --path game res://ui/hud/icons/render_icons.tscn
## Camera: orthographic, side view, muzzle to the right. Every surface is flat bone-white.

const GUN := preload("res://weapons/multi_f/multi_f.tscn")
const SIZE := Vector2i(384, 128)
const BONE := Color("f4ecdf")
const SCALES: Dictionary[StringName, Vector3] = {
	&"pistol": Vector3.ONE,
	&"rifle": Vector3(1.0, 1.0, 1.45),
	&"volley": Vector3(1.9, 1.9, 1.0),
}


func _ready() -> void:
	var vp := SubViewport.new()
	vp.size = SIZE
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var gun: Node3D = GUN.instantiate()
	vp.add_child(gun)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = BONE
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	vp.add_child(cam)
	cam.current = true
	await get_tree().process_frame
	await get_tree().process_frame
	var viewmodel: Node3D = gun.get_node("%Viewmodel")
	viewmodel.transform = Transform3D.IDENTITY
	var model: Node3D = viewmodel.get_node("Model")
	model.transform = Transform3D.IDENTITY
	var barrel := viewmodel.find_child("barrel", true, false) as MeshInstance3D
	var rest: Vector3 = barrel.position
	var half: float = barrel.get_aabb().size.z * 0.5
	for mesh: Node in viewmodel.find_children("*", "MeshInstance3D", true, false):
		(mesh as MeshInstance3D).material_override = mat
	# one shared frame (the widest mode) so the three icons keep their relative size
	var frame := AABB()
	for id: StringName in SCALES:
		_pose(barrel, rest, half, SCALES[id])
		frame = frame.merge(_bounds(viewmodel)) if frame.size != Vector3.ZERO else _bounds(viewmodel)
	var c: Vector3 = frame.get_center()
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.size = frame.size.z * 1.1
	cam.global_position = c + Vector3(5.0, 0.0, 0.0)
	cam.look_at(c, Vector3.UP)
	for id: StringName in SCALES:
		_pose(barrel, rest, half, SCALES[id])
		await get_tree().process_frame
		await get_tree().process_frame
		var img: Image = vp.get_texture().get_image()
		var path: String = "res://ui/hud/icons/gun_%s.png" % id
		img.save_png(path)
		print("saved ", path, " frame ", frame.size)
	# Under `agent-tools capture` the rig ends the run; standalone, close the window.


func _pose(barrel: MeshInstance3D, rest: Vector3, half: float, s: Vector3) -> void:
	barrel.scale = s
	barrel.position = rest + Vector3(0.0, 0.0, -half * (s.z - 1.0))


func _bounds(root: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for mesh: Node in root.find_children("*", "MeshInstance3D", true, false):
		var m := mesh as MeshInstance3D
		var box: AABB = m.global_transform * m.get_aabb()
		out = box if first else out.merge(box)
		first = false
	return out
