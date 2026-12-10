extends "res://art/env/level5/l5_dress_base.gd"
## Dresses the Breach Intake (C5A, #605): a torn hull breach, dark steel ribs with flanges and knee braces,
## riveted wall plating, steam lines along the walls, roof girders, pistons with rings and bolts, fuse banks with
## conduit, black braided siphon cables that thicken toward the furnace manifold, and a caged furnace mouth.
## Visual only: nothing here collides and no existing node moves.

## Floor height along the walk: (z, y) breakpoints from the scene's ramps.
const FLOOR_PTS: Array[Vector2] = [
	Vector2(-40.0, 0.0), Vector2(-120.0, -10.0), Vector2(-150.0, -10.0), Vector2(-200.0, -16.0), Vector2(-228.0, -16.0),
]
const ROOF_Y := 22.0


func _floor_y(z: float) -> float:
	if z >= FLOOR_PTS[0].x:
		return FLOOR_PTS[0].y
	for i: int in range(FLOOR_PTS.size() - 1):
		var a: Vector2 = FLOOR_PTS[i]
		var b: Vector2 = FLOOR_PTS[i + 1]
		if z <= a.x and z >= b.x:
			return lerpf(a.y, b.y, (a.x - z) / (a.x - b.x))
	return FLOOR_PTS[FLOOR_PTS.size() - 1].y


func _grate_glow() -> float:
	return 0.18  # the foundry's heat coming up through the overlook deck


func _dress() -> void:
	_dress_ribs()
	_dress_walls()
	_dress_pipes()
	_dress_roof()
	_dress_breach()
	_dress_pistons()
	_dress_fuse_banks()
	_dress_cables()
	_dress_furnace()
	_dress_overlook()
	_dress_kit()


func _dress_ribs() -> void:
	var ribs: Node = scene_root.get_node("Geometry/Ribs")
	for n: Node in ribs.get_children():
		if not (n is CSGBox3D):
			continue
		var box := n as CSGBox3D
		if n.name.ends_with("W"):
			_dress_column(box, 1.0)
		elif n.name.ends_with("E"):
			_dress_column(box, -1.0)
		elif n.name.ends_with("Beam"):
			_dress_beam(box, 13.8, 1.2)


## Riveted plate panels on the inner wall faces, in four bands from the floor up.
func _dress_walls() -> void:
	var xf: Array[Transform3D] = []
	var xf_rust: Array[Transform3D] = []
	var idx: int = 0
	var z: float = -44.0
	while z > -226.0:
		for side: float in [-1.0, 1.0]:
			for band: int in range(4):
				var y: float = _floor_y(z) + 1.6 + band * 4.9
				var h: float = 3.6 + _rnd(idx, 1) * 1.0
				var d: float = 0.18 + _rnd(idx, 2) * 0.16
				var t := Transform3D(Basis.from_scale(Vector3(d, h, 3.0 + _rnd(idx, 3) * 0.6)), Vector3(side * (14.95 - d * 0.5), y + h * 0.5, z))
				if _rnd(idx, 4) > 0.72:
					xf_rust.append(t)
				else:
					xf.append(t)
				idx += 1
		z -= 3.8
	var unit := BoxMesh.new()
	unit.size = Vector3.ONE
	var wall_group := Node3D.new()
	wall_group.name = "WallPlates"
	add_child(wall_group)
	_multi(wall_group, unit, Mats.wall_dark(), xf)
	_multi(wall_group, unit, Mats.rusty(), xf_rust)


## Two steam lines and a conduit along each wall, clamped at every rib.
func _dress_pipes() -> void:
	var runs: Array[Vector3] = [Vector3(2.2, 0.5, 0.0), Vector3(3.5, 0.3, 0.0), Vector3(5.6, 0.22, 0.0)]
	for side: float in [-1.0, 1.0]:
		for r: Vector3 in runs:
			var x: float = side * (13.1 - r.z)
			for i: int in range(FLOOR_PTS.size() - 1):
				var a: Vector2 = FLOOR_PTS[i]
				var b: Vector2 = FLOOR_PTS[i + 1]
				_pipe(self, Vector3(x, a.y + r.x, a.x), Vector3(x, b.y + r.x, b.x), r.y, Mats.rib() if r.y > 0.4 else Mats.rusty())
			# a flange collar at every breakpoint
			for p: Vector2 in FLOOR_PTS:
				_cyl(self, Vector3(x, p.y + r.x, p.x), r.y + 0.14, 0.35, Mats.rib_dark(), Vector3(PI * 0.5, 0.0, 0.0))
	# clamps where the lines cross each rib
	var clamps: Array[Transform3D] = []
	for i: int in range(13):
		var rz: float = -46.0 - 14.0 * i
		for side: float in [-1.0, 1.0]:
			clamps.append(Transform3D(Basis.IDENTITY, Vector3(side * 13.1, _floor_y(rz) + 2.85, rz)))
	_multi(self, _box_mesh(Vector3(0.8, 3.4, 0.4)), Mats.rib_dark(), clamps)


## Cross girders between the ribs and three long girders under the roof.
func _dress_roof() -> void:
	for i: int in range(13):
		var zz: float = -53.0 - 14.0 * i
		_box(self, Vector3(0.0, ROOF_Y - 0.7, zz), Vector3(30.0, 1.4, 0.7), Mats.rib_dark())
	for gx: float in [-11.5, 0.0, 11.5]:
		_box(self, Vector3(gx, ROOF_Y - 1.0, -134.0), Vector3(0.9, 2.0, 188.0), Mats.rib())


## The torn breach: jagged plate teeth hanging from the header, bent jamb plates and a fallen beam.
func _dress_breach() -> void:
	var i: int = 0
	var x: float = -14.4
	while x < 14.5:
		var h: float = 1.2 + _rnd(i, 7) * 2.6
		var tilt: float = (_rnd(i, 8) - 0.5) * 0.5
		_box(self, Vector3(x, 12.0 - h * 0.5, -39.15), Vector3(0.9 + _rnd(i, 9) * 0.6, h, 0.5), Mats.rusty(), Vector3(0.0, 0.0, tilt))
		x += 1.5
		i += 1
	for side: float in [-1.0, 1.0]:
		for k: int in range(4):
			var h2: float = 3.0 + _rnd(k + 20, 3) * 4.0
			_box(self, Vector3(side * (14.2 - k * 0.15), h2 * 0.5, -39.3 + k * 0.35), Vector3(1.4 + _rnd(k, 5) * 0.8, h2, 0.5), Mats.rusty(), Vector3(0.0, 0.0, side * (0.05 + k * 0.03)))
	# a sagging girder across the opening and spilled plates in the yard
	_beam(self, Vector3(-14.0, 11.3, -38.4), Vector3(9.0, 9.4, -38.4), 0.8, 0.8, Mats.rib())
	for k2: int in range(7):
		var zz: float = -10.0 - k2 * 3.6
		_box(self, Vector3(-11.5 + _rnd(k2, 11) * 1.5, 0.4, zz), Vector3(2.6, 0.7 + _rnd(k2, 12) * 0.8, 2.0), Mats.rusty(), Vector3(0.0, (_rnd(k2, 13) - 0.5) * 0.9, 0.12))
		_box(self, Vector3(11.0 + _rnd(k2, 14) * 1.8, 0.4, zz - 1.4), Vector3(2.2, 0.6 + _rnd(k2, 15) * 0.9, 2.4), Mats.rusty(), Vector3(0.0, (_rnd(k2, 16) - 0.5) * 0.9, -0.1))


func _dress_pistons() -> void:
	var bolt_mesh: CylinderMesh = _cyl_mesh(0.2, 0.4, 8)
	var ring_mesh: CylinderMesh = _cyl_mesh(1.5, 0.4, 14)
	for n: Node in get_tree().get_nodes_in_group(&"piston"):
		if not (n is Node3D) or not scene_root.is_ancestor_of(n):
			continue
		var p := n as Node3D
		# the head's underside: a dark face plate and a ring of bolts
		_cyl(p, Vector3(0.0, -1.6, 0.0), 2.6, 0.25, Mats.rib_dark(), Vector3.ZERO, -1.0, 16)
		_cyl(p, Vector3(0.0, -1.0, 0.0), 3.55, 0.7, Mats.rib(), Vector3.ZERO, -1.0, 16)
		var bolts: Array[Transform3D] = []
		for k: int in range(12):
			var a: float = TAU * float(k) / 12.0
			bolts.append(Transform3D(Basis.IDENTITY, Vector3(cos(a) * 3.0, -1.8, sin(a) * 3.0)))
		_multi(p, bolt_mesh, Mats.rib(), bolts)
		# rings on the shaft
		var rings: Array[Transform3D] = []
		for k2: int in range(9):
			rings.append(Transform3D(Basis.IDENTITY, Vector3(0.0, 5.0 + k2 * 3.8, 0.0)))
		_multi(p, ring_mesh, Mats.rib_dark(), rings)
		# fixed guide housing hung from the roof: the shaft slides through it
		var wp: Vector3 = p.position
		_cyl(self, Vector3(wp.x, ROOF_Y - 1.8, wp.z), 2.7, 3.6, Mats.rib(), Vector3.ZERO, -1.0, 16)
		_cyl(self, Vector3(wp.x, ROOF_Y - 3.8, wp.z), 3.1, 0.6, Mats.rib_dark(), Vector3.ZERO, -1.0, 16)


func _dress_fuse_banks() -> void:
	for n: Node in get_tree().get_nodes_in_group(&"fuse_bank"):
		if not (n is CSGBox3D) or not scene_root.is_ancestor_of(n):
			continue
		var bank := n as CSGBox3D
		var inward: float = 1.0 if bank.position.x < 0.0 else -1.0
		# hood, vent louvres and a conduit up into the roof
		_box(bank, Vector3(0.0, 1.45, 0.0), Vector3(1.9, 0.3, 2.7), Mats.rib())
		for k: int in range(4):
			_box(bank, Vector3(inward * 0.86, 0.9 - k * 0.3, 0.7), Vector3(0.1, 0.1, 0.8), Mats.rib_dark())
		_box(bank, Vector3(inward * 0.9, -0.3, -0.7), Vector3(0.14, 0.7, 0.5), Mats.rib())
		var top_y: float = bank.global_position.y + 1.6
		var len_m: float = ROOF_Y - top_y
		_cyl(bank, Vector3(-inward * 0.2, 1.6 + len_m * 0.5, 0.0), 0.22, len_m, Mats.rusty())


## Black braided sleeves over the siphon cables, thin at the breach and fat where they meet the manifold.
func _dress_cables() -> void:
	for n: Node in get_tree().get_nodes_in_group(&"siphon_cable"):
		if not (n is CSGBox3D) or not scene_root.is_ancestor_of(n):
			continue
		var c := n as CSGBox3D
		if n.name.ends_with("Run"):
			# runs along -Z: +Y end is the manifold end
			_sleeve(c, 0.52, 0.8, true)
		else:
			_sleeve(c, 0.8, 1.45, true)
	# the manifold: a cage and a collar swallowing the cable ends
	var mp: Vector3 = (scene_root.get_node("Cables/FurnaceManifold") as Node3D).global_position
	scene_root.get_node("Cables/FurnaceManifold").set("material", Mats.ember(2.2, 0.35))
	_cyl(self, mp + Vector3(0.0, 4.2, 0.0), 3.4, 3.2, Mats.rib(), Vector3.ZERO, 2.6, 16)
	_cyl(self, mp + Vector3(0.0, 5.9, 0.0), 3.9, 0.6, Mats.rib_dark(), Vector3.ZERO, -1.0, 16)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_box(self, mp + Vector3(sx * 3.2, 0.0, sz * 3.2), Vector3(0.9, 8.6, 0.9), Mats.rib_dark())
	for k: int in range(3):
		_box(self, mp + Vector3(0.0, -3.2 + k * 3.2, 0.0), Vector3(7.0, 0.5, 7.0), Mats.rib_dark())


## The furnace mouth: ember crust framed by dark bars and two arch frames layered in depth.
func _dress_furnace() -> void:
	scene_root.get_node("Geometry/Story/FurnaceGlow").set("material", Mats.ember(2.6, 0.16))
	for k: int in range(9):
		var x: float = -13.0 + k * 3.25
		_box(self, Vector3(x, -36.0, -286.8), Vector3(0.9, 30.0, 0.9), Mats.rib_dark())
	for k2: int in range(4):
		_box(self, Vector3(0.0, -48.0 + k2 * 8.0, -286.8), Vector3(28.0, 0.7, 0.9), Mats.rib_dark())
	# a taller ember vent higher on the far wall: the lower glow hides behind the overlook rail, this one reads
	# over it from the whole descent. Framed by dark bars so it is a furnace mouth, not a lamp.
	var vent := MeshInstance3D.new()
	var vm := BoxMesh.new()
	vm.size = Vector3(22.0, 26.0, 0.4)
	vent.mesh = vm
	vent.material_override = Mats.ember(2.4, 0.2)
	vent.position = Vector3(0.0, -2.0, -291.6)
	vent.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(vent)
	for k3: int in range(8):
		_box(self, Vector3(-9.6 + k3 * 2.75, -2.0, -290.9), Vector3(0.7, 26.0, 0.6), Mats.rib_dark())
	_box(self, Vector3(0.0, 11.5, -290.9), Vector3(23.0, 1.2, 0.8), Mats.rib_dark())
	_box(self, Vector3(0.0, -15.5, -290.9), Vector3(23.0, 1.2, 0.8), Mats.rib_dark())
	for zz: float in [-272.0, -280.0]:
		for sx: float in [-1.0, 1.0]:
			_box(self, Vector3(sx * 12.5, -34.0, zz), Vector3(2.2, 44.0, 2.2), Mats.rib())
		_box(self, Vector3(0.0, -13.0, zz), Vector3(27.0, 2.2, 2.2), Mats.rib())
		_box(self, Vector3(0.0, -52.0, zz), Vector3(27.0, 2.0, 2.0), Mats.rib_dark())


## The overlook: a rail with handrail tube and posts, and a stack of grating at the deck lip.
func _dress_overlook() -> void:
	var z: float = -228.5
	_cyl(self, Vector3(0.0, -13.9, z), 0.14, 29.6, Mats.rail(), Vector3(0.0, 0.0, PI * 0.5))
	var posts: Array[Transform3D] = []
	for k: int in range(11):
		posts.append(Transform3D(Basis.IDENTITY, Vector3(-14.0 + k * 2.8, -14.6, z)))
	_multi(self, _box_mesh(Vector3(0.3, 2.2, 0.4)), Mats.rib_dark(), posts)
	for sx: float in [-1.0, 1.0]:
		_box(self, Vector3(sx * 14.8, -15.5, -214.0), Vector3(0.4, 2.2, 28.0), Mats.rib_dark())


# ---------------------------------------------------------------- base08 kit (#857)

func _to_dress(node: Node3D, local: Transform3D) -> Transform3D:
	return global_transform.affine_inverse() * node.global_transform * local


## The artists' rails, corners, stair runs, ducts, louvre walls, window frames and platforms along the descent.
## Everything stays off the walking line (x = 0) and is visual only; the wreck palette replaces the kit's slate.
func _dress_kit() -> void:
	var put: Dictionary = {}
	var floors: Node = scene_root.get_node("Geometry/Floors")
	# low kit rails along both walls of the two ramps
	for nm: String in ["IntakeRamp1", "IntakeRamp2"]:
		var r: CSGBox3D = floors.get_node(nm) as CSGBox3D
		for sx: float in [-1.0, 1.0]:
			for i: int in range(int(r.size.z / 1.28) - 1):
				_kit_add(put, "b08_catwalk_rail_1m", _to_dress(r, _kit_xf(Vector3(sx * 13.2, r.size.y * 0.5, -r.size.z * 0.5 + 1.28 * (float(i) + 1.0)))))
	# overlook: a 2 m rail run along the drop and corners at both ends
	var od: CSGBox3D = floors.get_node("OverlookDeck") as CSGBox3D
	for k: int in range(10):
		var x: float = -11.5 + k * 2.56
		var piece: String = "b08_catwalk_rail_2m" if k % 2 == 0 else "b08_catwalk_rail_2m_b"
		_kit_add(put, piece, _to_dress(od, _kit_xf(Vector3(x, 1.0, -od.size.z * 0.5 + 1.2), 90.0)))
	_kit_add(put, "b08_catwalk_rail_corner", _to_dress(od, _kit_xf(Vector3(-13.6, 1.0, -od.size.z * 0.5 + 1.2), 0.0)))
	_kit_add(put, "b08_catwalk_rail_corner_b", _to_dress(od, _kit_xf(Vector3(13.6, 1.0, -od.size.z * 0.5 + 1.2), 90.0)))
	# the piston hall: raised plates with service stairs up to them
	var ph: CSGBox3D = floors.get_node("PistonHallFloor") as CSGBox3D
	var stairs: Array[String] = ["b08_stair_run_long", "b08_stair_run_short", "b08_stair_run_mid", "b08_stair_run_narrow_long", "b08_stair_run_wide_short", "b08_stair_run_wide_mid"]
	for sx2: float in [-1.0, 1.0]:
		_kit_add(put, "b08_platform_deck", _to_dress(ph, _kit_xf(Vector3(sx2 * 11.5, 1.0, 0.0), 0.0, 1.2)))
		for i2: int in range(stairs.size()):
			_kit_add(put, stairs[i2], _to_dress(ph, _kit_xf(Vector3(sx2 * 7.6, 1.0, -12.5 + i2 * 5.0), sx2 * 90.0, 1.3)))
	# wall furniture between the ribs: ducts low, louvres and window frames higher up
	var ducts: Array[String] = ["b08_duct_2p5x0p5x0p25", "b08_duct_2x0p375x0p625", "b08_duct_1x0p625x0p5", "b08_duct_1p25x0p5x0p25", "b08_duct_1x0p25x0p375"]
	for k2: int in range(12):
		var zz: float = -53.0 - 14.0 * k2
		var fy: float = _floor_y(zz)
		for sx3: float in [-1.0, 1.0]:
			var wx: float = sx3 * 14.2
			var face: float = 0.0 if sx3 < 0.0 else 180.0
			_kit_add(put, ducts[(k2 + int(sx3 + 1.0)) % ducts.size()], _kit_xf(Vector3(wx, fy + 0.1, zz + 2.0), face, 1.8))
			match k2 % 4:
				0: _kit_add(put, "b08_window_frame_wide", _kit_xf(Vector3(wx, fy + 11.0, zz), face, 2.2))
				1: _kit_add(put, "b08_louvre_wall", _kit_xf(Vector3(wx, fy + 10.0, zz), face, 2.4))
				2: _kit_add(put, "b08_window_frame_square", _kit_xf(Vector3(wx, fy + 11.0, zz), face, 2.2))
				3: _kit_add(put, "b08_louvre_wall_b", _kit_xf(Vector3(wx, fy + 10.0, zz), face, 2.4))
	var mats: Dictionary = {}
	for piece2: String in put:
		if piece2.contains("duct") or piece2.contains("louvre") or piece2.contains("window"):
			mats[piece2] = Mats.wall_dark()
		elif piece2.contains("stair") or piece2.contains("platform"):
			mats[piece2] = Mats.rib_dark()
	var holder := Node3D.new()
	holder.name = "KitDress"
	add_child(holder)
	_kit_flush(holder, put, Mats.rib(), mats, 140.0)

const KIT_DIR := "res://art/env/kit_base08/"
static var _kit_meshes: Dictionary = {}


## A kit piece's mesh (no kit collision; the walk scenes keep their own boxes). Cached.
func _kit_mesh(piece: String) -> Mesh:
	if _kit_meshes.has(piece):
		return _kit_meshes[piece] as Mesh
	var path: String = KIT_DIR + piece + ".glb"
	var found: Mesh = null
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
		push_error("l5 kit dress: failed to load %s" % path)
		return null
	for n: Node in [inst] + inst.find_children("*", "MeshInstance3D", true, false):
		if n is MeshInstance3D and found == null:
			found = (n as MeshInstance3D).mesh
	inst.free()
	_kit_meshes[piece] = found
	return found


## Yaw (degrees), uniform scale, position.
func _kit_xf(pos: Vector3, yaw_deg: float = 0.0, s: float = 1.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_deg)).scaled(Vector3(s, s, s)), pos)


func _kit_add(put: Dictionary, piece: String, t: Transform3D) -> void:
	if not put.has(piece):
		put[piece] = [] as Array[Transform3D]
	(put[piece] as Array).append(t)


## One MultiMesh draw per piece, named after it (meta `kit_piece`; the placements ride along as `kit_xforms`
## because the headless dummy renderer keeps no instance transforms).
func _kit_flush(parent: Node, put: Dictionary, default_mat: Material, mats: Dictionary, view_end: float) -> void:
	for piece: String in put:
		var m: Mesh = _kit_mesh(piece)
		var xforms: Array[Transform3D] = []
		xforms.assign(put[piece] as Array)
		if m == null or xforms.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = m
		mm.instance_count = xforms.size()
		for i: int in range(xforms.size()):
			mm.set_instance_transform(i, xforms[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = piece
		mmi.set_meta(&"kit_piece", piece)
		mmi.set_meta(&"kit_xforms", xforms)
		mmi.multimesh = mm
		mmi.material_override = mats.get(piece, default_mat) as Material
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = view_end
		parent.add_child(mmi)
