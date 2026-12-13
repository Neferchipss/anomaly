extends "res://ui/cinematic/opening/page1/opening_panel.gd"
## Panel 3: a steel tray by your head. A grey severed hand with a tag, a dropper above. One amber
## drop falls and the hand snaps shut, thrusting out of the frame (`BreakOut` is the part that may be
## drawn over the panel border).

const DRIP_START := 1.5
const DRIP_LAND := 2.15
const SNAP := 2.3
## Per finger: root in the palm, heading in degrees, segment lengths, radius.
const FINGERS: Array = [
	[Vector3(0.20, 0.0, -0.34), 14.0, [0.30, 0.22, 0.17], 0.085],
	[Vector3(0.27, 0.0, -0.13), 4.0, [0.36, 0.26, 0.19], 0.09],
	[Vector3(0.27, 0.0, 0.08), -5.0, [0.34, 0.25, 0.18], 0.088],
	[Vector3(0.21, 0.0, 0.28), -16.0, [0.27, 0.20, 0.16], 0.077],
	[Vector3(-0.22, -0.02, 0.33), -52.0, [0.30, 0.24, 0.19], 0.11]]

var _hand: Node3D
var _joints: Array = []
var _skins: Array[MeshInstance3D] = []
var _drop: Node3D
var _splash: MeshInstance3D
var _glow: OmniLight3D


func _build() -> void:
	length_s = 4.5
	_cam_base = look(Vector3(0.35, 2.7, 2.3), Vector3(0.12, 0.28, 0.0))
	shot.fov = 40.0
	_build_tray()
	_build_hand()
	_build_dropper()
	spot(self, Vector3(-2.4, 2.6, -1.2), Vector3(0.1, 0.0, 0.1), Color("e6eef2"), 2.1, 34.0, 8.0)
	spot(self, Vector3(3.0, 1.0, -0.6), Vector3(0.0, 0.1, 0.0), Color("7890a6"), 0.8, 30.0, 8.0, false)


func _build_tray() -> void:
	var steel := comic(Color("6c747a"), true, 0.3)
	box(self, Vector3(9, 0.2, 7), comic(Color("3a2c26")), Vector3(0, -0.32, -0.6))
	box(self, Vector3(2.9, 0.06, 1.9), steel, Vector3(0, -0.17, 0))
	for side: float in [-1.0, 1.0]:
		box(self, Vector3(2.98, 0.2, 0.08), steel, Vector3(0, -0.08, side * 0.95), Vector3(side * 16, 0, 0))
		box(self, Vector3(0.08, 0.2, 1.9), steel, Vector3(side * 1.45, -0.08, 0), Vector3(0, 0, -side * 16))
	# Instruments lying beside the hand.
	for i: int in 2:
		limb(self, Vector3(0.75, -0.11, 0.45 + i * 0.14), Vector3(1.3, -0.11, 0.3 + i * 0.2), 0.022, steel)
	torus(self, 0.06, 0.09, steel, Vector3(0.7, -0.11, 0.47))


func _build_hand() -> void:
	_hand = node(self, Vector3(-0.12, 0.0, 0.0), "BreakOut")
	_hand.add_to_group(&"comic_break")
	var skin := comic(Color("a3a99c"), true, 0.15)
	var dead := comic(Color("5c5a58"))
	var nail := comic(Color("3f4240"), false, 0.6)
	ball(_hand, 0.32, skin, Vector3(0.0, -0.035, 0.0), Vector3(1.15, 0.40, 1.12))
	ball(_hand, 0.17, skin, Vector3(-0.1, 0.0, 0.21), Vector3(1.3, 0.55, 0.9))
	_tube(node(_hand), PackedVector3Array([Vector3(-0.88, -0.02, -0.02), Vector3(-0.62, -0.02, -0.01),
		Vector3(-0.42, -0.02, 0.0), Vector3(-0.2, -0.02, 0.0), Vector3(0.05, -0.03, 0.0)]),
		PackedFloat32Array([0.19, 0.17, 0.16, 0.22, 0.2]), skin)
	cylinder(_hand, 0.2, 0.1, dead, Vector3(-0.88, -0.02, -0.02), Vector3(0, 0, 90))
	cylinder(_hand, 0.06, 0.12, flat(Color("1c1a1b")), Vector3(-0.90, -0.02, -0.02), Vector3(0, 0, 90))
	_joints.clear()
	_skins.clear()
	for finger: Array in FINGERS:
		var parent: Node3D = node(_hand, finger[0])
		parent.rotation.y = deg_to_rad(finger[1])
		var chain: Array = []
		var lengths: Array = finger[2]
		var radius: float = finger[3]
		for s: int in lengths.size():
			var joint: Node3D = node(parent, Vector3.ZERO if s == 0 else Vector3(lengths[s - 1], 0, 0))
			chain.append(joint)
			parent = joint
		ball(parent, radius * 0.45, nail, Vector3(lengths[2] * 0.95, -radius * 0.55, 0), Vector3(1.6, 0.6, 1.0))
		var tip := node(parent, Vector3(lengths[2], 0, 0))
		chain.append(tip)
		_joints.append(chain)
		var finger_mesh := MeshInstance3D.new()
		finger_mesh.material_override = skin
		_hand.add_child(finger_mesh)
		_skins.append(finger_mesh)
	# The tag on the wrist.
	var string := flat(Color("20191a"))
	torus(_hand, 0.195, 0.215, string, Vector3(-0.55, -0.02, -0.01), Vector3(0, 0, 90))
	limb(_hand, Vector3(-0.55, 0.14, 0.14), Vector3(-0.62, -0.08, 0.52), 0.008, string)
	var tag := node(_hand, Vector3(-0.68, -0.10, 0.68))
	tag.rotation_degrees = Vector3(0, 24, 0)
	box(tag, Vector3(0.28, 0.02, 0.44), comic(Color("e3d6b4"), false))
	for i: int in 3:
		box(tag, Vector3(0.18, 0.004, 0.018), string, Vector3(0, 0.014, -0.05 + i * 0.08))
	ball(tag, 0.025, string, Vector3(0, 0.012, -0.16))


## A smooth closed tube through `points` with a radius at each one, under `parent`.
func _tube(parent: Node3D, points: PackedVector3Array, radii: PackedFloat32Array, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.material_override = mat
	mi.mesh = _tube_mesh(points, radii)
	parent.add_child(mi)


func _tube_mesh(points: PackedVector3Array, radii: PackedFloat32Array) -> ArrayMesh:
	const SIDES := 14
	var rings: Array = []
	var count := points.size()
	for i: int in count:
		var along := (points[mini(i + 1, count - 1)] - points[maxi(i - 1, 0)]).normalized()
		var side := along.cross(Vector3.BACK if absf(along.z) < 0.9 else Vector3.UP).normalized()
		var up := side.cross(along)
		var ring := PackedVector3Array()
		for k: int in SIDES:
			var a := TAU * k / SIDES
			ring.append(side * cos(a) + up * sin(a))
		rings.append(ring)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var last := count - 1
	var tip := points[last] + (points[last] - points[last - 1]).normalized() * radii[last]
	var tail := points[0] - (points[1] - points[0]).normalized() * radii[0] * 0.3
	for i: int in count + 1:
		for k: int in SIDES:
			var n := (k + 1) % SIDES
			var quad: Array = []
			for corner: Array in [[i - 1, k], [i - 1, n], [i, n], [i, k]]:
				var row: int = corner[0]
				var normal: Vector3 = (rings[clampi(row, 0, last)] as PackedVector3Array)[corner[1]]
				var at: Vector3
				if row < 0:
					at = tail
					normal = (tail - points[0]).normalized()
				elif row > last:
					at = tip
					normal = (tip - points[last]).normalized()
				else:
					at = points[row] + normal * radii[row]
				quad.append([at, normal])
			for index: int in [0, 1, 2, 0, 2, 3]:
				st.set_normal(quad[index][1])
				st.add_vertex(quad[index][0])
	return st.commit()


## Re-skins finger `i` over its posed joints, with a bulge at each knuckle.
func _skin_finger(i: int) -> void:
	var chain: Array = _joints[i]
	var radius: float = FINGERS[i][3]
	var to_hand := _hand.global_transform.affine_inverse()
	var joints := PackedVector3Array()
	for joint: Node3D in chain:
		joints.append(to_hand * joint.global_position)
	var points := PackedVector3Array([joints[0].lerp(Vector3.ZERO, 0.45)])
	var radii := PackedFloat32Array([radius * 1.1])
	for s: int in joints.size() - 1:
		var r := radius * (1.0 - 0.13 * s)
		for step: Array in [[0.0, 1.16], [0.2, 0.98], [0.5, 0.86], [0.8, 0.9]]:
			points.append(joints[s].lerp(joints[s + 1], step[0]))
			radii.append(r * step[1])
	points.append(joints[joints.size() - 1])
	radii.append(radius * 0.66)
	_skins[i].mesh = _tube_mesh(points, radii)


func _build_dropper() -> void:
	var at := Vector3(0.0, 0.78, 0.0)
	var dropper := node(self, at, "Dropper")
	cylinder(dropper, 0.012, 0.16, flat(Color("c9d6da")), Vector3(0, 0.08, 0), Vector3.ZERO, 0.075)
	cylinder(dropper, 0.075, 0.55, flat(Color(0.75, 0.85, 0.9, 0.22)), Vector3(0, 0.43, 0))
	cylinder(dropper, 0.05, 0.34, flat(AMBER), Vector3(0, 0.33, 0))
	cylinder(dropper, 0.082, 0.05, flat(Color("c9d6da")), Vector3(0, 0.71, 0))
	ball(dropper, 0.13, comic(Color("2a2224"), false, 1.0), Vector3(0, 0.87, 0), Vector3(1.0, 1.3, 1.0))
	_drop = node(self, at, "Drop")
	ball(_drop, 0.055, flat(AMBER))
	cylinder(_drop, 0.048, 0.1, flat(AMBER), Vector3(0, 0.065, 0), Vector3.ZERO, 0.0)
	_splash = torus(self, 0.86, 1.0, flat(AMBER), Vector3(0.02, 0.11, 0.0))
	_glow = omni(self, Vector3(0.05, 0.3, 0.05), AMBER, 0.0, 1.4)


func _camera_at(time: float) -> Transform3D:
	var push := ease_io(0.0, SNAP, time) * 0.16
	var hit := maxf(0.0, 1.0 - (time - SNAP) * 2.5) if time > SNAP else 0.0
	var shake := Vector3(sin(time * 71.0), cos(time * 53.0), 0.0) * 0.045 * hit
	var out := _cam_base
	out.origin += -out.basis.z * push + shake
	return out


func _pose(time: float) -> void:
	var fall := clampf((time - DRIP_START) / (DRIP_LAND - DRIP_START), 0.0, 1.0)
	_drop.visible = time < DRIP_LAND
	var swell := ease_io(0.7, DRIP_START, time)
	_drop.scale = Vector3.ONE * (0.2 + 0.8 * swell)
	_drop.position = Vector3(0.0, lerpf(0.78, 0.17, fall * fall), 0.0)
	var ring := clampf((time - DRIP_LAND) / 0.3, 0.0, 1.0)
	_splash.visible = time >= DRIP_LAND and time < DRIP_LAND + 0.3
	_splash.scale = Vector3.ONE * (0.05 + 0.2 * ring)
	_glow.light_energy = 1.4 * ease_io(DRIP_LAND, SNAP, time) * (1.0 - 0.5 * ease_io(SNAP, SNAP + 1.2, time))
	# Snap: all joints shut in about a tenth of a second, little finger first, then a hold.
	var overshoot := sin(clampf((time - SNAP) / 0.35, 0.0, 1.0) * PI) * 0.12
	for i: int in _joints.size():
		var start := SNAP + 0.015 * (3 - mini(i, 3))
		var shut := ease_io(start, start + 0.11, time) + overshoot
		var chain: Array = _joints[i]
		var closed: Array = [62.0, 82.0, 66.0] if i < 4 else [34.0, 48.0, 40.0]
		var open: Array = [3.0, 9.0, 8.0]
		for s: int in 3:
			(chain[s] as Node3D).rotation.z = deg_to_rad(lerpf(open[s], closed[s], shut))
	var jerk := ease_io(SNAP, SNAP + 0.1, time)
	var settle := ease_io(SNAP + 0.15, SNAP + 0.8, time)
	_hand.scale = Vector3.ONE * (1.0 + 0.34 * jerk - 0.08 * settle)
	_hand.position = Vector3(-0.12, 0.30 * jerk - 0.08 * settle, 0.32 * jerk)
	_hand.rotation = Vector3(deg_to_rad(8.0) * jerk, 0.0, deg_to_rad(6.0) * jerk)
	for i: int in _joints.size():
		_skin_finger(i)
