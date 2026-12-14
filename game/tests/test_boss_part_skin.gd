extends RefCounted
## The detailed boss parts (#2313) take the old parts' place: same bone, same room, and no more draws.

const CORE := "res://art/enemies/boss/boss_core_rigged_runtime.glb"
const ARM := "res://art/enemies/boss/piston_arm.glb"
## art name, rig file, mesh node
const PARTS: Array[Array] = [
	["body", CORE, "body_mesh"], ["petal", CORE, "petal_0_mesh"], ["petal", CORE, "petal_1_mesh"],
	["petal", CORE, "petal_2_mesh"], ["petal", CORE, "petal_3_mesh"], ["valve", CORE, "valve_0_mesh"],
	["valve", CORE, "valve_1_mesh"], ["valve", CORE, "valve_2_mesh"], ["lid_up", CORE, "iris_lid_up_mesh"],
	["lid_down", CORE, "iris_lid_down_mesh"], ["fist", ARM, "fist"], ["palm", ARM, "palm"],
	["forearm", ARM, "forearm"], ["upper_arm", ARM, "upper_arm"],
]
## How far (rig units) a new part's box may be off the old one's, as a share of the old part's size.
const FIT_SHARE := 0.16

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_every_part_keeps_its_bone_and_its_room() -> void:
	for row: Array in PARTS:
		var rig: Node = (load(row[1]) as PackedScene).instantiate()
		var node := rig.find_child(row[2], true, false) as MeshInstance3D
		var first := rig.find_child("%s_0_mesh" % row[0], true, false) as MeshInstance3D
		var old: Mesh = node.mesh
		if not BossPartSkin.swap(node, row[0], first.mesh if first != null else null):
			fail("%s: no art for %s" % [row[2], row[0]])
			rig.free()
			continue
		var now: Array = node.mesh.surface_get_arrays(0)
		var was: Array = old.surface_get_arrays(0)
		var bone: int = _bone(was, 0)
		for i: int in range(0, (now[Mesh.ARRAY_VERTEX] as PackedVector3Array).size(), 97):
			if _bone(now, i) != bone:
				fail("%s: a vertex hangs on bone %d, the old part on %d" % [row[2], _bone(now, i), bone])
				break
		var a: AABB = old.get_aabb()
		var b: AABB = node.mesh.get_aabb()
		var off: float = maxf((a.position - b.position).abs()[(a.position - b.position).abs().max_axis_index()],
				(a.end - b.end).abs()[(a.end - b.end).abs().max_axis_index()])
		if off > a.size[a.size.max_axis_index()] * FIT_SHARE:
			fail("%s: the new part's box is %.2f off the old one's (%s, was %s)" % [row[2], off, b, a])
		rig.free()


func test_the_heart_parts_share_one_material() -> void:
	var rig: Node = (load(CORE) as PackedScene).instantiate()
	var petal := rig.find_child("petal_0_mesh", true, false) as MeshInstance3D
	var valve := rig.find_child("valve_0_mesh", true, false) as MeshInstance3D
	var iris := rig.find_child("iris_mesh", true, false) as MeshInstance3D
	BossPartSkin.swap(petal, "petal", petal.mesh)
	BossPartSkin.swap(valve, "valve", valve.mesh)
	var glow: Material = iris.mesh.surface_get_material(1)
	BossPartSkin.use_sheet(iris)
	var sheet: Material = petal.mesh.surface_get_material(0)
	if valve.mesh.surface_get_material(0) != sheet or iris.mesh.surface_get_material(0) != sheet:
		fail("petal, valve and eye should share one material, or they cannot merge into one draw")
	if iris.mesh.surface_get_material(1) != glow:
		fail("the eye's glow must stay the rig's own")
	rig.free()


func _bone(arrays: Array, vertex: int) -> int:
	var per: int = (arrays[Mesh.ARRAY_WEIGHTS] as PackedFloat32Array).size() / (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var best: int = 0
	for i: int in per:
		if arrays[Mesh.ARRAY_WEIGHTS][vertex * per + i] > arrays[Mesh.ARRAY_WEIGHTS][vertex * per + best]:
			best = i
	return arrays[Mesh.ARRAY_BONES][vertex * per + best]
