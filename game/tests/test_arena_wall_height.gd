extends RefCounted
## Task #1253: every arena's walls stand >= 10 m above the highest walkable tier; from Level 3 on each
## side wall carries an inward lip; the two indoor halls keep their designed ceilings.
## Design rule (DESIGN.md, Arena rules): "outdoor walls at least 10 m above the highest walkable tier
## (inward lips from L3)".
##
## How it measures (physics rays against the loaded scene, no hard-coded wall nodes):
##  - highest walkable tier: the larger of the declared tier (`high`) and the highest solid surface found
##    by a 1 m grid of downward rays over the arena interior (4 m inside the walls, so lips are skipped),
##    counting only surfaces up to 0.75 m above the declared tier (a ledge raised a little is caught;
##    tall non-walkable props such as the windmill pylon or derrick mast are not standable and are ignored).
##  - wall top: for 32 compass directions, the highest height at which a horizontal ray from the arena
##    centre still hits something at or beyond the wall radius. The lowest of the 32 directions counts.
##  - lip (L3+): CSG slabs whose node name contains "Lip" (Lip_West, WestInwardLip, ...). For each of the
##    4 sides one must have its top within 1.5 m of the wall top and must overhang inward: a horizontal ray
##    at the lip's height meets it before the wall face 3 m below.
##  - indoor halls: rays straight up from floor points reach the ceiling underside at the designed height.

const MIN_MARGIN_M := 10.0
const DIRS := 32
# Rays start slightly off the exact centre line: a ray along a CSG box's mid-plane can slip through the
# mesh's triangle seam and report a false miss.
const ORIGIN := Vector3(0.13, 0.0, 0.31)

# name, scene, interior half extents (x, z), declared highest walkable y, lips required (Level 3+)
const OUTDOOR: Array[Dictionary] = [
	{"name": "L1 A1 Dry Cistern", "scene": "res://levels/level1/l1_a1_dry_cistern.tscn", "half": Vector2(14.0, 12.0), "high": 1.5, "lips": false},
	{"name": "L1 A2 Windmill Basin", "scene": "res://levels/level1/l1_a2_windmill_basin.tscn", "half": Vector2(16.0, 14.0), "high": 2.4, "lips": false},
	{"name": "L2 A1 Crusher Pit", "scene": "res://levels/level2/l2_a1_crusher_pit.tscn", "half": Vector2(17.0, 15.0), "high": 5.2, "lips": false},
	{"name": "L2 A2 Hanging Derrick", "scene": "res://levels/level2/l2_a2_hanging_derrick.tscn", "half": Vector2(16.0, 16.0), "high": 6.0, "lips": false},
	{"name": "L3 A1 Slanted Bazaar", "scene": "res://levels/level3/l3_a1_slanted_bazaar.tscn", "half": Vector2(12.0, 25.0), "high": 7.8, "lips": true},
	{"name": "L3 A2 Overpass Plaza", "scene": "res://levels/level3/l3_a2_overpass_plaza.tscn", "half": Vector2(22.0, 19.0), "high": 6.5, "lips": true},
	{"name": "L4 A1 Checkpoint Rampart", "scene": "res://levels/level4/l4_a1_checkpoint_rampart.tscn", "half": Vector2(16.0, 13.0), "high": 6.0, "lips": true},
	{"name": "L4 A2 Killing Yard", "scene": "res://levels/level4/l4_a2_killing_yard.tscn", "half": Vector2(29.0, 24.0), "high": 7.0, "lips": true},
]
# name, scene, designed ceiling underside y, floor probe points
const INDOOR: Array[Dictionary] = [
	{"name": "L5 A1 Furnace Foundry", "scene": "res://levels/level5/l5_a1_furnace_foundry.tscn", "ceiling": 15.0, "probes": [Vector3(0, 0.5, 0), Vector3(12, 0.5, 8), Vector3(-12, 0.5, -8)]},
	{"name": "L5 Boss Heart Hall", "scene": "res://levels/level5/l5_boss_heart.tscn", "ceiling": 22.0, "probes": [Vector3(0, 0.5, 14), Vector3(14, 0.5, 0), Vector3(-14, 0.5, 0), Vector3(0, 0.5, -14), Vector3(0, 0.5, 20)]},
]

var _failed: Array[String] = []
var _rows: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_outdoor_wall_height_and_lips() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	_rows = []
	_rows.append("%-28s %8s %8s %8s %s" % ["arena", "tier_y", "wall_y", "margin", "lips"])
	for cfg: Dictionary in OUTDOOR:
		var scene: Node3D = await _load(tree, cfg["scene"])
		if scene == null:
			fail("%s: failed to load %s" % [cfg["name"], cfg["scene"]])
			continue
		var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
		var half: Vector2 = cfg["half"]
		var wall_r: float = minf(half.x, half.y) - 0.5
		var scanned: float = _scan_highest(space, half - Vector2(4.0, 4.0), float(cfg["high"]) + 0.75)
		var tier: float = maxf(float(cfg["high"]), scanned)
		var wall_top: float = INF
		var worst_deg: float = 0.0
		for i: int in range(DIRS):
			var ang: float = TAU * float(i) / float(DIRS)
			var top: float = _wall_top_in_dir(space, ang, wall_r, tier)
			if top < wall_top:
				wall_top = top
				worst_deg = rad_to_deg(ang)
		var margin: float = wall_top - tier
		var lip_note: String = "-"
		if margin < MIN_MARGIN_M:
			fail("%s: wall top %.2f m is only %.2f m above the highest walkable tier %.2f m (need >= %.0f m; weakest direction %.0f deg)" % [cfg["name"], wall_top, margin, tier, MIN_MARGIN_M, worst_deg])
		if bool(cfg["lips"]):
			lip_note = _check_lips(String(cfg["name"]), scene, space, wall_top)
		_rows.append("%-28s %8.2f %8.2f %8.2f %s (scan %.2f)" % [cfg["name"], tier, wall_top, margin, lip_note, scanned])
		_cleanup(tree, scene)
	print("\n=== Arena wall height margin (need >= %.0f m) ===" % MIN_MARGIN_M)
	for r: String in _rows:
		print(r)


func test_indoor_ceilings() -> void:
	_rows = []
	var tree := Engine.get_main_loop() as SceneTree
	for cfg: Dictionary in INDOOR:
		var scene: Node3D = await _load(tree, cfg["scene"])
		if scene == null:
			fail("%s: failed to load %s" % [cfg["name"], cfg["scene"]])
			continue
		var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
		var designed: float = cfg["ceiling"]
		var lowest: float = INF
		for p: Vector3 in cfg["probes"]:
			var ceil_y: float = _ceiling_above(space, p, designed)
			if ceil_y == INF:
				fail("%s: no ceiling above %s" % [cfg["name"], str(p)])
				continue
			lowest = minf(lowest, ceil_y)
			if absf(ceil_y - designed) > 0.1:
				fail("%s: ceiling above %s is at %.2f m, designed %.1f m" % [cfg["name"], str(p), ceil_y, designed])
		_rows.append("%-28s ceiling %.2f m (designed %.1f m)" % [cfg["name"], lowest, designed])
		_cleanup(tree, scene)
	print("\n=== Indoor ceilings ===")
	for r: String in _rows:
		print(r)


## Highest solid surface over a grid of points inside the arena.
func _scan_highest(space: PhysicsDirectSpaceState3D, ext: Vector2, cap_y: float) -> float:
	var best: float = -INF
	var x: float = -ext.x
	while x <= ext.x:
		var z: float = -ext.y
		while z <= ext.y:
			var q := PhysicsRayQueryParameters3D.create(Vector3(x, 80.0, z), Vector3(x, -10.0, z))
			var hit: Dictionary = space.intersect_ray(q)
			# Re-cast from just under the cap when the first hit is a tall prop, so a ledge below it still counts.
			if not hit.is_empty() and (hit["position"] as Vector3).y > cap_y:
				q = PhysicsRayQueryParameters3D.create(Vector3(x, cap_y, z), Vector3(x, -10.0, z))
				hit = space.intersect_ray(q)
			if not hit.is_empty():
				best = maxf(best, (hit["position"] as Vector3).y)
			z += 1.0
		x += 1.0
	return best


## Highest height (0.25 m steps) at which a horizontal ray from the centre hits a surface at or beyond wall_r.
func _wall_top_in_dir(space: PhysicsDirectSpaceState3D, ang: float, wall_r: float, tier: float) -> float:
	var dir := Vector3(cos(ang), 0.0, sin(ang))
	var top: float = 0.0
	var y: float = tier + 0.25
	while y <= 45.0:
		var q := PhysicsRayQueryParameters3D.create(ORIGIN + Vector3(0, y, 0) + dir * wall_r, ORIGIN + Vector3(0, y, 0) + dir * 80.0)
		if not space.intersect_ray(q).is_empty():
			top = y
		y += 0.25
	# Refine the 0.25 m step: bisect between the last hit and the first miss above it.
	var lo: float = top
	var hi: float = top + 0.25
	for _i: int in range(7):
		var mid: float = 0.5 * (lo + hi)
		var q := PhysicsRayQueryParameters3D.create(ORIGIN + Vector3(0, mid, 0) + dir * wall_r, ORIGIN + Vector3(0, mid, 0) + dir * 80.0)
		if space.intersect_ray(q).is_empty():
			hi = mid
		else:
			lo = mid
	return lo


## Topmost ceiling underside above a floor point: ray up, step through catwalks/trusses below the ceiling.
func _ceiling_above(space: PhysicsDirectSpaceState3D, p: Vector3, designed: float) -> float:
	var best: float = INF
	var from: Vector3 = p
	for _i: int in range(12):
		var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, 40.0, 0))
		var hit: Dictionary = space.intersect_ray(q)
		if hit.is_empty():
			break
		var y: float = (hit["position"] as Vector3).y
		best = y
		if y >= designed - 0.2:
			break
		from = Vector3(p.x, y + 0.05, p.z)
	return best


## Four sides each need an inward-overhanging lip slab near the wall top. Returns a short note for the table.
func _check_lips(arena_name: String, scene: Node3D, space: PhysicsDirectSpaceState3D, wall_top: float) -> String:
	var lips: Array = []
	_collect_lips(scene, lips)
	var sides: Array[Vector3] = [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]
	var names: Array[String] = ["east", "west", "south", "north"]
	var ok_count: int = 0
	for s: int in range(4):
		var found: bool = false
		for lip: Array in lips:
			var c: Vector3 = lip[0]
			var along: float = c.dot(sides[s])
			var across: float = absf(c.z) if sides[s].x != 0.0 else absf(c.x)
			if along < 8.0 or along < across:
				continue
			var top_y: float = c.y + float(lip[1]) * 0.5
			if top_y < wall_top - 1.5 or top_y > wall_top + 0.3:
				continue
			var d_lip: float = _first_hit_dist(space, ORIGIN + Vector3(0, c.y + 0.1, 0), sides[s])
			var d_face: float = _first_hit_dist(space, ORIGIN + Vector3(0, c.y - 2.9, 0), sides[s])
			if d_lip != INF and d_face != INF and d_lip < d_face - 0.2:
				found = true
				break
		if found:
			ok_count += 1
		else:
			fail("%s: no inward lip (node named *Lip*, top within 1.5 m of the wall top, jutting inside the wall face) on the %s wall" % [arena_name, names[s]])
	return "%d/4 sides" % ok_count


func _first_hit_dist(space: PhysicsDirectSpaceState3D, from: Vector3, dir: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * 80.0)
	var hit: Dictionary = space.intersect_ray(q)
	if hit.is_empty():
		return INF
	return from.distance_to(hit["position"] as Vector3)


## A lip is a CSGBox3D, or (#792, baked pieces have no CSG) the BoxShape3D collider named after it.
func _collect_lips(n: Node, out: Array) -> void:
	var label: String = String(n.get_meta(&"csg_path")).get_file() if n.has_meta(&"csg_path") else String(n.name)
	if label.to_lower().contains("lip"):
		if n is CSGBox3D:
			out.append([(n as CSGBox3D).global_position, (n as CSGBox3D).size.y])
		elif n is CollisionShape3D and (n as CollisionShape3D).shape is BoxShape3D:
			out.append([(n as CollisionShape3D).global_position, ((n as CollisionShape3D).shape as BoxShape3D).size.y])
	for c: Node in n.get_children():
		_collect_lips(c, out)


func _load(tree: SceneTree, path: String) -> Node3D:
	for h: Node in tree.get_nodes_in_group(&"herald"):
		if is_instance_valid(h) and h.get_parent() != null:
			h.get_parent().remove_child(h)
			h.free()
	var packed: PackedScene = load(path) as PackedScene
	if packed == null:
		return null
	var inst: Node3D = packed.instantiate() as Node3D
	tree.root.add_child(inst)
	# Players are not geometry: drop them so rays only meet level solids.
	for n: Node in tree.get_nodes_in_group(&"player"):
		if inst.is_ancestor_of(n):
			n.get_parent().remove_child(n)
			n.free()
	for _i: int in range(4):
		await tree.physics_frame
	return inst


func _cleanup(tree: SceneTree, node: Node) -> void:
	if node.get_parent() == tree.root:
		tree.root.remove_child(node)
	node.free()
