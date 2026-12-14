extends Node3D
## Shared helpers for the Level 5 walk dressers (#605). A dresser is a child of a walk scene root; in
## `_ready` it swaps the greybox boxes' flat materials for the wreck surface shader and adds visual-only
## meshes (no collision, no moved nodes). Collision boxes, groups, metadata and waypoints are never touched.

const Mats := preload("res://art/env/level5/l5_wreck_mats.gd")
const PropUv := preload("res://art/env/level5/l5_prop_uv.gd")

## The scene root this dresser dresses.
var scene_root: Node3D


func _ready() -> void:
	scene_root = get_parent() as Node3D
	_retexture(scene_root)
	_dress()


## Overridden by each walk.
func _dress() -> void:
	pass


## How hard the gaps of open grating glow ember (the furnace / core burning below). 0 = dark gaps.
func _grate_glow() -> float:
	return 0.0


# ---------------------------------------------------------------- retexture

## Greybox albedo -> wreck material. Emissive ones (exit frames, ember, core) are left alone.
func _material_for(m: StandardMaterial3D) -> Material:
	if m.emission_enabled:
		return null
	var c: Color = m.albedo_color
	var key: String = "%d,%d,%d" % [roundi(c.r * 1000.0), roundi(c.g * 1000.0), roundi(c.b * 1000.0)]
	match key:
		"130,135,150": return Mats.wall_dark()  # m_steel
		"240,250,270": return Mats.wall()  # m_steel_mid
		"90,90,105": return Mats.rib()  # m_rib
		"190,190,210": return Mats.floor_plate()  # m_floor (C5A)
		"300,300,320": return Mats.grate(_grate_glow())  # m_grate
		"340,330,320": return Mats.rail_plate()  # m_rail
		"35,35,40": return Mats.rib_dark()  # m_cable (the real look is the sleeve)
		"50,50,55": return Mats.rib_dark()  # m_dark
		"420,400,380": return Mats.surface(Mats.K_WALL, Color(0.40, 0.38, 0.36), Mats.RUST, 0.55, 10.0, "frame")  # m_fuse
		"200,210,230": return Mats.piston()  # m_piston
		"550,380,240": return Mats.surface(Mats.K_WALL, Color(0.52, 0.36, 0.25), Color(0.40, 0.18, 0.08), 0.8, 10.0, "plates", true)  # m_sand: hull skin in daylight
		"200,220,250": return Mats.surface(Mats.K_WALL, Color(0.30, 0.33, 0.37), Mats.RUST, 0.55, 10.0, "frame")  # m_term
		"300,280,240": return Mats.surface(Mats.K_WALL, Color(0.42, 0.40, 0.35), Mats.RUST, 0.55, 10.0, "frame")  # m_cache
	return null


func _retexture(root: Node) -> void:
	for n: Node in root.get_children():
		if n == self:
			continue
		if n is CSGShape3D:
			var sh := n as CSGShape3D
			if sh.material is StandardMaterial3D:
				var repl: Material = _material_for(sh.material as StandardMaterial3D)
				if repl != null:
					sh.material = repl
		_retexture(n)


# ---------------------------------------------------------------- mesh helpers

## Prop meshes get real UVs and the prop version of the material (pipes / machinery / steel bands).
func _prop(mesh: Mesh, mat: Material) -> Array:
	var sm := mat as ShaderMaterial
	if sm != null and (sm.has_meta("prop_band") or String(sm.get_meta("band", "")) != ""):
		return [PropUv.metric(mesh), Mats.as_prop(mat as ShaderMaterial)]
	return [mesh, mat]


func _box(parent: Node, pos: Vector3, size: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO, shadow: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	var pm: Array = _prop(bm, mat)
	mi.mesh = pm[0]
	mi.material_override = pm[1]
	mi.position = pos
	mi.rotation = rot
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _cyl(parent: Node, pos: Vector3, radius: float, height: float, mat: Material, rot: Vector3 = Vector3.ZERO, radius_top: float = -1.0, sides: int = 14) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius if radius_top < 0.0 else radius_top
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = sides
	cm.rings = 1
	var pm: Array = _prop(cm, mat)
	mi.mesh = pm[0]
	mi.material_override = pm[1]
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## Basis whose Y axis runs along `dir` (any length).
func _basis_along(dir: Vector3) -> Basis:
	var y: Vector3 = dir.normalized()
	var helper: Vector3 = Vector3.RIGHT if absf(y.dot(Vector3.RIGHT)) < 0.9 else Vector3.UP
	var x: Vector3 = helper.cross(y).normalized()
	var z: Vector3 = x.cross(y).normalized()
	return Basis(x, y, z)


## A box member from `a` to `b` (local to `parent`) with a `w` x `d` cross-section.
func _beam(parent: Node, a: Vector3, b: Vector3, w: float, d: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(w, a.distance_to(b), d)
	var pm: Array = _prop(bm, mat)
	mi.mesh = pm[0]
	mi.material_override = pm[1]
	mi.transform = Transform3D(_basis_along(b - a), (a + b) * 0.5)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## A round member (pipe) from `a` to `b`.
func _pipe(parent: Node, a: Vector3, b: Vector3, radius: float, mat: Material, radius_b: float = -1.0, sides: int = 12) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	# the mesh's +Y end is `b`
	cm.top_radius = radius if radius_b < 0.0 else radius_b
	cm.bottom_radius = radius
	cm.height = a.distance_to(b)
	cm.radial_segments = sides
	cm.rings = 1
	var pm: Array = _prop(cm, mat)
	mi.mesh = pm[0]
	mi.material_override = pm[1]
	mi.transform = Transform3D(_basis_along(b - a), (a + b) * 0.5)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _multi(parent: Node, mesh: Mesh, mat: Material, xforms: Array[Transform3D]) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	# A mesh scaled per instance (the wall panels) would stretch UVs in metres: it stays in world mode.
	var scaled: bool = xforms.any(func(t: Transform3D) -> bool: return not t.basis.get_scale().is_equal_approx(Vector3.ONE))
	var pm: Array = [mesh, mat] if scaled else _prop(mesh, mat)
	mm.mesh = pm[0]
	mm.instance_count = xforms.size()
	for i: int in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = pm[1]
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)
	return mmi


func _box_mesh(size: Vector3) -> BoxMesh:
	var bm := BoxMesh.new()
	bm.size = size
	return bm


func _cyl_mesh(radius: float, height: float, sides: int = 12) -> CylinderMesh:
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = sides
	cm.rings = 1
	return cm


## Stable pseudo-random 0..1 from an integer.
func _rnd(i: int, salt: int = 0) -> float:
	return fposmod(sin(float(i * 127 + salt * 311) * 12.9898) * 43758.5453, 1.0)


# ---------------------------------------------------------------- shared dressing

## Flanges, feet and a knee brace on a rib/arch column (child of the column box so it follows the box).
## `inward` is +1 when the walkway lies at +x of the column, -1 when it lies at -x.
func _dress_column(col: CSGBox3D, inward: float) -> void:
	var s: Vector3 = col.size
	var half_w: float = s.x * 0.5
	# a flange stiffening each inner face, and a thicker foot plate
	_box(col, Vector3(inward * (half_w + 0.2), 0.0, 0.0), Vector3(0.4, s.y * 0.985, s.z + 0.8), Mats.rib_dark())
	_box(col, Vector3(inward * (half_w + 0.2), 0.0, 0.0), Vector3(0.5, s.y * 0.2, s.z + 1.4), Mats.rib(), Vector3.ZERO)
	_box(col, Vector3(0.0, -s.y * 0.5 + 0.35, 0.0), Vector3(s.x + 1.4, 0.7, s.z + 1.4), Mats.rib_dark())
	# bolt heads on the outer corners, three ranks
	var bolts: Array[Transform3D] = []
	var rows: int = int(s.y / 3.0)
	for r: int in range(rows):
		var y: float = -s.y * 0.5 + 1.5 + r * 3.0
		for side: float in [-1.0, 1.0]:
			bolts.append(Transform3D(Basis.IDENTITY, Vector3(inward * (half_w + 0.45), y, side * (s.z * 0.5 + 0.2))))
	_multi(col, _box_mesh(Vector3(0.25, 0.3, 0.3)), Mats.rib(), bolts)


## Underside flange, end plates and knee braces for a beam spanning between two columns.
func _dress_beam(beam: CSGBox3D, col_inner_x: float, col_depth: float) -> void:
	var s: Vector3 = beam.size
	_box(beam, Vector3(0.0, -s.y * 0.5 - 0.2, 0.0), Vector3(s.x - 1.0, 0.4, s.z + 0.8), Mats.rib_dark())
	for sx: float in [-1.0, 1.0]:
		var a := Vector3(sx * col_inner_x, -s.y * 0.5 - 4.2, 0.0)
		var b := Vector3(sx * (col_inner_x - 3.4), -s.y * 0.5, 0.0)
		_beam(beam, a, b, 0.6, col_depth, Mats.rib_dark())


## A black braided sleeve over a cable box. The cable's +Y end is the thick one if `thick_at_top`.
func _sleeve(cable_node: CSGBox3D, r_thin: float, r_thick: float, thick_at_top: bool) -> void:
	var len_m: float = cable_node.size.y
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_thick if thick_at_top else r_thin
	cm.bottom_radius = r_thin if thick_at_top else r_thick
	cm.height = len_m
	cm.radial_segments = 14
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = Mats.cable(len_m)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cable_node.add_child(mi)
	# clamps: steel straps along the sleeve every ~9 m
	var xf: Array[Transform3D] = []
	var count: int = maxi(int(len_m / 9.0), 1)
	for i: int in range(count):
		var t: float = (float(i) + 0.5) / float(count)
		var y: float = -len_m * 0.5 + t * len_m
		xf.append(Transform3D(Basis.IDENTITY, Vector3(0.0, y, 0.0)))
	var strap := CylinderMesh.new()
	var rr: float = lerpf(r_thin, r_thick, 0.5 if thick_at_top else 0.5) + 0.12
	strap.top_radius = rr
	strap.bottom_radius = rr
	strap.height = 0.5
	strap.radial_segments = 14
	strap.rings = 1
	_multi(cable_node, strap, Mats.rib(), xf)
