extends Node3D
## One Killing Yard dressing piece (#604). Visual only: no collision is ever created.
##
## `kit` loads a base08 bunker kit piece (`res://art/env/kit_base08/<kit>.glb`, mesh only, so the
## kit's own collision is not pulled in) and gives it the kit's weathered trim material.
## `kind` instead builds one of the few pieces the kit lacks out of primitives: dragon's teeth,
## a sandbag wall, a floodlight rig, a gun emplacement. `size` is the footprint (x, y, z) of the
## collision box the piece wraps, so a layout nudge only has to change one number.

const KIT_DIR := "res://art/env/kit_base08/"
const LITE_DIR := "res://levels/level4/kit_lite/"
const TRIM_SHADER := preload("res://art/env/kit_base08/b08_trim.gdshader")
const TRIM_SLATE := preload("res://art/env/kit_base08/b08_trim.tres")
const TRIM_ORANGE := preload("res://art/env/kit_base08/b08_trim_orange.tres")
const DETAIL_SHADER := preload("res://art/env/level4/l4_b08_detail.gdshader")
const LENS_SHADER := preload("res://art/env/level4/flood_lens.gdshader")
const TEX_DIR := "res://art/env/level4/textures/"

## Hand-painted trim bands for props (#1032), same rule as the arenas (#1031): albedo = albedo_color *
## mix(1, tex / mean(tex), strength). Kit meshes keep their UVs for the slate atlas, so the band is
## projected per face in metres (u along the face, v up; see l4_detail.gdshaderinc), never triplanar.
## band -> [sheet, top px, bottom px, px per metre, linear mean, strength]
const BANDS := {
	"wall": ["l4_trim_bunker_concrete", 530, 1010, 220.0, Vector3(0.4159, 0.3764, 0.2518), 0.7],
	"plate": ["l4_trim_military_steel", 530, 910, 220.0, Vector3(0.3373, 0.3105, 0.1086), 0.7],
	"hardware": ["l4_trim_military_steel", 940, 1115, 300.0, Vector3(0.3015, 0.295, 0.1099), 0.7],
	"sack": ["l4_trim_sandbag_canvas", 0, 480, 440.0, Vector3(0.3899, 0.3034, 0.1538), 0.7],
}
## Kit pieces that are plain slabs/blocks get concrete; thin fittings the narrow hardware band.
const KIT_WALL_WORDS: Array[String] = ["wall_", "block", "bunker", "gate_arch", "gatehouse", "window"]
const KIT_HARDWARE_WORDS: Array[String] = ["rail", "post", "pylon", "greeble", "duct", "trim_", "locker"]

## Zone-4 palette (art bible: sunlit military dust). No amber, cyan, red or acid green.
const PAINT := {
	"concrete": Color("a39a86"),
	"concrete_dark": Color("6f685a"),
	"sack": Color("b8a57c"),
	"sack_dark": Color("8e7d5b"),
	"steel": Color("4a4d4a"),
	"steel_dark": Color("2b2d2c"),
	# Floodlight rig (#2271): painted military olive, dull enough to stay clear of the reserved greens.
	"mast": Color("66633a"),
	"mast_dark": Color("3c3b26"),
}

@export var kit: String = ""
@export var casts_shadow: bool = false
## Skin pieces that hug a greybox wall (plates, panels, slabs): the wall already casts the shadow (#451).
@export var no_shadow: bool = false
@export var orange: bool = false
@export_enum("none", "dragon_teeth", "sandbags", "floodlight", "emplacement") var kind: String = "none"
@export var size: Vector3 = Vector3(1, 1, 1)
## Small kit pieces (#858): when set, `kit` draws once per transform as ONE MultiMesh (one draw call, no shadows).
@export var instances: Array[Transform3D] = []
## Use the collapsed copy in `res://levels/level4/kit_lite/` (`make_kit_lite.py`) of a piece too heavy to repeat.
@export var lite: bool = false

static var _paint_cache: Dictionary = {}
static var _band_cache: Dictionary = {}
var _batches: Dictionary = {}


func _ready() -> void:
	if get_child_count() > 0:
		return
	if not instances.is_empty():
		_build_batch()
		return
	if not kit.is_empty():
		_build_kit()
	else:
		match kind:
			"dragon_teeth":
				_build_teeth()
			"sandbags":
				_build_sandbags()
			"floodlight":
				_build_floodlight()
			"emplacement":
				_build_emplacement()
	_apply_shadows()


# ---------------------------------------------------------------- kit pieces
func _build_kit() -> void:
	var path := KIT_DIR + kit + ".glb"
	var inst: Node = null
	if ResourceLoader.exists(path, "PackedScene"):
		var packed := ResourceLoader.load(path, "PackedScene") as PackedScene
		if packed != null:
			inst = packed.instantiate()
	if inst == null:
		var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
		if not bytes.is_empty():
			var doc := GLTFDocument.new()
			var state := GLTFState.new()
			if doc.append_from_buffer(bytes, KIT_DIR, state) == OK:
				inst = doc.generate_scene(state)
	if inst == null:
		push_error("yard_prop: failed to load %s" % path)
		return
	add_child(inst)
	var mat: Material = TRIM_ORANGE if orange else _band_material(TRIM_SLATE, _kit_band(kit))
	for n: Node in [inst] + inst.find_children("*", "MeshInstance3D", true, false):
		if n is MeshInstance3D:
			(n as MeshInstance3D).material_override = mat


func _build_batch() -> void:
	var path := LITE_DIR + kit + "_lite.glb" if lite else KIT_DIR + kit + ".glb"
	var packed := load(path) as PackedScene
	if packed == null:
		push_error("yard_prop: failed to load %s" % path)
		return
	var source: Node = packed.instantiate()
	var meshes: Array[Node] = source.find_children("*", "MeshInstance3D", true, false)
	var mi := (source if source is MeshInstance3D else meshes[0]) as MeshInstance3D
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mi.mesh
	mm.instance_count = instances.size()
	for i: int in instances.size():
		mm.set_instance_transform(i, instances[i])
	source.free()
	var batch := MultiMeshInstance3D.new()
	batch.name = "Batch"
	batch.multimesh = mm
	batch.material_override = TRIM_ORANGE if orange else _band_material(TRIM_SLATE, _kit_band(kit))
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(batch)


static func _kit_band(kit_name: String) -> String:
	for w: String in KIT_HARDWARE_WORDS:
		if w in kit_name:
			return "hardware"
	for w: String in KIT_WALL_WORDS:
		if w in kit_name:
			return "wall"
	return "plate"


## A copy of `base` on the detail twin of the b08 shader with one trim band switched on.
static func _band_material(base: ShaderMaterial, band: String) -> ShaderMaterial:
	var key := "%d:%s" % [base.get_instance_id(), band]
	if _band_cache.has(key):
		return _band_cache[key]
	var sm := base.duplicate() as ShaderMaterial
	sm.shader = DETAIL_SHADER
	var b: Array = BANDS[band]
	sm.set_shader_parameter("detail_tex", load(TEX_DIR + (b[0] as String) + ".png"))
	sm.set_shader_parameter("detail_uv_mode", false)
	sm.set_shader_parameter("detail_band_px", Vector2(float(b[1]), float(b[2])))
	sm.set_shader_parameter("detail_ppm", b[3])
	sm.set_shader_parameter("detail_mirror", true)
	sm.set_shader_parameter("detail_mean", b[4])
	sm.set_shader_parameter("detail_strength", b[5])
	_band_cache[key] = sm
	return sm


# ---------------------------------------------------------------- primitive pieces
static func _paint(name: String) -> Material:
	if _paint_cache.has(name):
		return _paint_cache[name]
	var m: Material
	if name.begins_with("lens@"):
		var s := ShaderMaterial.new()
		s.shader = LENS_SHADER
		s.set_shader_parameter("lamp_y", name.get_slice("@", 1).to_float())
		m = s
	else:
		var sm := ShaderMaterial.new()
		sm.shader = TRIM_SHADER
		sm.set_shader_parameter("albedo_color", PAINT[name])
		sm.set_shader_parameter("roughness_value", 0.93)
		sm.set_shader_parameter("specular_strength", 0.1)
		sm.set_shader_parameter("rust_amount", 0.3 if name.begins_with("concrete") else 0.15)
		sm.set_shader_parameter("normal_strength", 0.0)
		var band := "sack" if name.begins_with("sack") else ("wall" if name.begins_with("concrete") else "hardware")
		if name.begins_with("mast"):
			band = "plate"
		m = _band_material(sm, band)
	_paint_cache[name] = m
	return m


## Queues a box into the piece's batched mesh (one surface per material, one draw call per piece).
func _box(_label: String, mat: String, box_size: Vector3, pos: Vector3, yaw_deg: float = 0.0) -> void:
	var bm := BoxMesh.new()
	bm.size = box_size
	_queue(mat, bm, Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_deg)), pos))


func _queue(mat: String, mesh: Mesh, xform: Transform3D) -> void:
	if not _batches.has(mat):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_batches[mat] = st
	(_batches[mat] as SurfaceTool).append_from(mesh, 0, xform)


func _flush() -> void:
	var am := ArrayMesh.new()
	for mat: String in _batches:
		var st: SurfaceTool = _batches[mat]
		st.commit(am)
		am.surface_set_material(am.get_surface_count() - 1, _paint(mat))
	_batches.clear()
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = am
	add_child(mi)


## Concrete dragon's teeth: a slab with a row of square truncated pyramids. Envelopes `size`
## (origin = centre of the wrapped box) by 1 cm.
func _build_teeth() -> void:
	var w: float = size.x + 0.02
	var d: float = size.z + 0.02
	var base_h: float = 0.45
	_box("Plinth", "concrete_dark", Vector3(w, base_h, d), Vector3(0, -size.y * 0.5 + base_h * 0.5 - 0.01, 0))
	var count: int = maxi(2, int(round(size.x / 0.9)))
	var tooth_w: float = w / float(count)
	var tooth_h: float = size.y + 0.02 - base_h
	for i: int in range(count):
		var cm := CylinderMesh.new()
		cm.radial_segments = 4
		cm.rings = 0
		cm.height = tooth_h
		var half_diag: float = minf(tooth_w, d) * 0.7071
		cm.bottom_radius = half_diag
		cm.top_radius = half_diag * 0.62
		var pos := Vector3(-w * 0.5 + tooth_w * (float(i) + 0.5), -size.y * 0.5 + base_h + tooth_h * 0.5 - 0.01, 0)
		_queue("concrete", cm, Transform3D(Basis(Vector3.UP, deg_to_rad(45.0)), pos))
	_flush()


## Sandbag wall: a sack-coloured core with a stagger of bag rows on both long faces.
func _build_sandbags() -> void:
	var w: float = size.x + 0.02
	var h: float = size.y + 0.02
	var d: float = size.z + 0.02
	_box("Core", "sack_dark", Vector3(w, h, d), Vector3.ZERO)
	var rows: int = maxi(2, int(round(size.y / 0.275)))
	var row_h: float = h / float(rows)
	for r: int in range(rows):
		var y: float = -h * 0.5 + row_h * (float(r) + 0.5)
		for side: int in [-1, 1]:
			_box("Row", "sack" if r % 2 == 0 else "sack_dark", Vector3(w, row_h * 0.86, 0.1), Vector3(0, y, float(side) * (d * 0.5 + 0.02)))
	_flush()


## Floodlight rig: a painted pole with a bar of three lamp heads, facing -Z unless yawed.
func _build_floodlight() -> void:
	var pole_h: float = maxf(size.y, 2.0)
	var lens: String = "lens@%.2f" % (pole_h + 0.1)
	_box("Foot", "mast_dark", Vector3(0.7, 0.18, 0.7), Vector3(0, 0.09, 0))
	_box("Pole", "mast", Vector3(0.16, pole_h, 0.16), Vector3(0, pole_h * 0.5, 0))
	_box("Bar", "mast_dark", Vector3(2.0, 0.14, 0.14), Vector3(0, pole_h, 0))
	for i: int in range(3):
		var x: float = (float(i) - 1.0) * 0.62
		_box("Housing%d" % i, "mast", Vector3(0.52, 0.42, 0.3), Vector3(x, pole_h + 0.1, -0.14))
		_box("Lens%d" % i, lens, Vector3(0.44, 0.34, 0.04), Vector3(x, pole_h + 0.1, -0.31))
	_flush()


## Sandbag-ringed gun emplacement aimed at -Z (the wreck): a low horseshoe wall and a barrel.
func _build_emplacement() -> void:
	_box("Back", "sack", Vector3(2.6, 0.7, 0.5), Vector3(0, 0.35, 0.9))
	_box("SideL", "sack", Vector3(0.5, 0.7, 1.8), Vector3(-1.05, 0.35, 0.0))
	_box("SideR", "sack", Vector3(0.5, 0.7, 1.8), Vector3(1.05, 0.35, 0.0))
	_box("Mount", "steel_dark", Vector3(0.5, 0.5, 0.5), Vector3(0, 0.55, 0.15))
	var cm := CylinderMesh.new()
	cm.top_radius = 0.09
	cm.bottom_radius = 0.11
	cm.height = 2.2
	cm.radial_segments = 10 # the default 64 x 4 rings cost 768 triangles per barrel (#858)
	cm.rings = 0
	_queue("steel", cm, Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-82.0)), Vector3(0, 0.95, -0.9)))
	_box("Shield", "steel", Vector3(1.1, 0.7, 0.08), Vector3(0, 0.95, -0.2))
	_flush()


## Shadow pass (#782). The sun's shadow map re-renders every caster once per split, so a kit piece
## stays out of it unless it is a big shape: anything under SHADOW_MIN_M on every axis never casts,
## nor do flat slabs and floor / ceiling / scatter / litter / laundry / decal / silt / rubble pieces.
## Walls, pillars and buildings (SHADOW_BIG_M and up) keep casting so the big shapes still read.
## `casts_shadow = true` puts the whole piece back in.
const SHADOW_MIN_M := 1.0
const SHADOW_BIG_M := 3.0
const SHADOW_FLAT_M := 0.5
const NO_SHADOW_WORDS: Array[String] = [
	"floor", "ceiling", "scatter", "litter", "laundry", "decal", "silt", "rubble", "debris", "drift",
]


func _apply_shadows() -> void:
	if casts_shadow:
		return
	if no_shadow:
		for n: Node in find_children("*", "MeshInstance3D", true, false):
			(n as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return
	var inv: Transform3D = global_transform.affine_inverse()
	var scl: Vector3 = global_transform.basis.get_scale().abs()
	for n: Node in find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		var box: AABB = (inv * mi.global_transform) * mi.mesh.get_aabb()
		var dims: Vector3 = box.size * scl
		var longest: float = maxf(dims.x, maxf(dims.y, dims.z))
		var flat: bool = dims.y < SHADOW_FLAT_M and maxf(dims.x, dims.z) >= SHADOW_MIN_M
		if longest < SHADOW_BIG_M or flat or _named_no_shadow(mi):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _named_no_shadow(mi: Node) -> bool:
	var node: Node = mi
	while node != null:
		var lower: String = String(node.name).to_lower()
		for w: String in NO_SHADOW_WORDS:
			if w in lower:
				return true
		if node == self:
			break
		node = node.get_parent()
	return false
