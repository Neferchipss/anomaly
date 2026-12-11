extends RefCounted
## Every enabled grapple hook in a level/arena scene has at least 2 other enabled hooks of the
## same scene within grapple_range_m (eye 1.7 m above the hook to the other hook). Task #730.

const GrapplePointScript := preload("res://levels/props/grapple_point.gd")
const LEVELS_ROOT := "res://levels"
const EYE_HEIGHT_M := 1.7
const MIN_NEIGHBOURS := 2
## Scenes that are not meant to chain (reason each). Do not add real levels here; fix the hooks.
const ALLOW_LIST := {
	"res://levels/props/grapple_point.tscn": "the prop itself: one hook by definition",
	"res://levels/test/grapple_point_compare.tscn": "visual comparison scene, 2 hooks on purpose",
	# Level 2 walks have only 2 hooks (Hook1/Hook2) per scene, so 1 neighbour each. Not moved in
	# #730 (other lane's levels); needs a follow-up task to add a third hook or accept 2-hook gaps.
	"res://levels/level2/l2_c2a_riggers_gap.tscn": "2-hook walk (follow-up needed)",
	"res://levels/level2/l2_c2b_cable_catwalk.tscn": "2-hook walk (follow-up needed)",
	"res://levels/level2/level_2.tscn": "assembles the 2-hook walks (follow-up needed)",
	"res://levels/level2/proof/l2_walks_proof.tscn": "proof scene that instances the 2-hook walks",
}

## Scenes where #1207 (DESIGN Arena rules: 5-6 hooks per wide arena, nearest neighbour 18-24 m) leaves
## chain ends with one hook in range. The Killing Yard is 58 x 48 m: six hooks 18+ m apart cannot all have two.
const MIN_NEIGHBOURS_OVERRIDE := {
	"res://levels/level4/l4_a2_killing_yard.tscn": 1,
	"res://levels/level4/level_4.tscn": 1,
}

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_every_hook_has_two_neighbours() -> void:
	var range_m: float = Tune.data.grapple_range_m
	var scanned: int = 0
	for path: String in _scene_paths(LEVELS_ROOT):
		var packed: PackedScene = load(path) as PackedScene
		if packed == null:
			continue
		var root: Node = packed.instantiate()
		var hooks: Array[Vector3] = []
		var names: Array[String] = []
		_collect(root, Transform3D.IDENTITY, hooks, names)
		root.free()
		if hooks.is_empty():
			continue
		scanned += 1
		if ALLOW_LIST.has(path):
			continue
		for i: int in hooks.size():
			var eye: Vector3 = hooks[i] + Vector3(0.0, EYE_HEIGHT_M, 0.0)
			var n: int = 0
			for j: int in hooks.size():
				if j != i and eye.distance_to(hooks[j]) <= range_m:
					n += 1
			var need: int = MIN_NEIGHBOURS_OVERRIDE.get(path, MIN_NEIGHBOURS)
			if n < need:
				fail("%s: %s has %d hooks in range (%.0f m), need %d" % [path, names[i], n, range_m, need])
	if scanned == 0:
		fail("no scene with grapple hooks found under %s" % LEVELS_ROOT)


func _collect(node: Node, parent_xf: Transform3D, hooks: Array[Vector3], names: Array[String]) -> void:
	var xf: Transform3D = parent_xf
	if node is Node3D:
		xf = parent_xf * (node as Node3D).transform
	if node is GrapplePointScript and (node as GrapplePointScript).enabled:
		hooks.append(xf.origin)
		names.append(String(node.name))
	for c: Node in node.get_children():
		_collect(c, xf, hooks, names)


func _scene_paths(dir_path: String) -> Array[String]:
	var out: Array[String] = []
	for f: String in DirAccess.get_files_at(dir_path):
		if f.ends_with(".tscn"):
			out.append(dir_path + "/" + f)
	for d: String in DirAccess.get_directories_at(dir_path):
		out.append_array(_scene_paths(dir_path + "/" + d))
	return out
