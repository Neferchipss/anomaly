class_name WastelandBackdrop
extends Node3D
## Live 3D comic-styled scrap wasteland backdrop for the main menu.
## Features the art-bible sunset sky (#d96743 -> #397d8a), dusty sand mesas (#c1ac91),
## scrap towers (#956544), and the colossal wrecked spider-machine silhouette (#281819)
## outlined in #141012 comic ink via inverted-hull passes.

const COL_INK := Color("141012")
const COL_SAND := Color("c1ac91")
const COL_TAN := Color("b2956d")
const COL_RUST := Color("956544")
const COL_CHARCOAL := Color("312b2d")
const COL_MAROON := Color("281819")
const COL_CRIMSON := Color("793d3d")
const COL_SLATE := Color("505358")
const COL_CREAM := Color("d2bb8d")

const BASE_CAM_POS := Vector3(-2.0, 4.4, 18.5)
const BASE_LOOK_AT := Vector3(7.0, 7.2, -24.0)
const DRIFT_SPEED := 0.24
const DRIFT_AMPLITUDE := Vector3(0.55, 0.18, 0.25)

var _elapsed: float = 0.0
var _dust_nodes: Array[Node3D] = []
var _dust_seeds: Array[Vector4] = []

@onready var _camera: Camera3D = %BackdropCamera
@onready var _props_root: Node3D = %PropsRoot


func _ready() -> void:
	_build_world()
	_update_camera(0.0)


func _process(delta: float) -> void:
	_elapsed += delta
	_update_camera(_elapsed)
	_update_dust(_elapsed)


func _update_camera(t: float) -> void:
	if _camera == null:
		return
	var offset := Vector3(
		sin(t * DRIFT_SPEED) * DRIFT_AMPLITUDE.x,
		cos(t * DRIFT_SPEED * 0.7) * DRIFT_AMPLITUDE.y,
		sin(t * DRIFT_SPEED * 0.5) * DRIFT_AMPLITUDE.z,
	)
	_camera.position = BASE_CAM_POS + offset
	_camera.look_at(BASE_LOOK_AT, Vector3.UP)


func _update_dust(t: float) -> void:
	for i: int in range(_dust_nodes.size()):
		var node: Node3D = _dust_nodes[i]
		var seed: Vector4 = _dust_seeds[i]
		var x: float = wrapf(seed.x + t * seed.w, -22.0, 28.0)
		var y: float = seed.y + sin(t * 0.9 + seed.z) * 0.35
		node.position = Vector3(x, y, seed.z)
		node.rotation.z = t * 0.6 + seed.w


func _build_world() -> void:
	if _props_root == null:
		return
	var mat_sand: StandardMaterial3D = _make_comic_mat(COL_SAND, 0.0)
	var mat_tan: StandardMaterial3D = _make_comic_mat(COL_TAN, 0.0)
	var mat_rust: StandardMaterial3D = _make_comic_mat(COL_RUST, 0.0)
	var mat_slate: StandardMaterial3D = _make_comic_mat(COL_SLATE, 0.0)
	var mat_wreck: StandardMaterial3D = _make_comic_mat(COL_MAROON, 0.16)
	var mat_wreck_plate: StandardMaterial3D = _make_comic_mat(COL_CHARCOAL, 0.14)
	var mat_wreck_accent: StandardMaterial3D = _make_comic_mat(COL_CRIMSON, 0.14)
	var mat_cable: StandardMaterial3D = _make_unshaded_mat(COL_INK)
	var mat_dust: StandardMaterial3D = _make_unshaded_mat(COL_CREAM)

	# Expansive sun-scorched desert floor.
	_add_box("DesertFloor", Vector3(0.0, -1.0, -30.0), Vector3(260.0, 2.0, 220.0), Vector3.ZERO, mat_sand)

	# Stepped desert ridges & mesas framing the horizon.
	_add_box("MesaFarLeft", Vector3(-36.0, 4.0, -58.0), Vector3(44.0, 10.0, 26.0), Vector3(0.0, 14.0, -3.0), mat_tan)
	_add_box("MesaFarRight", Vector3(48.0, 5.5, -62.0), Vector3(48.0, 13.0, 28.0), Vector3(0.0, -18.0, 4.0), mat_tan)
	_add_box("RidgeMidRight", Vector3(24.0, 1.5, -24.0), Vector3(26.0, 3.6, 12.0), Vector3(0.0, -12.0, -2.0), mat_tan)
	_add_box("RidgeMidLeft", Vector3(-18.0, 1.2, -16.0), Vector3(22.0, 2.8, 10.0), Vector3(0.0, 16.0, 2.0), mat_tan)

	# Colossal wrecked spider-machine landmark on the right-center horizon.
	var wreck := Node3D.new()
	wreck.name = "ColossalWreck"
	wreck.position = Vector3(13.5, 0.0, -42.0)
	wreck.rotation_degrees = Vector3(0.0, -22.0, 0.0)
	_props_root.add_child(wreck)

	# Leaning massive core carapace & reactor drum.
	_add_box_to(wreck, "CoreLower", Vector3(0.0, 7.2, 0.0), Vector3(16.0, 8.5, 13.0), Vector3(4.0, 0.0, -9.0), mat_wreck)
	_add_box_to(wreck, "CoreUpper", Vector3(-1.2, 13.0, -0.8), Vector3(12.5, 6.2, 10.5), Vector3(6.0, 8.0, -12.0), mat_wreck_plate)
	_add_box_to(wreck, "CoreCrown", Vector3(-2.6, 17.0, -1.2), Vector3(7.4, 4.0, 7.0), Vector3(4.0, 12.0, -14.0), mat_wreck_accent)
	_add_cylinder_to(wreck, "CoreEye", Vector3(2.4, 11.4, 5.6), 2.8, 2.6, 4.2, Vector3(84.0, 0.0, -10.0), mat_wreck_accent)
	_add_cylinder_to(wreck, "CoreEyeRing", Vector3(2.4, 11.4, 6.8), 1.4, 1.4, 2.2, Vector3(84.0, 0.0, -10.0), mat_cable)

	# Broken spire & ribs rising from the wreck hull.
	_add_box_to(wreck, "SpireMain", Vector3(-5.2, 21.5, -2.5), Vector3(1.5, 14.0, 1.5), Vector3(5.0, 0.0, -16.0), mat_wreck)
	_add_box_to(wreck, "SpireCross", Vector3(-6.4, 24.5, -2.5), Vector3(6.5, 0.9, 1.0), Vector3(0.0, 0.0, -16.0), mat_wreck_plate)
	_add_box_to(wreck, "Rib1", Vector3(5.2, 16.5, -2.0), Vector3(1.4, 9.0, 1.6), Vector3(-10.0, 0.0, 26.0), mat_wreck)
	_add_box_to(wreck, "Rib2", Vector3(7.6, 14.0, 1.4), Vector3(1.3, 8.0, 1.4), Vector3(-6.0, 0.0, 38.0), mat_wreck_plate)

	# Six colossal articulated spider legs framing the silhouette against the sunset.
	var leg_specs: Array[Dictionary] = [
		{"root": Vector3(-7.0, 8.5, 3.0), "knee": Vector3(-17.5, 16.5, 6.5), "foot": Vector3(-24.0, 0.0, 10.5), "thick": 2.1},
		{"root": Vector3(-7.5, 9.0, -2.0), "knee": Vector3(-19.0, 21.0, -3.5), "foot": Vector3(-26.5, 0.0, -5.0), "thick": 2.3},
		{"root": Vector3(-5.0, 9.5, -6.0), "knee": Vector3(-13.5, 22.5, -12.0), "foot": Vector3(-18.5, 0.0, -18.0), "thick": 1.9},
		{"root": Vector3(7.0, 7.5, 4.0), "knee": Vector3(18.5, 15.0, 9.0), "foot": Vector3(24.5, 0.0, 15.0), "thick": 2.1},
		{"root": Vector3(7.5, 8.0, -1.0), "knee": Vector3(21.0, 19.5, -2.5), "foot": Vector3(28.0, 0.0, -4.5), "thick": 2.3},
		{"root": Vector3(5.5, 8.5, -5.5), "knee": Vector3(15.5, 18.0, -13.0), "foot": Vector3(20.5, 0.0, -19.0), "thick": 1.8},
	]
	for idx: int in range(leg_specs.size()):
		var spec: Dictionary = leg_specs[idx]
		var r_pos: Vector3 = spec["root"]
		var k_pos: Vector3 = spec["knee"]
		var f_pos: Vector3 = spec["foot"]
		var thick: float = float(spec["thick"])
		_add_strut_to(wreck, "LegUpper_%d" % idx, r_pos, k_pos, thick, mat_wreck)
		_add_strut_to(wreck, "LegLower_%d" % idx, k_pos, f_pos, thick * 0.78, mat_wreck_plate)
		_add_box_to(wreck, "LegJoint_%d" % idx, k_pos, Vector3.ONE * (thick * 1.45), Vector3(12.0, 20.0, -8.0), mat_wreck_accent)

	# Midground scrap outpost towers, girders & foreground wasteland cover (framing right & left edges).
	_add_box("OutpostTowerR", Vector3(26.5, 4.8, -14.0), Vector3(4.0, 9.6, 4.0), Vector3(0.0, -18.0, 5.0), mat_rust)
	_add_box("OutpostRoofR", Vector3(26.9, 9.8, -14.0), Vector3(6.0, 0.8, 5.2), Vector3(0.0, -18.0, -8.0), mat_slate)
	_add_box("ScrapPylonMid", Vector3(-1.5, 3.8, -11.5), Vector3(1.2, 8.0, 1.2), Vector3(3.0, 10.0, -9.0), mat_rust)
	_add_box("ScrapCrossbar", Vector3(-2.1, 7.1, -11.5), Vector3(4.8, 0.55, 0.65), Vector3(0.0, 10.0, -9.0), mat_slate)
	_add_box("ForeCoverRight", Vector3(12.8, 1.0, 6.0), Vector3(4.2, 2.0, 1.3), Vector3(0.0, -24.0, 2.0), mat_slate)
	_add_box("ForeScrapBeam", Vector3(16.0, 1.8, 8.0), Vector3(0.65, 5.0, 0.65), Vector3(18.0, -16.0, -26.0), mat_rust)
	_add_box("ForeSlabMid", Vector3(3.0, 0.55, 6.8), Vector3(3.2, 1.1, 1.0), Vector3(0.0, 14.0, -3.0), mat_tan)
	_add_box("ForeRubbleL", Vector3(-6.5, 1.4, 4.0), Vector3(4.0, 2.8, 2.4), Vector3(0.0, 22.0, 5.0), mat_wreck_plate)

	# Sweeping ink cables strung between foreground pylon, outpost tower, and wreck.
	_add_cable("Cable1", Vector3(-2.1, 7.1, -11.5), Vector3(26.2, 9.0, -14.0), 2.1, mat_cable)
	_add_cable("Cable2", Vector3(26.2, 8.8, -14.0), Vector3(13.5, 14.0, -40.0), 3.4, mat_cable)
	_add_cable("Cable3", Vector3(-1.5, 6.5, -11.5), Vector3(-14.0, 3.0, -8.0), 1.4, mat_cable)

	# Drifting backlit wasteland dust specks (flat unshaded comic chips).
	var dust_mesh := BoxMesh.new()
	dust_mesh.size = Vector3(0.16, 0.06, 0.06)
	dust_mesh.material = mat_dust
	for i: int in range(28):
		var fi: float = float(i)
		var mote := MeshInstance3D.new()
		mote.name = "Dust_%d" % i
		mote.mesh = dust_mesh
		mote.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var sx: float = -18.0 + fmod(fi * 7.3, 42.0)
		var sy: float = 1.2 + fmod(fi * 2.1, 11.5)
		var sz: float = -18.0 + fmod(fi * 5.7, 28.0)
		var speed: float = 0.7 + fmod(fi * 0.37, 1.2)
		mote.position = Vector3(sx, sy, sz)
		_props_root.add_child(mote)
		_dust_nodes.append(mote)
		_dust_seeds.append(Vector4(sx, sy, sz, speed))


func _make_comic_mat(color: Color, outline_grow: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.96
	mat.metallic = 0.0
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mat.specular_mode = BaseMaterial3D.SPECULAR_TOON
	if outline_grow > 0.0:
		var ink := StandardMaterial3D.new()
		ink.albedo_color = COL_INK
		ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ink.cull_mode = BaseMaterial3D.CULL_FRONT
		ink.grow = true
		ink.grow_amount = outline_grow
		mat.next_pass = ink
	return mat


func _make_unshaded_mat(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return mat


func _add_box(node_name: String, pos: Vector3, box_size: Vector3, rot_deg: Vector3, mat: Material) -> MeshInstance3D:
	return _add_box_to(_props_root, node_name, pos, box_size, rot_deg, mat)


func _add_box_to(parent: Node3D, node_name: String, pos: Vector3, box_size: Vector3, rot_deg: Vector3, mat: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = box_size
	mesh.material = mat
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


func _add_cylinder_to(parent: Node3D, node_name: String, pos: Vector3, top_r: float, bot_r: float, height: float, rot_deg: Vector3, mat: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top_r
	mesh.bottom_radius = bot_r
	mesh.height = height
	mesh.radial_segments = 12
	mesh.material = mat
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


func _add_strut_to(parent: Node3D, node_name: String, from: Vector3, to: Vector3, thickness: float, mat: Material) -> MeshInstance3D:
	var length: float = from.distance_to(to)
	var mesh := BoxMesh.new()
	mesh.size = Vector3(thickness, thickness, length)
	mesh.material = mat
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	parent.add_child(mi)
	var mid: Vector3 = (from + to) * 0.5
	var up: Vector3 = Vector3.UP if absf((to - from).normalized().dot(Vector3.UP)) < 0.98 else Vector3.RIGHT
	mi.transform = Transform3D(Basis.looking_at((to - from).normalized(), up), mid)
	return mi


func _add_cable(node_name: String, from: Vector3, to: Vector3, sag: float, mat: Material) -> void:
	var segments: int = 8
	var prev: Vector3 = from
	for i: int in range(1, segments + 1):
		var t: float = float(i) / float(segments)
		var pt: Vector3 = from.lerp(to, t)
		pt.y -= sin(t * PI) * sag
		_add_strut_to(_props_root, "%s_%d" % [node_name, i], prev, pt, 0.11, mat)
		prev = pt
