extends RefCounted
## Connector jobs (#1256). DESIGN (Length and pacing): traversal between arenas "always has a job (a view of
## the wreck, a secret, a grapple route); no backtracking on the main path". For every connector of Levels 1-5:
##  (a) a point on the walk path sees the wreck backdrop (ray from eye height to the wreck's centre, nothing
##      solid in between), checked in the connector's own scene;
##  (b) a Ledger secret (`SecretPadlock`, `SecretPocket`) or a `RemnantPickup` sits within 6 m of the path,
##      checked in the assembled level (the Ledger layer is mounted by the level, not by the connector);
##  (c) an enabled `GrapplePoint` is within 25 m of the path (checked in the connector's own scene).
## And the path never doubles back: walking it in 1 m steps, the distance to the exit never rises more than
## 5 m above the closest it has been so far.

const STEP_M := 1.0
const SECRET_RADIUS_M := 6.0
const GRAPPLE_RADIUS_M := 25.0
const MAX_BACKTRACK_M := 5.0
const EYE_HEIGHT_M := 1.6

const SECRET_SCENES: Array[String] = [
	"res://systems/secret/secret_padlock.tscn",
	"res://systems/secret/secret_pocket.tscn",
	"res://pickups/remnant/remnant_pickup.tscn",
]
const WRECK_NAMES: Array[String] = ["WreckSilhouette", "WreckFrame", "WreckDressing"]

## connector scene -> level scene that mounts it.
const CONNECTORS: Dictionary = {
	"res://levels/level1/l1_c1a_sunlit_ridge.tscn": "res://levels/level1/level_1.tscn",
	"res://levels/level1/l1_c1b_siphon_culvert.tscn": "res://levels/level1/level_1.tscn",
	"res://levels/level1/l1_c2_exit_connector.tscn": "res://levels/level1/level_1.tscn",
	"res://levels/level2/l2_c2a_riggers_gap.tscn": "res://levels/level2/level_2.tscn",
	"res://levels/level2/l2_c2b_cable_catwalk.tscn": "res://levels/level2/level_2.tscn",
	"res://levels/level3/l3_c3a_shanty_overpass.tscn": "res://levels/level3/level_3.tscn",
	"res://levels/level3/l3_c3b_blast_breach.tscn": "res://levels/level3/level_3.tscn",
	"res://levels/level4/l4_c4a_perimeter_trench.tscn": "res://levels/level4/level_4.tscn",
	"res://levels/level4/l4_c4b_armory_gallery.tscn": "res://levels/level4/level_4.tscn",
	"res://levels/level5/l5_c5a_breach_intake.tscn": "res://levels/level5/level_5.tscn",
	"res://levels/level5/l5_c5b_spine_catwalk.tscn": "res://levels/level5/level_5.tscn",
}

var _failed: Array[String] = []
## One row per connector, printed by the test.
var table: PackedStringArray = PackedStringArray()


func fail(msg: String) -> void:
	_failed.append(msg)


func test_every_connector_has_a_job_and_never_doubles_back() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	table.clear()
	# Secrets are mounted by the level: measure them first, one level at a time (every scene shares the one
	# physics world, so each is freed before the next loads).
	var secret_m: Dictionary = {}
	var seen_levels: Dictionary = {}
	for conn_path: String in CONNECTORS:
		var level_path: String = CONNECTORS[conn_path]
		if seen_levels.has(level_path):
			continue
		seen_levels[level_path] = true
		var paths: Dictionary = {}
		for other: String in CONNECTORS:
			if CONNECTORS[other] == level_path:
				var holder: Node3D = await _load(tree, other)
				paths[other] = _walk_path(holder) if holder != null else PackedVector3Array()
				if holder != null:
					_free(tree, holder)
		var level: Node3D = await _load(tree, level_path)
		if level == null:
			fail("%s does not load" % level_path)
			continue
		for other: String in paths:
			var pp: PackedVector3Array = paths[other]
			secret_m[other] = _nearest_secret(level, other, pp) if pp.size() >= 2 else INF
		_free(tree, level)
	for conn_path: String in CONNECTORS:
		var label: String = conn_path.get_file().get_basename()
		var scene: Node3D = await _load(tree, conn_path)
		if scene == null:
			fail("%s does not load" % label)
			continue
		var path: PackedVector3Array = _walk_path(scene)
		if path.size() < 2:
			fail("%s has no walk path (Start/End/PathWaypoints)" % label)
			_free(tree, scene)
			continue
		var jobs: PackedStringArray = PackedStringArray()
		if _sees_wreck(scene, path):
			jobs.append("wreck")
		var grapple: float = _nearest_grapple(scene, path)
		if grapple <= GRAPPLE_RADIUS_M:
			jobs.append("grapple %.0fm" % grapple)
		var secret: float = secret_m.get(conn_path, INF)
		if secret <= SECRET_RADIUS_M:
			jobs.append("secret %.1fm" % secret)
		var back: float = _worst_backtrack(path)
		if jobs.is_empty():
			fail("%s has no job: no wreck view, no secret within %.0f m, no grapple within %.0f m" % [label, SECRET_RADIUS_M, GRAPPLE_RADIUS_M])
		if back > MAX_BACKTRACK_M:
			fail("%s backtracks %.1f m (max %.0f m)" % [label, back, MAX_BACKTRACK_M])
		table.append("%-28s jobs: %-34s worst backtrack: %.1f m" % [label, ", ".join(jobs) if not jobs.is_empty() else "NONE", back])
		_free(tree, scene)
	print("Connector jobs (#1256):")
	for row: String in table:
		print("  ", row)


## Start, PathWaypoints, End resampled every STEP_M, in the scene's own space.
func _walk_path(scene: Node3D) -> PackedVector3Array:
	var pts: PackedVector3Array = PackedVector3Array()
	var start: Node3D = scene.get_node_or_null("Start") as Node3D
	var end: Node3D = scene.get_node_or_null("End") as Node3D
	if start != null:
		pts.append(start.global_position)
	var wps: Node = scene.get_node_or_null("PathWaypoints")
	if wps != null:
		for c: Node in wps.get_children():
			if c is Node3D:
				pts.append((c as Node3D).global_position)
	if end != null:
		pts.append(end.global_position)
	var out: PackedVector3Array = PackedVector3Array()
	if pts.size() < 2:
		return out
	out.append(pts[0])
	for i: int in range(pts.size() - 1):
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var n: int = maxi(1, int(ceilf(a.distance_to(b) / STEP_M)))
		for k: int in range(1, n + 1):
			out.append(a.lerp(b, float(k) / float(n)))
	return out


## Largest rise of the distance to the exit above the closest approach so far.
func _worst_backtrack(path: PackedVector3Array) -> float:
	var exit: Vector3 = path[path.size() - 1]
	var best: float = INF
	var worst: float = 0.0
	for p: Vector3 in path:
		var d: float = p.distance_to(exit)
		best = minf(best, d)
		worst = maxf(worst, d - best)
	return worst


func _find_wreck(scene: Node) -> Node3D:
	for wanted: String in WRECK_NAMES:
		var found: Node = scene.find_child(wanted + "*", true, false)
		if found is Node3D:
			return found as Node3D
	return null


func _sees_wreck(scene: Node3D, path: PackedVector3Array) -> bool:
	var wreck: Node3D = _find_wreck(scene)
	if wreck == null:
		return false
	var target: Vector3 = _centre(wreck)
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	for p: Vector3 in path:
		var from: Vector3 = p + Vector3(0, EYE_HEIGHT_M, 0)
		var q := PhysicsRayQueryParameters3D.create(from, target)
		var hit: Dictionary = space.intersect_ray(q)
		if hit.is_empty():
			return true
		var c: Node = hit["collider"] as Node
		if c != null and (wreck.is_ancestor_of(c) or c == wreck):
			return true
	return false


func _centre(node: Node3D) -> Vector3:
	var box: AABB
	var have: bool = false
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is VisualInstance3D:
			var vi: VisualInstance3D = n as VisualInstance3D
			var bb: AABB = vi.global_transform * vi.get_aabb()
			if bb.size.length() > 0.001:
				box = bb if not have else box.merge(bb)
				have = true
		stack.append_array(n.get_children())
	return box.get_center() if have else node.global_position


func _dist_to_path(path: PackedVector3Array, p: Vector3) -> float:
	var best: float = INF
	for q: Vector3 in path:
		best = minf(best, q.distance_to(p))
	return best


func _nearest_grapple(scene: Node3D, path: PackedVector3Array) -> float:
	var best: float = INF
	for n: Node in _all_nodes(scene):
		if n is GrapplePoint and (n as GrapplePoint).enabled:
			best = minf(best, _dist_to_path(path, (n as Node3D).global_position))
	return best


## Secrets are mounted by the level: take the connector's transform in the level and look there.
func _nearest_secret(level: Node3D, conn_path: String, path: PackedVector3Array) -> float:
	if level == null:
		return INF
	var inst: Node3D = null
	for n: Node in _all_nodes(level):
		if n.scene_file_path == conn_path and n is Node3D:
			inst = n as Node3D
			break
	if inst == null:
		return INF
	var xf: Transform3D = inst.global_transform
	var best: float = INF
	for n: Node in _all_nodes(level):
		if n is Node3D and n.scene_file_path in SECRET_SCENES:
			var pos: Vector3 = (n as Node3D).global_position
			for q: Vector3 in path:
				best = minf(best, (xf * q).distance_to(pos))
	return best


func _all_nodes(root: Node) -> Array[Node]:
	var out: Array[Node] = []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		out.append(n)
		stack.append_array(n.get_children())
	return out


func _load(tree: SceneTree, path: String) -> Node3D:
	var packed: PackedScene = load(path) as PackedScene
	if packed == null:
		return null
	var inst: Node3D = packed.instantiate() as Node3D
	tree.root.add_child(inst)
	for i: int in range(4):
		await tree.physics_frame
	return inst


func _free(tree: SceneTree, node: Node) -> void:
	tree.root.remove_child(node)
	node.free()
