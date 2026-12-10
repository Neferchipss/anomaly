class_name HairChains
extends SkeletonModifier3D
## A port of the hair-chain model from NEFER's engine (crates/sandbox/src/hair.rs) for the Jackal Claw mane.
## Per chain: one point per joint plus the tip, in world space. Each point springs toward its goal
## (the authored rest shape carried by the parent bone): stiff at the root, loose at the tip.
## Then PASSES x (lengths from root to tip, then collisions: capsules and spheres).
## Velocity comes from the step without the collision pushes, keeps nothing heading into a
## collider, and is capped at max_speed. Footfalls jolt the points down: call kick() on a run
## contact. No extra gravity: the authored shape already hangs.
## Bones are then turned, root first, to point at the next point.
##
## Usage: add as a child of the Jackal's Skeleton3D and call setup_jackal_mane() once,
## or fill `chains`, `spheres` and `capsules` yourself.
## The skin-riding goals from hair.rs are left out here: the Jackal mane's chains hang from
## the head and neck bones, which the preview showed is enough. See godot_hair_chains.md.

@export var root_hz := 3.0
@export var tip_hz := 1.1
@export var zeta := 0.35
@export var max_speed := 5.0
@export var passes := 2          # hair.rs uses 3; 2 is enough at 60 Hz
@export var substeps := 2        # per frame; hair.rs targets ~240 Hz steps
@export var lock_radius := 0.022 # the clump half-thickness (m)
@export var kick_strength := 0.5 # m/s per footfall

## Each chain: {"bones": PackedStringArray([...4 bones root..tip]), "parent": "head", "tip_length": 0.12}
var chains: Array[Dictionary] = []
## {"bone": "head", "center": Vector3 (skeleton space, rest pose), "radius": 0.11}
var spheres: Array[Dictionary] = []
## {"bone": "neck", "a": Vector3, "b": Vector3 (skeleton space, rest pose), "radius": 0.07}
var capsules: Array[Dictionary] = []

var _ready_done := false
var _bi: Array = []        # per chain: PackedInt32Array of bone indices
var _par: PackedInt32Array
var _local: Array = []     # per chain: Array[Vector3] rest places in the parent bone's rest space
var _len: Array = []       # per chain: PackedFloat32Array segment lengths
var _w: PackedFloat32Array # per joint angular frequency
var _x: Array = []         # per chain: PackedVector3Array world points
var _v: Array = []         # per chain: PackedVector3Array velocities
var _kick := 0.0
var _sph: Array = []       # [bone_idx, local centre (bone rest space), radius, clearance per point]
var _cap: Array = []

func kick(strength := 1.0) -> void:
	_kick += kick_strength * strength

func setup_jackal_mane(lock_count := 17, nape_first := 12) -> void:
	chains.clear()
	for i in lock_count:
		var n := "%02d" % i
		chains.append({"bones": PackedStringArray(["hair_%s_0" % n, "hair_%s_1" % n, "hair_%s_2" % n, "hair_%s_3" % n]),
			"parent": "neck" if i >= nape_first else "head", "tip_length": 0.12})
	# Blender rest coordinates (x, y, z) -> Godot (x, z, -y)
	var g := func(x: float, y: float, z: float) -> Vector3: return Vector3(x, z, -y)
	spheres = [
		{"bone": "head", "center": g.call(0, 0.12, 1.56), "radius": 0.11},
		{"bone": "neck", "center": g.call(0, -0.02, 1.40), "radius": 0.085},
		{"bone": "spine_03", "center": g.call(0, 0.05, 1.25), "radius": 0.15},
		{"bone": "spine_03", "center": g.call(0, -0.14, 1.30), "radius": 0.12},
		{"bone": "spine_03", "center": g.call(-0.46, -0.30, 1.40), "radius": 0.13},
		{"bone": "spine_03", "center": g.call(0.46, -0.30, 1.40), "radius": 0.13},
		{"bone": "spine_03", "center": g.call(-0.46, -0.30, 1.20), "radius": 0.07},
		{"bone": "spine_03", "center": g.call(0.46, -0.30, 1.20), "radius": 0.07},
		{"bone": "spine_03", "center": g.call(0, -0.30, 1.18), "radius": 0.10}]
	capsules = [
		{"bone": "spine_03", "a": g.call(0, -0.05, 1.38), "b": g.call(-0.24, -0.02, 1.27), "radius": 0.06},
		{"bone": "spine_03", "a": g.call(0, -0.05, 1.38), "b": g.call(0.24, -0.02, 1.27), "radius": 0.06}]
	_ready_done = false

func _setup() -> void:
	var sk := get_skeleton()
	_bi.clear(); _local.clear(); _len.clear(); _x.clear(); _v.clear(); _par.clear()
	var nj := 5
	_w.resize(nj)
	for k in nj:
		var f := float(k) / (nj - 1)
		_w[k] = TAU * (root_hz + (tip_hz - root_hz) * f)
	var wt := sk.global_transform
	for c in chains:
		var idx := PackedInt32Array()
		for b in c["bones"]: idx.append(sk.find_bone(b))
		var p := sk.find_bone(c["parent"])
		_par.append(p)
		var prest := sk.get_bone_global_rest(p)
		var pts: Array[Vector3] = []
		for b in idx: pts.append(sk.get_bone_global_rest(b).origin)
		var last := sk.get_bone_global_rest(idx[idx.size() - 1])
		pts.append(last.origin + last.basis.y.normalized() * float(c.get("tip_length", 0.1)))
		var loc: Array[Vector3] = []
		var lens := PackedFloat32Array()
		for k in pts.size():
			loc.append(prest.affine_inverse() * pts[k])
			if k > 0: lens.append(pts[k].distance_to(pts[k - 1]))
		var xs := PackedVector3Array()
		for q in pts: xs.append(wt * q)
		var vs := PackedVector3Array(); vs.resize(pts.size())
		_bi.append(idx); _local.append(loc); _len.append(lens); _x.append(xs); _v.append(vs)
	_sph.clear(); _cap.clear()
	for s in spheres:
		var b := sk.find_bone(s["bone"]); var r := sk.get_bone_global_rest(b)
		_sph.append([b, r.affine_inverse() * (s["center"] as Vector3), float(s["radius"])])
	for c in capsules:
		var b := sk.find_bone(c["bone"]); var r := sk.get_bone_global_rest(b)
		_cap.append([b, r.affine_inverse() * (c["a"] as Vector3), r.affine_inverse() * (c["b"] as Vector3), float(c["radius"])])
	_ready_done = true

func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or chains.is_empty(): return
	if not _ready_done: _setup()
	var dt := clampf(get_process_delta_time(), 1.0 / 240.0, 1.0 / 20.0)
	var h := dt / substeps
	var wt := sk.global_transform
	# colliders and goals this frame (world space)
	var S: Array = []
	for s in _sph: S.append([wt * (sk.get_bone_global_pose(s[0]) * (s[1] as Vector3)), float(s[2]) + lock_radius])
	var K: Array = []
	for c in _cap:
		var m := wt * sk.get_bone_global_pose(c[0])
		K.append([m * (c[1] as Vector3), m * (c[2] as Vector3), float(c[3]) + lock_radius])
	var kick_now := _kick; _kick = 0.0
	for ci in chains.size():
		var x: PackedVector3Array = _x[ci]; var v: PackedVector3Array = _v[ci]
		var loc: Array = _local[ci]; var lens: PackedFloat32Array = _len[ci]
		var pm := wt * sk.get_bone_global_pose(_par[ci])
		var n := x.size()
		var goal := PackedVector3Array(); goal.resize(n)
		for k in n: goal[k] = pm * (loc[k] as Vector3)
		for k in range(1, n): v[k].y -= kick_now * (0.3 + 0.7 * float(k) / (n - 1))
		for s in substeps:
			x[0] = goal[0]
			var prev := x.duplicate()
			var pushed := PackedVector3Array(); pushed.resize(n)
			for k in range(1, n):
				var w := _w[k]
				var acc := w * w * (goal[k] - x[k]) - 2.0 * zeta * w * v[k]
				v[k] += acc * h
				x[k] += v[k] * h
			for _p in passes:
				for k in range(1, n):
					var d := x[k] - x[k - 1]
					x[k] = x[k - 1] + d * (lens[k - 1] / maxf(d.length(), 1e-6))
				for k in range(1, n):
					var q := x[k]
					for c in K:
						var a: Vector3 = c[0]; var b: Vector3 = c[1]; var r: float = c[2]
						var ab := b - a
						var t := clampf((q - a).dot(ab) / maxf(ab.length_squared(), 1e-12), 0.0, 1.0)
						var cp := a + ab * t
						var e := q - cp; var el := e.length()
						if el < r and el > 1e-6: q = cp + e * (r / el)
					for sp in S:
						var e := q - (sp[0] as Vector3); var el := e.length(); var r: float = sp[1]
						if el < r and el > 1e-6: q = (sp[0] as Vector3) + e * (r / el)
					pushed[k] += q - x[k]
					x[k] = q
			for k in range(1, n):
				var vel := (x[k] - prev[k] - pushed[k]) / h
				if pushed[k].length_squared() > 1e-12:
					var nrm := pushed[k].normalized()
					var into := vel.dot(nrm)
					if into < 0.0: vel -= nrm * into
				v[k] = vel.limit_length(max_speed)
		_x[ci] = x; _v[ci] = v
		# turn the bones, root first, to point at the next point (skeleton space)
		var inv := wt.affine_inverse()
		var idx: PackedInt32Array = _bi[ci]
		for b in idx.size():
			var bone := idx[b]
			var gp := sk.get_bone_global_pose(bone)
			var want := (inv.basis * (x[b + 1] - x[b])).normalized()
			var have := gp.basis.y.normalized()
			if want.length_squared() < 0.5 or have.dot(want) > 0.99999: continue
			var turned := Basis(Quaternion(have, want)) * gp.basis
			var parent := sk.get_bone_parent(bone)
			var pg := sk.get_bone_global_pose(parent) if parent >= 0 else Transform3D()
			sk.set_bone_pose_rotation(bone, (pg.basis.inverse() * turned).get_rotation_quaternion())
