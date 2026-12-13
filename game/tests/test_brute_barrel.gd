extends RefCounted
## #1956: the gatling barrels turn about their own long axis. Measured from the mesh: the centre of the
## muzzle cluster and of the rear drum stay within 1 cm (in gun-bone space) over a full turn, in spin-up,
## firing and wind-down, and the sweep clip's own barrel keys do not move them.

const BruteScene := preload("res://enemies/brute/brute.tscn")
const END_SLICE_M := 0.22
const DRUM_SLICE_M := 0.24
const STEP_S := 0.02

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_barrel_axis_stays_put_through_spin_up_firing_and_wind_down() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var brute: Brute = BruteScene.instantiate()
	brute.ai_enabled = false
	tree.root.add_child(brute)
	await tree.process_frame
	var visual: BruteVisual = brute.get_visual()
	var barrel := visual.find_child("gatling_barrel", true, false) as MeshInstance3D
	var skeleton: Skeleton3D = visual.get_skeleton()
	var ends: Array[Vector3] = _end_centres(barrel.mesh)

	var rest: Array[Vector3] = []
	var worst := 0.0
	var turned := 0.0
	var last: Basis = barrel.basis
	for phase: String in ["spinup", "firing", "winddown"]:
		for i: int in 100:
			match phase:
				"spinup":
					visual.set_spinup(minf(1.0, 0.5 + i * 0.01))
				"firing":
					visual.set_firing(true, 0.2, 0.0)
				"winddown":
					if i == 0:
						visual.cool_down()
			visual.update_pose(STEP_S, 0.0)
			turned += last.get_rotation_quaternion().angle_to(barrel.basis.get_rotation_quaternion())
			last = barrel.basis
			var now: Array[Vector3] = _in_gun_space(skeleton, barrel, ends)
			if rest.is_empty():
				rest = now
			for k: int in ends.size():
				worst = maxf(worst, rest[k].distance_to(now[k]))
	if turned < TAU:
		fail("the barrels did not make a full turn (%s rad)" % turned)
	if worst > 0.01:
		fail("the barrel axis moved %.1f cm" % (worst * 100.0))
	brute.queue_free()


func _in_gun_space(skeleton: Skeleton3D, barrel: MeshInstance3D, points: Array[Vector3]) -> Array[Vector3]:
	var holder := barrel.get_parent() as Node3D
	var gun: Transform3D = skeleton.get_bone_global_pose(skeleton.find_bone("gatling"))
	var bone: Transform3D = skeleton.get_bone_global_pose(skeleton.find_bone("barrel"))
	var xform: Transform3D = gun.affine_inverse() * bone * holder.transform * barrel.transform
	var out: Array[Vector3] = []
	for p: Vector3 in points:
		out.append(xform * p)
	return out


## Area-weighted centres of the muzzle end and the rear drum, found along the mesh's own long axis.
func _end_centres(mesh: Mesh) -> Array[Vector3]:
	var arrays: Array = mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var centres: Array[Vector3] = []
	var areas: Array[float] = []
	for i: int in range(0, index.size(), 3):
		var a: Vector3 = verts[index[i]]
		var b: Vector3 = verts[index[i + 1]]
		var c: Vector3 = verts[index[i + 2]]
		centres.append((a + b + c) / 3.0)
		areas.append((b - a).cross(c - a).length() * 0.5)
	var axis := Vector3.FORWARD
	var origin := Vector3.ZERO
	var muzzle := Vector3.ZERO
	var drum := Vector3.ZERO
	for _pass: int in 5:
		var lo := INF
		var hi := -INF
		for p: Vector3 in centres:
			var t: float = (p - origin).dot(axis)
			lo = minf(lo, t)
			hi = maxf(hi, t)
		var front := Vector3.ZERO
		var front_area := 0.0
		var rear := Vector3.ZERO
		var rear_area := 0.0
		for i: int in centres.size():
			var t: float = (centres[i] - origin).dot(axis)
			if t > hi - END_SLICE_M:
				front += centres[i] * areas[i]
				front_area += areas[i]
			if t < lo + DRUM_SLICE_M:
				rear += centres[i] * areas[i]
				rear_area += areas[i]
		muzzle = front / front_area
		drum = rear / rear_area
		axis = (muzzle - drum).normalized()
		origin = drum
	return [muzzle, drum]
