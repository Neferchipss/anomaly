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
}

## Scenes where #1207 (DESIGN Arena rules: 5-6 hooks per wide arena, nearest neighbour 18-24 m) leaves
## chain ends with one hook in range. The Killing Yard is 58 x 48 m: six hooks 18+ m apart cannot all have two.
const MIN_NEIGHBOURS_OVERRIDE := {
	"res://levels/level4/l4_a2_killing_yard.tscn": 1,
	"res://levels/level4/blockout/l4_a2_killing_yard_blockout.tscn": 1,  # the CSG source of the same piece (#792)
	"res://levels/level4/level_4.tscn": 1,
	# Level 3 holds the Killing Yard since #1511, and the assembled scene is checked as a whole.
	"res://levels/level3/level_3.tscn": 1,
}

## Hooks with one job of their own, not part of an arena's chain ("<scene>:<hook name>" -> the job).
const SINGLE_USE_HOOKS := {
	"res://levels/level1/level_1.tscn:WinchHook": "yanked once to open the loop-back gate (#1514)",
	"res://levels/level1/level_1.tscn:ReturnHook": "the lift back up to the basin's drop-in ledge (#1514)",
}

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_every_hook_has_two_neighbours() -> void:
	var range_m: float = Tune.data.grapple_range_m
	var scanned: int = 0
	var single_use_seen: Dictionary = {}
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
			var key: String = "%s:%s" % [path, names[i]]
			if SINGLE_USE_HOOKS.has(key):
				single_use_seen[key] = true
				continue
			var eye: Vector3 = hooks[i] + Vector3(0.0, EYE_HEIGHT_M, 0.0)
			var n: int = 0
			for j: int in hooks.size():
				if j != i and eye.distance_to(hooks[j]) <= range_m:
					n += 1
			var need: int = MIN_NEIGHBOURS_OVERRIDE.get(path, MIN_NEIGHBOURS)
			if n < need:
				fail("%s: %s has %d hooks in range (%.0f m), need %d" % [path, names[i], n, range_m, need])
	for key: String in SINGLE_USE_HOOKS:
		if not single_use_seen.has(key):
			fail("SINGLE_USE_HOOKS entry %s matches no hook any more: remove it" % key)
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
