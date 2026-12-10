extends "res://art/env/level5/l5_dress_base.gd"
## Dresses the Spine Catwalk (C5B, #605): a girder bridge over the glowing core. Trussed ramps and landings,
## guard rails with handrails and stiffeners, riveted chamber walls with pipe stacks, flanged shudder arches,
## a ribbed core with an open spoked cap, and the black braided siphon cables coming down from the ceiling into it
## (the same cables as Levels 1-4, ending here). Visual only: nothing collides and no existing node moves.

const CEIL_Y := 41.0
const CORE := Vector3(0.0, -8.0, -170.0)
const CORE_R := 15.0
const CORE_TOP := 7.0
## Girder posts under the bridge: (z, top y of the bridge above them).
const POSTS: Array[Vector2] = [Vector2(-60.0, 2.4), Vector2(-106.0, 5.4), Vector2(-154.0, 9.4), Vector2(-205.0, 13.4)]


func _dress() -> void:
	_dress_ramps_and_decks()
	_dress_rails()
	_dress_girders()
	_dress_arches()
	_dress_walls()
	_dress_ceiling()
	_dress_core()
	_dress_cables()
	_dress_terminal_and_cache()
	_dress_exit()
	_dress_kit()


func _grate_glow() -> float:
	return 0.5  # the core burns right under the ramps


func _floor(name: String) -> CSGBox3D:
	return scene_root.get_node("Geometry/Floors/" + name) as CSGBox3D


func _dress_ramps_and_decks() -> void:
	for nm: String in ["Ramp1", "Ramp2"]:
		var r: CSGBox3D = _floor(nm)
		var s: Vector3 = r.size
		for sx: float in [-1.0, 1.0]:
			_box(r, Vector3(sx * 3.8, -1.2, 0.0), Vector3(0.5, 1.9, s.z), Mats.rib_dark())
			_box(r, Vector3(sx * 3.8, -0.1, 0.0), Vector3(0.9, 0.2, s.z), Mats.rib())
		var ties: Array[Transform3D] = []
		var n: int = int(s.z / 3.0)
		for i: int in range(n):
			ties.append(Transform3D(Basis.IDENTITY, Vector3(0.0, -0.9, -s.z * 0.5 + 1.5 + i * 3.0)))
		_multi(r, _box_mesh(Vector3(8.0, 0.45, 0.5)), Mats.rib_dark(), ties)
		# diagonal truss under the deck
		for i2: int in range(n - 1):
			var z0: float = -s.z * 0.5 + 1.5 + i2 * 3.0
			var dir: float = 1.0 if i2 % 2 == 0 else -1.0
			_beam(r, Vector3(-3.6 * dir, -0.9, z0), Vector3(3.6 * dir, -0.9, z0 + 3.0), 0.3, 0.3, Mats.rib_dark())
	for nm2: String in ["FoundryExitLanding", "TerminalLanding", "TopDeck"]:
		var d: CSGBox3D = _floor(nm2)
		var ds: Vector3 = d.size
		for sx2: float in [-1.0, 1.0]:
			_box(d, Vector3(sx2 * (ds.x * 0.5 - 0.3), -ds.y * 0.5 - 0.8, 0.0), Vector3(0.6, 2.0, ds.z), Mats.rib_dark())
		var cross: Array[Transform3D] = []
		var cn: int = int(ds.z / 4.0)
		for i3: int in range(cn):
			cross.append(Transform3D(Basis.IDENTITY, Vector3(0.0, -ds.y * 0.5 - 0.3, -ds.z * 0.5 + 2.0 + i3 * 4.0)))
		_multi(d, _box_mesh(Vector3(ds.x - 0.6, 0.5, 0.6)), Mats.rib_dark(), cross)


## Rails are solid guard plates: add a handrail tube, a kick plate and stiffener ribs on the outer face.
func _dress_rails() -> void:
	var floors: Node = scene_root.get_node("Geometry/Floors")
	for n: Node in floors.get_children():
		if not (n is CSGBox3D) or not (n.name.contains("Rail")):
			continue
		var r := n as CSGBox3D
		var s: Vector3 = r.size
		# long rails run along local Z, the short end rails along local X
		var along_z: bool = s.z > s.x
		var length: float = maxf(s.x, s.z)
		var tube_rot: Vector3 = Vector3(PI * 0.5, 0.0, 0.0) if along_z else Vector3(0.0, 0.0, PI * 0.5)
		_cyl(r, Vector3(0.0, s.y * 0.5 + 0.05, 0.0), 0.12, length, Mats.rail(), tube_rot)
		var ribs: Array[Transform3D] = []
		var count: int = maxi(int(length / 3.2), 1)
		for i: int in range(count):
			var t: float = -length * 0.5 + (float(i) + 0.5) * length / float(count)
			ribs.append(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, t) if along_z else Vector3(t, 0.0, 0.0)))
		var rib_size: Vector3 = Vector3(0.7, s.y * 1.05, 0.3) if along_z else Vector3(0.3, s.y * 1.05, 0.7)
		_multi(r, _box_mesh(rib_size), Mats.rib_dark(), ribs)


## Four tall girder posts with flanges, chunky cross-members and an X-braced spine truss between them.
func _dress_girders() -> void:
	var floors: Node = scene_root.get_node("Geometry/Floors")
	var ring_mesh: BoxMesh = _box_mesh(Vector3(4.2, 0.6, 4.2))
	for n: Node in floors.get_children():
		if not n.name.begins_with("Girder_") or not (n is CSGBox3D):
			continue
		var g := n as CSGBox3D
		var rings: Array[Transform3D] = []
		var cnt: int = int(g.size.y / 7.0)
		for i: int in range(cnt):
			rings.append(Transform3D(Basis.IDENTITY, Vector3(0.0, -g.size.y * 0.5 + 3.5 + i * 7.0, 0.0)))
		_multi(g, ring_mesh, Mats.rib_dark(), rings)
		_box(g, Vector3(0.0, g.size.y * 0.5 - 0.4, 0.0), Vector3(5.0, 0.8, 5.0), Mats.rib())
	# spine truss: horizontal chords at two depths and X braces
	var levels: Array[float] = [-10.0, -22.0]
	for li: int in range(levels.size()):
		var y: float = levels[li]
		for pi: int in range(POSTS.size() - 1):
			var z0: float = POSTS[pi].x
			var z1: float = POSTS[pi + 1].x
			_beam(self, Vector3(0.0, y, z0), Vector3(0.0, y, z1), 1.0, 1.0, Mats.rib())
			if li == 0:
				var y1: float = levels[1]
				_beam(self, Vector3(0.0, y, z0), Vector3(0.0, y1, z1), 0.5, 0.5, Mats.rib_dark())
				_beam(self, Vector3(0.0, y1, z0), Vector3(0.0, y, z1), 0.5, 0.5, Mats.rib_dark())


## Shudder arches and hall ribs: same flanges and knee braces as the intake.
func _dress_arches() -> void:
	var arches: Node = scene_root.get_node("Geometry/Ribs/Arches")
	for a: Node in arches.get_children():
		for c: Node in a.get_children():
			if not (c is CSGBox3D):
				continue
			var box := c as CSGBox3D
			if c.name == "ColW":
				_dress_column(box, 1.0)
			elif c.name == "ColE":
				_dress_column(box, -1.0)
			elif c.name == "Beam":
				_dress_beam(box, 11.8, 1.6)
	var ribs: Node = scene_root.get_node("Geometry/Ribs")
	for n: Node in ribs.get_children():
		if n is CSGBox3D and n.name.begins_with("HallRib"):
			_dress_column(n as CSGBox3D, 1.0 if n.name.ends_with("W") else -1.0)


## Chamber walls: big riveted plates, pipe stacks and two long horizontal lines.
func _dress_walls() -> void:
	var xf: Array[Transform3D] = []
	var xf_rust: Array[Transform3D] = []
	var idx: int = 0
	var z: float = 4.0
	while z > -242.0:
		for side: float in [-1.0, 1.0]:
			for row: int in range(9):
				var y: float = -32.0 + row * 8.2
				var d: float = 0.3 + _rnd(idx, 2) * 0.4
				var t := Transform3D(Basis.from_scale(Vector3(d, 7.4, 6.0)), Vector3(side * (44.0 - d * 0.5), y + 3.7, z))
				if _rnd(idx, 4) > 0.7:
					xf_rust.append(t)
				else:
					xf.append(t)
				idx += 1
		z -= 6.4
	var unit := BoxMesh.new()
	unit.size = Vector3.ONE
	var grp := Node3D.new()
	grp.name = "WallPlates"
	add_child(grp)
	_multi(grp, unit, Mats.wall_dark(), xf)
	_multi(grp, unit, Mats.rusty(), xf_rust)
	# vertical pipe stacks with flange rings
	var stacks: Array[Transform3D] = []
	var flanges: Array[Transform3D] = []
	for k: int in range(11):
		var zz: float = -8.0 - k * 22.0
		for side2: float in [-1.0, 1.0]:
			stacks.append(Transform3D(Basis.IDENTITY, Vector3(side2 * 42.4, 3.0, zz)))
			for fy: int in range(8):
				flanges.append(Transform3D(Basis.IDENTITY, Vector3(side2 * 42.4, -28.0 + fy * 9.5, zz)))
	_multi(grp, _cyl_mesh(1.1, 74.0, 12), Mats.rib(), stacks)
	_multi(grp, _cyl_mesh(1.7, 0.8, 12), Mats.rib_dark(), flanges)
	for side3: float in [-1.0, 1.0]:
		for hy: float in [8.0, 26.0]:
			_cyl(self, Vector3(side3 * 41.0, hy, -118.0), 0.8, 246.0, Mats.rusty(), Vector3(PI * 0.5, 0.0, 0.0))


func _dress_ceiling() -> void:
	for k: int in range(18):
		_box(self, Vector3(0.0, CEIL_Y - 0.9, 2.0 - k * 14.0), Vector3(88.0, 1.8, 1.2), Mats.rib_dark())
	for gx: float in [-30.0, -15.0, 0.0, 15.0, 30.0]:
		_box(self, Vector3(gx, CEIL_Y - 1.5, -118.0), Vector3(1.2, 3.0, 250.0), Mats.rib())


## The core: ribbed drum, ring bands, and an open spoked cap so the glow reads from the bridge above.
func _dress_core() -> void:
	scene_root.get_node("Geometry/Story/GlowingCore").set("material", Mats.ember(2.8, 0.12))
	for k: int in range(9):
		var y: float = CORE.y - 14.0 + k * 3.4
		_cyl(self, Vector3(CORE.x, y, CORE.z), CORE_R + 0.45, 0.7, Mats.rib_dark(), Vector3.ZERO, -1.0, 24)
	var ribs: Array[Transform3D] = []
	for k2: int in range(16):
		var a: float = TAU * float(k2) / 16.0
		var b := Basis(Vector3.UP, -a)
		ribs.append(Transform3D(b, CORE + Vector3(cos(a) * (CORE_R + 0.5), 0.0, sin(a) * (CORE_R + 0.5))))
	_multi(self, _box_mesh(Vector3(0.9, 30.0, 1.4)), Mats.rib(), ribs)
	# cap: outer ring, inner ring and spokes at the top of the drum (open, so the ember shows through)
	var top: Vector3 = Vector3(CORE.x, CORE_TOP + 0.5, CORE.z)
	var tm := TorusMesh.new()
	tm.inner_radius = CORE_R - 0.4
	tm.outer_radius = CORE_R + 0.9
	tm.rings = 24
	tm.ring_segments = 8
	var outer := MeshInstance3D.new()
	outer.mesh = tm
	outer.material_override = Mats.rib()
	outer.position = top
	add_child(outer)
	var tm2 := TorusMesh.new()
	tm2.inner_radius = 6.2
	tm2.outer_radius = 7.2
	tm2.rings = 20
	tm2.ring_segments = 8
	var inner := MeshInstance3D.new()
	inner.mesh = tm2
	inner.material_override = Mats.rib_dark()
	inner.position = top
	add_child(inner)
	for k3: int in range(8):
		var ang: float = TAU * float(k3) / 8.0 + 0.2
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		_beam(self, top + dir * 6.5, top + dir * (CORE_R - 0.3), 0.9, 0.7, Mats.rib_dark())
	# a hub at the centre
	_cyl(self, top + Vector3(0.0, 0.3, 0.0), 2.2, 1.0, Mats.rib(), Vector3.ZERO, -1.0, 16)


## Eight thick braided cables drop from the ceiling and plunge into the core: the story's end.
func _dress_cables() -> void:
	var angles: Array[float] = [20.0, 45.0, 135.0, 160.0, 200.0, 225.0, 315.0, 340.0]
	for i: int in range(angles.size()):
		var a: float = deg_to_rad(angles[i])
		var r: float = 12.8 + _rnd(i, 5) * 1.6
		var x: float = cos(a) * r
		var zc: float = CORE.z + sin(a) * r
		if absf(x) < 6.5:
			x = signf(x) * 6.5
		var top := Vector3(x, CEIL_Y, zc)
		var bottom := Vector3(x * 0.92, CORE_TOP + 0.2, zc)
		var length: float = top.distance_to(bottom)
		_pipe(self, bottom, top, 1.55, Mats.cable(length), 0.8, 14)
		# steel straps along the run
		var straps: Array[Transform3D] = []
		for k: int in range(6):
			var t: float = (float(k) + 0.5) / 6.0
			straps.append(Transform3D(Basis.IDENTITY, bottom.lerp(top, t)))
		_multi(self, _cyl_mesh(lerpf(1.7, 1.0, 0.5), 0.5, 14), Mats.rib(), straps)
		# a collar where the cable meets the cap and a ceiling plate where it leaves
		_cyl(self, bottom + Vector3(0.0, 0.3, 0.0), 2.1, 1.0, Mats.rib_dark(), Vector3.ZERO, -1.0, 14)
		_cyl(self, top - Vector3(0.0, 0.6, 0.0), 1.6, 1.2, Mats.rib_dark(), Vector3.ZERO, -1.0, 14)


func _dress_terminal_and_cache() -> void:
	var term: Node3D = scene_root.get_node("SkillTerminal") as Node3D
	_box(term, Vector3(0.0, 1.55, 0.05), Vector3(2.1, 1.3, 0.35), Mats.rib_dark())
	_box(term, Vector3(0.0, 1.1, 0.5), Vector3(1.7, 0.12, 0.5), Mats.rib())
	for sx: float in [-1.0, 1.0]:
		_box(term, Vector3(sx * 1.1, 0.7, 0.0), Vector3(0.25, 1.4, 1.6), Mats.rib())
	_box(term, Vector3(0.0, 2.45, 0.1), Vector3(2.3, 0.2, 0.7), Mats.rib())
	var cache: Node3D = scene_root.get_node("SupplyCache") as Node3D
	for sx2: float in [-1.0, 1.0]:
		_box(cache, Vector3(sx2 * 1.1, 0.45, 0.0), Vector3(0.18, 0.96, 1.7), Mats.rib_dark())
	_box(cache, Vector3(0.0, 0.95, 0.0), Vector3(3.4, 0.14, 1.8), Mats.rib())
	_box(cache, Vector3(0.0, 0.45, -0.88), Vector3(3.3, 0.5, 0.1), Mats.rib_dark())


## Dark piers either side of the boss-hall frame so the warm-white frame is the brightest shape in view.
func _dress_exit() -> void:
	for sx: float in [-1.0, 1.0]:
		_box(self, Vector3(sx * 9.8, 20.0, -229.0), Vector3(2.6, 30.0, 2.6), Mats.rib())
		_box(self, Vector3(sx * 9.8, 14.4, -229.0), Vector3(3.4, 0.8, 3.4), Mats.rib_dark())
	_box(self, Vector3(0.0, 28.0, -229.0), Vector3(22.0, 3.0, 2.6), Mats.rib_dark())
	_box(self, Vector3(0.0, 19.5, -242.7), Vector3(11.2, 11.0, 0.4), Mats.rib_dark())


# ---------------------------------------------------------------- base08 kit (#857)

## `node`-local transform -> this dresser's space.
func _to_dress(node: Node3D, local: Transform3D) -> Transform3D:
	return global_transform.affine_inverse() * node.global_transform * local


## The artists' catwalk rails, corners, stair runs, ducts, louvre walls, window frames and platforms. All of it
## stays off the walking line (x = 0) and is visual only; the wreck palette replaces the kit's slate trim.
func _dress_kit() -> void:
	var put: Dictionary = {}
	# low kit rails along the inner edge of both ramps and the top deck
	for nm: String in ["Ramp1", "Ramp2"]:
		var r: CSGBox3D = _floor(nm)
		for sx: float in [-1.0, 1.0]:
			for i: int in range(int(r.size.z / 1.28) - 1):
				var z: float = -r.size.z * 0.5 + 1.28 * (float(i) + 1.0)
				_kit_add(put, "b08_catwalk_rail_1m", _to_dress(r, _kit_xf(Vector3(sx * 3.55, r.size.y * 0.5, z))))
	var deck: CSGBox3D = _floor("TopDeck")
	var exit_l: CSGBox3D = _floor("FoundryExitLanding")
	var term: CSGBox3D = _floor("TerminalLanding")
	for sx2: float in [-1.0, 1.0]:
		for i2: int in range(int(deck.size.z / 1.28) - 1):
			_kit_add(put, "b08_catwalk_rail_1m", _to_dress(deck, _kit_xf(Vector3(sx2 * 7.5, 0.6, -deck.size.z * 0.5 + 1.28 * (float(i2) + 1.0)))))
		for i3: int in range(int(term.size.z / 1.28) - 2):
			_kit_add(put, "b08_catwalk_rail_1m", _to_dress(term, _kit_xf(Vector3(sx2 * 10.5, 0.6, -term.size.z * 0.5 + 1.28 * (float(i3) + 1.5)))))
		for i4: int in range(int(exit_l.size.z / 1.28) - 2):
			_kit_add(put, "b08_catwalk_rail_1m", _to_dress(exit_l, _kit_xf(Vector3(sx2 * 14.5, 1.0, -exit_l.size.z * 0.5 + 1.28 * (float(i4) + 1.5)))))
		# landing end rails (2 m runs) and the four kinds of corner
		for k: int in range(3):
			var x: float = sx2 * (4.6 + 2.56 * k)
			_kit_add(put, "b08_catwalk_rail_2m", _to_dress(term, _kit_xf(Vector3(x, 0.6, term.size.z * 0.5 - 1.0), 90.0)))
			_kit_add(put, "b08_catwalk_rail_2m_b", _to_dress(term, _kit_xf(Vector3(x, 0.6, -term.size.z * 0.5 + 1.0), 90.0)))
		var yaw: float = 0.0 if sx2 < 0.0 else 90.0
		_kit_add(put, "b08_catwalk_rail_corner", _to_dress(term, _kit_xf(Vector3(sx2 * 10.5, 0.6, term.size.z * 0.5 - 1.0), yaw)))
		_kit_add(put, "b08_catwalk_rail_corner_b", _to_dress(term, _kit_xf(Vector3(sx2 * 10.5, 0.6, -term.size.z * 0.5 + 1.0), yaw + 90.0)))
		_kit_add(put, "b08_catwalk_rail_corner_c", _to_dress(deck, _kit_xf(Vector3(sx2 * 7.5, 0.6, -deck.size.z * 0.5 + 1.0), yaw + 90.0)))
		_kit_add(put, "b08_catwalk_rail_pocket", _to_dress(exit_l, _kit_xf(Vector3(sx2 * 14.5, 1.0, exit_l.size.z * 0.5 - 1.0), yaw)))
	# stair runs: service steps either side of the terminal landing
	var stairs: Array[String] = ["b08_stair_run_long", "b08_stair_run_short", "b08_stair_run_mid", "b08_stair_run_narrow_long", "b08_stair_run_wide_short", "b08_stair_run_wide_mid"]
	for sx3: float in [-1.0, 1.0]:
		for i5: int in range(stairs.size()):
			_kit_add(put, stairs[i5], _to_dress(term, _kit_xf(Vector3(sx3 * 8.0, 0.6, -term.size.z * 0.5 + 4.0 + i5 * 4.6), -sx3 * 90.0, 1.4)))
	# wall furniture on the chamber walls, between the pipe stacks
	var ducts: Array[String] = ["b08_duct_2p5x0p5x0p25", "b08_duct_2x0p375x0p625", "b08_duct_1x0p625x0p5", "b08_duct_1p25x0p5x0p25", "b08_duct_1x0p25x0p375"]
	for k2: int in range(11):
		var zz: float = -19.0 - 22.0 * k2
		for sx4: float in [-1.0, 1.0]:
			var wx: float = sx4 * 43.0
			var face: float = 0.0 if sx4 < 0.0 else 180.0
			match k2 % 4:
				0: _kit_add(put, "b08_window_frame_wide", _kit_xf(Vector3(wx, 6.0, zz), face, 3.4))
				1: _kit_add(put, "b08_window_frame_square", _kit_xf(Vector3(wx, 6.0, zz), face, 3.4))
				2: _kit_add(put, "b08_louvre_wall", _kit_xf(Vector3(wx, 24.0, zz), face, 3.4))
				3: _kit_add(put, "b08_louvre_wall_b", _kit_xf(Vector3(wx, 24.0, zz), face, 3.4))
			_kit_add(put, ducts[(k2 + int(sx4 + 1.0)) % ducts.size()], _kit_xf(Vector3(wx, 16.0 + (k2 % 3) * 3.0, zz + 6.0), face, 3.0))
	# gantry platforms beside the core
	for sx5: float in [-1.0, 1.0]:
		for pz: float in [-130.0, -190.0]:
			_kit_add(put, "b08_platform_deck", _kit_xf(Vector3(sx5 * 33.0, 10.0, pz), 0.0, 2.0))
		_kit_add(put, "b08_platform_walled", _kit_xf(Vector3(sx5 * 33.0, -34.0, -160.0), 0.0, 1.3))
	var rail_mat: Material = Mats.rib()
	var mats: Dictionary = {}
	for piece: String in put:
		if piece.contains("duct") or piece.contains("louvre") or piece.contains("window"):
			mats[piece] = Mats.wall_dark()
		elif piece.contains("stair") or piece.contains("platform"):
			mats[piece] = Mats.rib_dark()
	var holder := Node3D.new()
	holder.name = "KitDress"
	add_child(holder)
	_kit_flush(holder, put, rail_mat, mats, 140.0)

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
