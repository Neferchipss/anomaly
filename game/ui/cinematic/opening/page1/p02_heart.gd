extends "res://ui/cinematic/opening/page1/opening_panel.gd"
## Panel 2: through the lab window, far below, the dead pump: dark and enormous.
## One tiny lamp walks a gantry in front of it and gives the size.

const HALL := preload("res://levels/level5/l5_boss_heart.tscn")
const HEART := "res://art/enemies/boss/core.glb"
const GLB_LOADER := preload("res://art/weapons/glb_loader.gd")
## The boss hall's shell. Everything else in that scene (lights, player, HUD, slag, music) is dropped.
const HALL_KEEP: Array[String] = ["Geometry", "BakedMeshes", "AnchorGirder", "RingAnchors"]
const EYE := Vector3(5.0, 17.5, 25.0)
const AIM := Vector3(-0.5, 5.0, 0.0)

var _walker: Node3D


func _build() -> void:
	length_s = 5.0
	_cam_base = look(EYE, AIM)
	shot.fov = 48.0
	_build_hall()
	_build_heart()
	_build_walker()
	_build_window()
	# One hard cold key from high left and behind: a crescent on the heart, the rest stays black.
	spot(self, Vector3(-20, 20, -9), Vector3(0, 4, 0), Color("a9c4dc"), 3.4, 42.0, 52.0)
	spot(self, Vector3(16, 21, 12), Vector3(0, 0, -3), Color("56687c"), 1.3, 55.0, 55.0, false)


func _build_hall() -> void:
	var hall := HALL.instantiate() as Node3D
	hall.set_script(null)
	for child: Node in hall.get_children():
		if not HALL_KEEP.has(String(child.name)):
			hall.remove_child(child)
			child.free()
	for node_in: Node in hall.find_children("*", "Light3D", true, false):
		(node_in as Light3D).visible = false
	# Every surface gets the same dead dark paint: none of the hall's red or amber glows.
	var shell := comic(Color("4a3f3e"), true, 0.2)
	for found: Node in hall.find_children("*", "GeometryInstance3D", true, false):
		(found as GeometryInstance3D).material_override = shell
	add_child(hall)


func _build_heart() -> void:
	var heart := GLB_LOADER.new()
	heart.glb_path = HEART
	heart.disable_shadows = false
	add_child(heart)
	var dark := comic(Color("5b4a4c"), true, 0.5)
	var bounds := AABB()
	var first := true
	for found: Node in heart.find_children("*", "MeshInstance3D", true, false):
		var mi := found as MeshInstance3D
		mi.material_override = dark
		var box_in_heart: AABB = heart.global_transform.affine_inverse() * mi.global_transform * mi.get_aabb()
		bounds = box_in_heart if first else bounds.merge(box_in_heart)
		first = false
	var scale_to := 16.0 / maxf(bounds.get_longest_axis_size(), 0.01)
	heart.scale = Vector3.ONE * scale_to
	heart.position = Vector3(0, 5.5, 0) - bounds.get_center() * scale_to
	# Dead black cables from the pump to the walls.
	var cable := comic(Color("241f22"), false, 0.6)
	for i: int in 9:
		var a := TAU * (float(i) + 0.35) / 9.0
		var out := Vector3(cos(a), 0.0, sin(a))
		var from := Vector3(0, 6.0, 0) + out * 4.0
		var sag := out * 13.0 + Vector3(0, 1.0 + (i % 3) * 1.2, 0)
		var to := out * 27.0 + Vector3(0, 7.0 + (i % 2) * 5.0, 0)
		limb(self, from, sag, 0.55, cable)
		limb(self, sag, to, 0.55, cable)
	for i: int in 3:
		torus(self, 7.6 + i * 2.6, 8.1 + i * 2.6, comic(Color("6a4436")), Vector3(0, 0.4 + i * 0.15, 0))


func _build_walker() -> void:
	var steel := comic(Color("4c4a4e"), false, 0.5)
	box(self, Vector3(40, 0.25, 1.2), steel, Vector3(0, 8.0, 10.0))
	for i: int in 27:
		box(self, Vector3(0.08, 1.0, 0.08), steel, Vector3(-19.5 + i * 1.5, 8.6, 10.55))
	box(self, Vector3(40, 0.08, 0.08), steel, Vector3(0, 9.12, 10.55))
	_walker = node(self, Vector3(-4, 8.12, 10.0), "Walker")
	var black := flat(Color("040304"))
	limb(_walker, Vector3(-0.15, 0.1, 0), Vector3(-0.05, 0.85, 0), 0.11, black)
	limb(_walker, Vector3(0.2, 0.1, 0), Vector3(0.05, 0.85, 0), 0.11, black)
	limb(_walker, Vector3(0, 0.9, 0), Vector3(0.04, 1.45, 0), 0.25, black)
	ball(_walker, 0.19, black, Vector3(0.08, 1.87, 0))
	limb(_walker, Vector3(0.1, 1.4, 0), Vector3(0.55, 1.05, 0.1), 0.08, black)
	ball(_walker, 0.24, flat(Color("fff6dc")), Vector3(0.66, 0.9, 0.15))
	_walker.scale = Vector3.ONE * 1.2
	omni(_walker, Vector3(0.75, 0.95, 0.5), Color("fff0d0"), 3.6, 6.5)


func _build_window() -> void:
	# The lab window stands in the world 1.5 m from the eye, so the push-in slides past it.
	var frame := node(self, Vector3.ZERO, "Window")
	frame.transform = _cam_base
	var z := -1.5
	var half_h := tan(deg_to_rad(24.0)) * 1.5
	var half_w := half_h * 16.0 / 9.0
	var iron := flat(Color("060507"))
	var edge := flat(Color("6d7680"))
	var bars: Array = [
		[Vector3(0, half_h - 0.02, z), Vector3(3.0, 0.14, 0.03), 0.0],
		[Vector3(0, -half_h + 0.05, z), Vector3(3.0, 0.22, 0.03), 0.0],
		[Vector3(-half_w + 0.04, 0, z), Vector3(0.16, 2.0, 0.03), 0.0],
		[Vector3(half_w - 0.04, 0, z), Vector3(0.16, 2.0, 0.03), 0.0],
		[Vector3(half_w * 0.56, 0, z), Vector3(0.07, 2.0, 0.03), 4.0]]
	for bar: Array in bars:
		var size: Vector3 = bar[1]
		var b := box(frame, size, iron, bar[0], Vector3(0, 0, bar[2]))
		if size.x > size.y:
			box(b, Vector3(size.x, 0.006, 0.01), edge, Vector3(0, -signf((bar[0] as Vector3).y) * size.y * 0.5, 0.02))
		else:
			box(b, Vector3(0.006, size.y, 0.01), edge, Vector3(-signf((bar[0] as Vector3).x) * size.x * 0.5, 0, 0.02))
	var glare := flat(Color(0.75, 0.85, 0.95, 0.03))
	box(frame, Vector3(0.14, 2.2, 0.001), glare, Vector3(-0.66, 0, z + 0.03), Vector3(0, 0, -32))
	box(frame, Vector3(0.04, 2.2, 0.001), glare, Vector3(-0.46, 0, z + 0.03), Vector3(0, 0, -32))


func _camera_at(time: float) -> Transform3D:
	var push := ease_io(0.0, length_s, time)
	return look(EYE + (AIM - EYE).normalized() * 0.35 * push, AIM + Vector3(0, -1.0 * push, 0))


func _pose(time: float) -> void:
	var u := time / length_s
	_walker.position = Vector3(-7.5 + 11.0 * u, 8.12 + absf(sin(time * 5.5)) * 0.07, 10.0)
