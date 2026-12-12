extends RefCounted
## Pins every arena to DESIGN.md → Levels table (#1324): floor footprint (±2 m), ceiling where the table
## gives one, and the grapple hook count from the Arena rules ("3-4 grapple hooks per compact arena, 5-6 per
## wide one"; the boss hall: 8 crane hooks at 10 m). A layout edit that quietly resizes an arena fails here.
##
## How it measures (orchestrator decision in #1324):
## - Footprint = XZ extent of the arena's floor collision: the `ArenaFloor` node, else the largest collision
##   body named *Floor* / *Slab*, unless the row names its floor nodes ("floor"). A floor body is a root CSG
##   with use_collision (blockout), or a StaticBody3D or one of its CollisionShape3D children (baked arenas,
##   #1045: each former CSG piece is a named shape of the arena's BakedCollision body). Measured by casting rays down
##   on a 0.5 m grid and keeping hits on those floor bodies within the floor band (floor level to "band" m
##   above it), so a CSG shell (the boss hall) counts only its walkable floor and catwalk, not its roof or
##   entry tunnel. Compared orientation-free (sorted sides) against the table.
## - Ceiling = the height most of the floor sees straight overhead (mode of upward ray hits).
## - Compact = design area ≤ 1,200 m² (40×30): 3-4 hooks; else wide: 5-6. Level 1 is exempt (the grapple
##   unlocks in Level 2). A hook counts when it is enabled or sealed by an arena (dark until it clears).
## - An arena outside its rule is never fixed here: it goes in KNOWN_OFF with the measured value.

const TOLERANCE_M := 2.0
const COMPACT_MAX_AREA := 1200.0
const GRID_STEP := 0.5
const FLOOR_LO := -1.5 ## lowest accepted floor hit (m): the floors' tops sit at y ≈ 0 (L3 A1 slants ±1 m)
const BOSS_HOOKS := 8
const BOSS_HOOK_Y := 10.0
const BOSS_HOOK_Y_TOL := 0.5

const ARENAS: Array[Dictionary] = [
	{"id": "l1_a1", "path": "res://levels/level1/l1_a1_dry_cistern.tscn", "size": Vector2(28, 24), "level": 1},
	{"id": "l1_a2", "path": "res://levels/level1/l1_a2_windmill_basin.tscn", "size": Vector2(32, 28), "level": 1},
	{"id": "l2_a1", "path": "res://levels/level2/l2_a1_crusher_pit.tscn", "size": Vector2(34, 30), "level": 2},
	{"id": "l2_a2", "path": "res://levels/level2/l2_a2_hanging_derrick.tscn", "size": Vector2(38, 34), "level": 2},
	{"id": "l3_a1", "path": "res://levels/level3/l3_a1_slanted_bazaar.tscn", "size": Vector2(44, 26), "level": 3},
	{"id": "l3_a2", "path": "res://levels/level3/l3_a2_overpass_plaza.tscn", "size": Vector2(44, 38), "level": 3},
	{"id": "l4_a1", "path": "res://levels/level4/l4_a1_checkpoint_rampart.tscn", "size": Vector2(32, 26), "level": 4},
	{"id": "l4_a2", "path": "res://levels/level4/l4_a2_killing_yard.tscn", "size": Vector2(58, 48), "level": 4},
	# The foundry floor is four slabs round the slag pit (plus the pit floor 3.5 m down): no one slab is the floor.
	{"id": "l5_a1", "path": "res://levels/level5/l5_a1_furnace_foundry.tscn", "size": Vector2(42, 36), "level": 5,
		"ceiling": 15.0, "floor": ["Geometry/Floors/FloorWest", "Geometry/Floors/FloorEast",
		"Geometry/Floors/FloorNorth", "Geometry/Floors/FloorSouth", "Geometry/Floors/PitFloor"]},
	# The boss hall is one CSG shell: its walkable top is the floor ring plus the 6.5 m catwalk.
	{"id": "l5_boss", "path": "res://levels/level5/l5_boss_heart.tscn", "size": Vector2(56, 56), "level": 5,
		"ceiling": 22.0, "floor": ["Geometry/Hall"], "band": 7.0, "boss": true},
]

## Arenas measured outside their rule (#1324 step 3). Keyed by arena id, then "size" (measured sides, m) or
## "hooks" (measured count). A listed value is reported, not failed; it still fails if it drifts further
## (size by more than 0.5 m, hooks by any change), and a line says when an entry can go.
const KNOWN_OFF: Dictionary = {
	# ArenaFloor is 36 x 34 m against the table's 28 x 24 m.
	"l1_a1": {"size": Vector2(36, 34), "reason": "open: fix in a levels task"},
	# 44 x 26 m = 1,144 m², compact by the area rule (3-4 hooks); it has 6 (test_arena_hook_rules.gd counts it wide).
	"l3_a1": {"hooks": 6, "reason": "open: fix in a levels task"},
}

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_arenas_match_design_levels_table() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for row: Dictionary in ARENAS:
		var path: String = row["path"]
		var packed: PackedScene = load(path) as PackedScene
		if packed == null:
			fail("failed to load %s" % path)
			continue
		var scene: Node3D = packed.instantiate() as Node3D
		tree.root.add_child(scene)
		for i: int in 4:
			await tree.physics_frame
		_check_arena(row, scene)
		tree.root.remove_child(scene)
		scene.free()
		await tree.process_frame


func _check_arena(row: Dictionary, scene: Node3D) -> void:
	var id: String = row["id"]
	var known: Dictionary = KNOWN_OFF.get(id, {})
	var floors: Array[Node3D] = _floor_bodies(row, scene)
	if floors.is_empty():
		fail("%s: no floor collision found" % id)
		return
	var m: Dictionary = _measure(scene, floors, float(row.get("band", 1.5)), float(row.get("ceiling", 0.0)))
	if m.is_empty():
		fail("%s: no ray hit the floor (%s)" % [id, _names(floors)])
		return
	var design: Vector2 = row["size"]
	var measured: Vector2 = m["size"]
	var line: String = "%s: floor %s %.1f x %.1f m (design %d x %d ±%d)" % [
		id, _names(floors), measured.x, measured.y, int(design.x), int(design.y), int(TOLERANCE_M)]

	# Footprint, compared with sides sorted so a rotated arena still matches.
	var got: Vector2 = _sorted(measured)
	var want: Vector2 = _sorted(design)
	var size_ok: bool = absf(got.x - want.x) <= TOLERANCE_M + 0.05 and absf(got.y - want.y) <= TOLERANCE_M + 0.05
	line += _verdict(id, "size", size_ok, known, func() -> bool:
		var k: Vector2 = _sorted(known["size"])
		return absf(k.x - got.x) <= 0.5 and absf(k.y - got.y) <= 0.5,
		"%.1f x %.1f m vs design %d x %d" % [measured.x, measured.y, int(design.x), int(design.y)])

	# Ceiling.
	if row.has("ceiling"):
		var want_c: float = row["ceiling"]
		var got_c: float = m["ceiling"]
		line += "; ceiling %.1f m (design %d)" % [got_c, int(want_c)]
		if is_nan(got_c) or absf(got_c - want_c) > TOLERANCE_M + 0.05:
			fail("%s: ceiling %.1f m, design says %.0f m" % [id, got_c, want_c])
			line += " FAIL"
		else:
			line += " ok"

	# Hooks.
	var hooks: Array[Node3D] = _hooks(scene)
	if row.get("boss", false):
		var off_height: Array[String] = []
		for h: Node3D in hooks:
			if absf(h.global_position.y - BOSS_HOOK_Y) > BOSS_HOOK_Y_TOL:
				off_height.append("%s at %.1f m" % [h.name, h.global_position.y])
		line += "; hooks %d at %.0f m (design %d at %.0f ±%.1f)" % [
			hooks.size(), BOSS_HOOK_Y, BOSS_HOOKS, BOSS_HOOK_Y, BOSS_HOOK_Y_TOL]
		var boss_ok: bool = hooks.size() == BOSS_HOOKS and off_height.is_empty()
		line += _verdict(id, "hooks", boss_ok, known, func() -> bool: return int(known["hooks"]) == hooks.size(),
			"%d hooks (want %d), off height: %s" % [hooks.size(), BOSS_HOOKS, off_height])
	elif int(row["level"]) == 1:
		line += "; hooks %d, exempt: no grapple" % hooks.size()
	else:
		var compact: bool = design.x * design.y <= COMPACT_MAX_AREA
		var lo: int = 3 if compact else 5
		var hi: int = 4 if compact else 6
		line += "; hooks %d (%s %d-%d)" % [hooks.size(), "compact" if compact else "wide", lo, hi]
		var hooks_ok: bool = hooks.size() >= lo and hooks.size() <= hi
		line += _verdict(id, "hooks", hooks_ok, known, func() -> bool: return int(known["hooks"]) == hooks.size(),
			"%d hooks, %s arena wants %d-%d" % [hooks.size(), "compact" if compact else "wide", lo, hi])
	print(line)


## Applies one rule's result with KNOWN_OFF and returns the line's verdict suffix.
func _verdict(id: String, key: String, ok: bool, known: Dictionary, known_matches: Callable, detail: String) -> String:
	if not known.has(key):
		if ok:
			return " ok"
		fail("%s: %s" % [id, detail])
		return " FAIL"
	if ok:
		return " ok (KNOWN_OFF %s entry can go)" % key
	if not known_matches.call():
		fail("%s: %s, and KNOWN_OFF records %s" % [id, detail, str(known[key])])
		return " FAIL (drifted from KNOWN_OFF)"
	return " KNOWN_OFF (%s)" % known["reason"]


func _floor_bodies(row: Dictionary, scene: Node3D) -> Array[Node3D]:
	var out: Array[Node3D] = []
	if row.has("floor"):
		for p: String in row["floor"]:
			var n: Node3D = scene.get_node_or_null(p) as Node3D
			if n == null or not _is_collision_body(n):
				fail("%s: floor node %s missing or without collision" % [row["id"], p])
				continue
			out.append(n)
		return out
	var named: Node3D = scene.find_child("ArenaFloor", true, false) as Node3D
	if named != null and _is_collision_body(named):
		out.append(named)
		return out
	var best: Node3D = null
	var best_area: float = 0.0
	for n: Node in scene.find_children("*", "Node3D", true, false):
		var body: Node3D = n as Node3D
		var lname: String = body.name.to_lower()
		if not (lname.contains("floor") or lname.contains("slab")):
			continue
		if not _is_collision_body(body):
			continue
		var box: AABB = _body_aabb(body)
		var area: float = box.size.x * box.size.z
		if area > best_area:
			best_area = area
			best = body
	if best != null:
		out.append(best)
	return out


## A floor candidate: a root CSGShape3D with use_collision (blockout arenas), a StaticBody3D, or one
## CollisionShape3D of a StaticBody3D (baked arenas keep each former CSG piece as a named shape of one
## BakedCollision body, #1045). Moving bodies (AnimatableBody3D: door slabs) never count.
func _is_collision_body(n: Node) -> bool:
	if n is CSGShape3D:
		return (n as CSGShape3D).is_root_shape() and (n as CSGShape3D).use_collision
	if n is CollisionShape3D:
		var cs: CollisionShape3D = n as CollisionShape3D
		return not cs.disabled and cs.shape != null and _is_static_body(cs.get_parent())
	if _is_static_body(n):
		for c: Node in n.get_children():
			if c is CollisionShape3D and _is_collision_body(c):
				return true
	return false


func _is_static_body(n: Node) -> bool:
	return n is StaticBody3D and not n is AnimatableBody3D


## World AABB of a floor candidate: the CSG's mesh, or the union of its collision shapes.
func _body_aabb(n: Node3D) -> AABB:
	if n is CSGShape3D:
		return n.global_transform * (n as CSGShape3D).get_aabb()
	if n is CollisionShape3D:
		var shape: Shape3D = (n as CollisionShape3D).shape
		var local: AABB
		if shape is BoxShape3D:
			var size: Vector3 = (shape as BoxShape3D).size
			local = AABB(-size * 0.5, size)
		else:
			local = shape.get_debug_mesh().get_aabb()
		return n.global_transform * local
	var out := AABB()
	var first: bool = true
	for c: Node in n.get_children():
		if c is CollisionShape3D and _is_collision_body(c):
			var box: AABB = _body_aabb(c as Node3D)
			out = box if first else out.merge(box)
			first = false
	return out


## Casts down on a grid over the floor bodies and returns {"size": Vector2(x, z), "ceiling": float}.
func _measure(scene: Node3D, floors: Array[Node3D], band: float, ceiling: float) -> Dictionary:
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	var bounds: AABB = _body_aabb(floors[0])
	for f: Node3D in floors:
		bounds = bounds.merge(_body_aabb(f))
	# Under a ceiling, start just below it (a shell floor's own roof would block a ray from above).
	var start_y: float = ceiling - 0.5 if ceiling > 0.0 else bounds.end.y + 30.0
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	var floor_hits: Array[Vector3] = []
	var x: float = floorf(bounds.position.x) - 1.0 + GRID_STEP * 0.5
	while x < bounds.end.x + 1.0:
		var z: float = floorf(bounds.position.z) - 1.0 + GRID_STEP * 0.5
		while z < bounds.end.z + 1.0:
			var hit: Vector3 = _floor_hit(space, floors, Vector3(x, start_y, z), band)
			if not is_nan(hit.y):
				lo = Vector2(minf(lo.x, x), minf(lo.y, z))
				hi = Vector2(maxf(hi.x, x), maxf(hi.y, z))
				floor_hits.append(hit)
			z += GRID_STEP
		x += GRID_STEP
	if floor_hits.is_empty():
		return {}
	return {"size": hi - lo + Vector2(GRID_STEP, GRID_STEP), "ceiling": _ceiling(space, floor_hits)}


## First hit on a floor body straight down from `from`, skipping every other collider; NAN y when none.
## A non-floor shape of the body that holds a floor shape (a baked wall) can't be excluded without
## excluding the floor too, so the ray restarts just under that hit instead (it ignores the shape it
## starts inside).
func _floor_hit(space: PhysicsDirectSpaceState3D, floors: Array[Node3D], from: Vector3, band: float) -> Vector3:
	var to := Vector3(from.x, FLOOR_LO - 1.0, from.z)
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.hit_back_faces = false
	var exclude: Array[RID] = []
	for i: int in 24:
		q.exclude = exclude
		var r: Dictionary = space.intersect_ray(q)
		if r.is_empty():
			break
		var p: Vector3 = r["position"]
		if _is_floor(floors, r):
			if p.y >= FLOOR_LO and p.y <= band:
				return p
			break
		if _holds_floor_shape(floors, int(r["collider_id"])):
			q.from = p + Vector3(0.0, -0.01, 0.0)
			if q.from.y <= to.y:
				break
		else:
			exclude.append(r["rid"])
	return Vector3(NAN, NAN, NAN)


## Height most of the floor sees overhead: mode of (first upward hit - floor level), on a 2 m subgrid.
## NAN when nothing is overhead.
func _ceiling(space: PhysicsDirectSpaceState3D, floor_hits: Array[Vector3]) -> float:
	var level_votes: Dictionary = {}
	for p: Vector3 in floor_hits:
		var k: int = roundi(p.y * 10.0)
		level_votes[k] = int(level_votes.get(k, 0)) + 1
	var floor_level: float = _mode_key(level_votes) / 10.0
	var votes: Dictionary = {}
	for i: int in range(0, floor_hits.size(), 16):
		var p: Vector3 = floor_hits[i]
		var q := PhysicsRayQueryParameters3D.create(p + Vector3(0.0, 0.1, 0.0), p + Vector3(0.0, 60.0, 0.0))
		var r: Dictionary = space.intersect_ray(q)
		if r.is_empty():
			continue
		var k: int = roundi((r["position"] as Vector3).y * 10.0)
		votes[k] = int(votes.get(k, 0)) + 1
	if votes.is_empty():
		return NAN
	return _mode_key(votes) / 10.0 - floor_level


func _mode_key(votes: Dictionary) -> float:
	var best_k: int = 0
	var best_n: int = -1
	for k: int in votes:
		if int(votes[k]) > best_n:
			best_n = votes[k]
			best_k = k
	return float(best_k)


## GrapplePoints in the arena that count toward its total: enabled, or sealed by an arena (dark until it clears).
func _hooks(scene: Node3D) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for n: Node in scene.get_tree().get_nodes_in_group(&"grapple_point"):
		if not scene.is_ancestor_of(n):
			continue
		if n.get("enabled") == true or StringName(n.call(&"resolved_seal_id")) != &"":
			out.append(n as Node3D)
	return out


## Whether a ray hit landed on a floor: the floor body itself, or (for a floor that is one shape of a body)
## that body with the hit shape owned by that CollisionShape3D.
func _is_floor(floors: Array[Node3D], r: Dictionary) -> bool:
	var collider_id: int = int(r["collider_id"])
	for f: Node3D in floors:
		if f is CollisionShape3D:
			var body: CollisionObject3D = f.get_parent() as CollisionObject3D
			if body.get_instance_id() == collider_id:
				var owner_id: int = body.shape_find_owner(int(r["shape"]))
				if body.shape_owner_get_owner(owner_id) == f:
					return true
		elif f.get_instance_id() == collider_id:
			return true
	return false


func _holds_floor_shape(floors: Array[Node3D], collider_id: int) -> bool:
	for f: Node3D in floors:
		if f is CollisionShape3D and f.get_parent().get_instance_id() == collider_id:
			return true
	return false


func _sorted(v: Vector2) -> Vector2:
	return Vector2(maxf(v.x, v.y), minf(v.x, v.y))


func _names(floors: Array[Node3D]) -> String:
	var names: PackedStringArray = PackedStringArray()
	for f: Node3D in floors:
		names.append(f.name)
	return "+".join(names)
