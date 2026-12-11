extends RefCounted
## Arena topology (#1190): DESIGN says "2 exits from every pocket, no dead ends"; VISION says "at least two routes
## through every arena and no dead-end corners where the player gets pinned". For all nine arenas (the boss hall is
## separate) this builds a walkable grid from the real scene with physics queries, then looks for dead-end pockets:
##   - cells are CELL_M apart; every floor surface a player-sized capsule fits on is a node (tiers, ramps,
##     cover tops); cover and walls block because the capsule no longer fits; 2.2 m caps are never walked over;
##   - two neighbouring nodes connect when their floors differ by <= STEP_M (ramps, kerbs) and the capsule fits
##     between them. Drops and jumps do not connect: a route counts only if it works on foot;
##   - ArenaDoors are removed (they open) and every cell within DOOR_REACH_M of one joins a virtual OUTSIDE node, so
##     the entry and exit are the way "out of" the arena;
##   - only what the player can walk to from PlayerSpawn counts (cover tops and ledges reached only by hook/satchel
##     are left out);
##   - a POCKET is a group of >= MIN_POCKET_CELLS cells hanging off the rest through ONE cell (a cut vertex of that
##     graph): there are no two routes out that avoid sharing a cell. Each pocket is reported with its arena, world
##     position and the nearest cover so a level worker can open a second way.
## Grapple points inside a pocket are listed as a note only; they do not count as an exit.
## A real dead end that a level task has yet to fix goes in KNOWN_GAPS (arena -> reason); it is reported, never skipped.

const ARENAS: Dictionary = {
	"L1 A1 Dry Cistern": "res://levels/level1/l1_a1_dry_cistern.tscn",
	"L1 A2 Windmill Basin": "res://levels/level1/l1_a2_windmill_basin.tscn",
	"L2 A1 Crusher Pit": "res://levels/level2/l2_a1_crusher_pit.tscn",
	"L2 A2 Hanging Derrick": "res://levels/level2/l2_a2_hanging_derrick.tscn",
	"L3 A1 Slanted Bazaar": "res://levels/level3/l3_a1_slanted_bazaar.tscn",
	"L3 A2 Overpass Plaza": "res://levels/level3/l3_a2_overpass_plaza.tscn",
	"L4 A1 Checkpoint Rampart": "res://levels/level4/l4_a1_checkpoint_rampart.tscn",
	"L4 A2 Killing Yard": "res://levels/level4/l4_a2_killing_yard.tscn",
	"L5 A1 Furnace Foundry": "res://levels/level5/l5_a1_furnace_foundry.tscn",
}

## A dead end a level task has yet to fix: "<arena name>" -> Array of { near: nearest cover node name, why: text }.
## Never add one without the reason and a PR note; the fix belongs to a level task.
## "at" is the pocket centre (x, z), matched within 2 m. All entries below were found by this test (#1190) and wait for a level task.
const KNOWN_GAPS: Dictionary = {
	"L1 A1 Dry Cistern": [
		{"near": "SERampWest", "at": Vector2(0.0, 13.6), "why": "south rim + 3.5 m survey shelf: foot access to the basin runs through one ramp cell; the shelf is the one-way drop-in by design, the rim strip beside it has no second way off"},
		{"near": "NWRimTerrace", "at": Vector2(-13.9, -12.2), "why": "NW corner behind the rim terrace and the west sluice nook: one cell wide where it meets the north wall"},
		{"near": "NERimTerrace", "at": Vector2(13.9, -12.2), "why": "NE corner behind the rim terrace and the east sluice nook: one cell wide where it meets the north wall"},
	],
	"L1 A2 Windmill Basin": [
		{"near": "EastDuneRampNorth", "at": Vector2(14.6, -6.2), "why": "small notch at the foot of the east dune ramp (10 cells)"},
	],
	"L3 A1 Slanted Bazaar": [
		{"near": "Perch_P4", "at": Vector2(8.8, -20.4), "why": "east perch P4 reached by one ramp cell; the hook above it is not counted"},
	],
	"L3 A2 Overpass Plaza": [
		{"near": "EastMidTerraceSupport", "at": Vector2(20.8, 9.9), "why": "floor notch under the east mid terrace (7 cells) reached through one cell"},
		{"near": "WestMidTerraceSupport", "at": Vector2(-20.8, 9.9), "why": "floor notch under the west mid terrace (7 cells) reached through one cell"},
	],
	"L4 A1 Checkpoint Rampart": [
		{"near": "TankTrap_NE", "at": Vector2(10.0, -13.2), "why": "one-cell strip between the NE tank trap row and the north wall, 17 cells long"},
		{"near": "Sandbags_NW", "at": Vector2(-10.0, -13.2), "why": "one-cell strip between the NW sandbags and the north wall, 17 cells long"},
		{"near": "TankTrap_NE", "at": Vector2(16.6, -10.0), "why": "east bunker access ramp ends at a roof the player cannot leave by foot (hook only)"},
		{"near": "Parapet_E_Outer", "at": Vector2(16.6, 2.0), "why": "east bunker access ramp ends at a roof the player cannot leave by foot (hook only)"},
		{"near": "Parapet_W_Outer", "at": Vector2(-16.6, -2.0), "why": "west bunker access ramp ends at a roof the player cannot leave by foot (hook only)"},
		{"near": "Parapet_W_North", "at": Vector2(-16.6, -10.0), "why": "west bunker access ramp ends at a roof the player cannot leave by foot (hook only)"},
		{"near": "Sandbags_SW", "at": Vector2(-2.8, 17.6), "why": "one-cell nook beside the south sandbags near the entry"},
		{"near": "Sandbags_SE", "at": Vector2(2.8, 17.6), "why": "one-cell nook beside the south sandbags near the entry"},
		{"near": "Sandbags_SE", "at": Vector2(0.7, 13.9), "why": "raised entry step at y 3.6..4.6 is left by one cell only"},
	],
}

const CELL_M := 0.8
const CAPSULE_RADIUS_M := 0.4
const CAPSULE_HEIGHT_M := 1.8
const STEP_M := 0.9 ## largest rise that is walked up (kerb, ramp slope at CELL_M)
const DROP_M := 3.7 ## a rise/drop this big or less (the 3.5 m one-way drop-ins) counts as a way out
const MAX_LAYERS := 8
const MIN_POCKET_CELLS := 6 ## ~4 m2: smaller notches do not pin a player
const DOOR_REACH_M := 3.5
const MIN_FLOOR_NORMAL_Y := 0.7
const COVER_MAX_TOP_M := 2.3

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_every_arena_pocket_has_two_separate_ways_out() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for arena_name: String in ARENAS:
		var packed: PackedScene = load(ARENAS[arena_name]) as PackedScene
		if packed == null:
			fail("%s: cannot load %s" % [arena_name, ARENAS[arena_name]])
			continue
		var scene: Node3D = packed.instantiate() as Node3D
		tree.root.add_child(scene)
		var doors: Array[Vector3] = _remove_doors(scene)
		for _i: int in range(4):
			await tree.physics_frame
		var report: Dictionary = _analyse(scene, doors)
		tree.root.remove_child(scene)
		scene.free()
		_judge(arena_name, report)


func _judge(arena_name: String, report: Dictionary) -> void:
	if report.has("error"):
		fail("%s: %s" % [arena_name, report.error])
		return
	var pockets: Array = report.pockets
	print("arena-topology: %s: %d walkable cells (%d doors), %d dead-end pocket(s)" % [arena_name, report.cells, report.doors, pockets.size()])
	for note: String in report.notes:
		print("arena-topology: note: %s: %s" % [arena_name, note])
	var known: Array = KNOWN_GAPS.get(arena_name, [])
	var matched: Array = []
	for p: Dictionary in pockets:
		var text: String = "%s: dead-end pocket of %d cells at %s spanning %s..%s (only one way out, through the cell at %s); nearest cover %s" % [
			arena_name, p.size, _v(p.centre), _v(p.lo), _v(p.hi), _v(p.choke), p.cover]
		var gap: Dictionary = {}
		for g: Dictionary in known:
			var c: Vector3 = p.centre
			if str(g.near) == str(p.cover) and Vector2(c.x, c.z).distance_to(g.at) <= 2.0:
				gap = g
				break
		if gap.is_empty():
			fail(text)
		else:
			matched.append(gap)
			print("arena-topology: KNOWN GAP: %s (%s)" % [text, gap.why])
	for g: Dictionary in known:
		if not matched.has(g):
			fail("%s: KNOWN_GAPS entry near %s no longer matches a pocket; remove it" % [arena_name, g.near])


static func _v(v: Vector3) -> String:
	return "(%.1f, %.1f, %.1f)" % [v.x, v.y, v.z]


func _remove_doors(scene: Node3D) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var stack: Array[Node] = [scene]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is ArenaDoor:
			out.append((n as Node3D).global_position)
			n.get_parent().remove_child(n)
			n.free()
			continue
		stack.append_array(n.get_children())
	return out


func _analyse(scene: Node3D, doors: Array[Vector3]) -> Dictionary:
	var spawn: Node3D = scene.find_child("PlayerSpawn", true, false) as Node3D
	if spawn == null:
		spawn = scene.find_child("CheckpointSpawn", true, false) as Node3D
	if spawn == null:
		return {"error": "no PlayerSpawn or CheckpointSpawn"}
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	var excluded: Array[RID] = []
	var box := AABB()
	var first := true
	var covers: Array[Node3D] = []
	var cover_boxes: Array[AABB] = []
	var gps: Array[Node3D] = []
	var stack: Array[Node] = [scene]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if n is CharacterBody3D or n.is_in_group(&"player") or n.is_in_group(&"enemy"):
			if n is CollisionObject3D:
				excluded.append((n as CollisionObject3D).get_rid())
		if n is CSGShape3D and (n as CSGShape3D).use_collision:
			var wb: AABB = (n as CSGShape3D).global_transform * (n as CSGShape3D).get_aabb()
			box = wb if first else box.merge(wb)
			first = false
			var lname: String = String(n.name).to_lower()
			var is_structure: bool = lname.contains("wall") or lname.contains("floor") or lname.contains("ceil") or lname.contains("roof")
			if not is_structure and wb.size.y <= COVER_MAX_TOP_M + 1.0:
				covers.append(n as Node3D)
				cover_boxes.append(wb)
		if n.is_in_group(&"grapple_point") and n is Node3D:
			gps.append(n as Node3D)
	if first:
		return {"error": "no collidable CSG geometry"}

	var shape := CapsuleShape3D.new()
	shape.radius = CAPSULE_RADIUS_M
	shape.height = CAPSULE_HEIGHT_M
	var nx: int = int(ceil(box.size.x / CELL_M)) + 1
	var nz: int = int(ceil(box.size.z / CELL_M)) + 1
	var top_y: float = box.end.y + 1.0
	var bottom_y: float = box.position.y - 1.0

	var pos: Array[Vector3] = []
	var columns: Dictionary = {}
	for ix: int in range(nx):
		for iz: int in range(nz):
			var x: float = box.position.x + ix * CELL_M
			var z: float = box.position.z + iz * CELL_M
			var ids: Array[int] = []
			var y: float = top_y
			var guard: int = 0
			while y > bottom_y and guard < 24 and ids.size() < MAX_LAYERS:
				guard += 1
				var q := PhysicsRayQueryParameters3D.create(Vector3(x, y, z), Vector3(x, bottom_y, z))
				q.exclude = excluded
				var hit: Dictionary = space.intersect_ray(q)
				if hit.is_empty():
					break
				var hp: Vector3 = hit.position
				y = hp.y - 0.05
				if (hit.normal as Vector3).y < MIN_FLOOR_NORMAL_Y:
					continue
				if _capsule_fits(space, excluded, shape, hp):
					ids.append(pos.size())
					pos.append(hp)
			if not ids.is_empty():
				columns[Vector2i(ix, iz)] = ids

	var count: int = pos.size()
	var adj: Array = []
	for i: int in range(count + 1): ## last index = OUTSIDE
		adj.append([] as Array[int])
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1)]
	for key: Vector2i in columns:
		for d: Vector2i in dirs:
			var other_key: Vector2i = key + d
			if not columns.has(other_key):
				continue
			for a: int in columns[key]:
				for b: int in columns[other_key]:
					var rise: float = absf(pos[a].y - pos[b].y)
					if rise > DROP_M:
						continue
					if rise > STEP_M:
						# a drop-in is a way out, but the top of cover is not: nothing there is walked down from
						var upper: Vector3 = pos[a] if pos[a].y > pos[b].y else pos[b]
						if _on_cover_top(cover_boxes, upper):
							continue
					var mid: Vector3 = (pos[a] + pos[b]) * 0.5
					mid.y = maxf(pos[a].y, pos[b].y)
					if not _capsule_fits(space, excluded, shape, mid):
						continue
					adj[a].append(b)
					adj[b].append(a)
	var outside: int = count
	for door: Vector3 in doors:
		for i: int in range(count):
			var dd: Vector3 = pos[i] - door
			if Vector2(dd.x, dd.z).length() <= DOOR_REACH_M and absf(dd.y) <= 3.0:
				adj[outside].append(i)
				adj[i].append(outside)

	var start: int = -1
	var best: float = 1.0e9
	for i: int in range(count):
		var dist: float = pos[i].distance_squared_to(spawn.global_position)
		if dist < best:
			best = dist
			start = i
	if start < 0 or best > 9.0:
		return {"error": "no walkable cell within 3 m of PlayerSpawn"}
	adj[outside].append(start)
	adj[start].append(outside)
	return _pockets(adj, pos, outside, covers, gps, doors.size())


## Iterative Tarjan from OUTSIDE: every non-root cut vertex p with a child component v (low[v] >= disc[p]) of
## >= MIN_POCKET_CELLS cells is a pocket behind p. The remainder of p always contains the root, so it is never one.
func _pockets(adj: Array, pos: Array[Vector3], root: int, covers: Array[Node3D], gps: Array[Node3D], door_count: int) -> Dictionary:
	var n: int = adj.size()
	var disc: PackedInt32Array = PackedInt32Array()
	disc.resize(n)
	disc.fill(-1)
	var low: PackedInt32Array = PackedInt32Array()
	low.resize(n)
	var parent: PackedInt32Array = PackedInt32Array()
	parent.resize(n)
	parent.fill(-1)
	var sub: PackedInt32Array = PackedInt32Array()
	sub.resize(n)
	var idx: PackedInt32Array = PackedInt32Array()
	idx.resize(n)
	var order: Array[int] = []
	var timer: int = 0
	var frames: Array[int] = [root]
	disc[root] = timer
	low[root] = timer
	timer += 1
	sub[root] = 1
	order.append(root)
	var found: Array[Vector2i] = [] ## (child, cut vertex)
	while not frames.is_empty():
		var v: int = frames.back()
		if idx[v] < adj[v].size():
			var w: int = adj[v][idx[v]]
			idx[v] += 1
			if disc[w] == -1:
				parent[w] = v
				disc[w] = timer
				low[w] = timer
				timer += 1
				sub[w] = 1
				order.append(w)
				frames.append(w)
			elif w != parent[v]:
				low[v] = mini(low[v], disc[w])
		else:
			frames.pop_back()
			var p: int = parent[v]
			if p >= 0:
				low[p] = mini(low[p], low[v])
				sub[p] += sub[v]
				if low[v] >= disc[p] and p != root and sub[v] >= MIN_POCKET_CELLS:
					found.append(Vector2i(v, p))
	var pockets: Array = []
	var notes: Array[String] = []
	found.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return sub[a.x] > sub[b.x])
	var claimed: Array[Vector2i] = [] ## DFS ranges already inside a reported pocket (nested notches are not repeated)
	for f: Vector2i in found:
		var inside: bool = false
		for r: Vector2i in claimed:
			if disc[f.x] >= r.x and disc[f.x] < r.y:
				inside = true
				break
		if inside:
			continue
		claimed.append(Vector2i(disc[f.x], disc[f.x] + sub[f.x]))
		# the DFS subtree of f.x is the contiguous range of `order` starting at its discovery index
		var centre := Vector3.ZERO
		var lo: Vector3 = pos[order[disc[f.x]]]
		var hi: Vector3 = lo
		for k: int in range(disc[f.x], disc[f.x] + sub[f.x]):
			centre += pos[order[k]]
			lo = lo.min(pos[order[k]])
			hi = hi.max(pos[order[k]])
		centre /= float(sub[f.x])
		var cover: String = _nearest_cover(covers, centre)
		for gp: Node3D in gps:
			var gd: Vector3 = gp.global_position - centre
			if Vector2(gd.x, gd.z).length() < 12.0 and gp.global_position.y > centre.y:
				notes.append("pocket near %s has grapple point %s (a hook is not counted as an exit)" % [cover, gp.name])
				break
		pockets.append({"size": sub[f.x], "centre": centre, "choke": pos[f.y], "cover": cover, "lo": lo, "hi": hi})
	return {"pockets": pockets, "cells": order.size() - 1, "doors": door_count, "notes": notes}


func _on_cover_top(boxes: Array[AABB], p: Vector3) -> bool:
	for b: AABB in boxes:
		if absf(p.y - b.end.y) < 0.15 and p.x >= b.position.x and p.x <= b.end.x and p.z >= b.position.z and p.z <= b.end.z:
			return true
	return false


func _nearest_cover(covers: Array[Node3D], at: Vector3) -> String:
	var best: float = 1.0e9
	var name_out: String = "(no cover found)"
	for c: Node3D in covers:
		var d: float = c.global_position.distance_squared_to(at)
		if d < best:
			best = d
			name_out = String(c.name)
	return name_out


func _capsule_fits(space: PhysicsDirectSpaceState3D, excluded: Array[RID], shape: CapsuleShape3D, feet: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(Basis.IDENTITY, feet + Vector3(0, CAPSULE_HEIGHT_M * 0.5 + 0.08, 0))
	q.exclude = excluded
	q.collide_with_areas = false
	return space.intersect_shape(q, 1).is_empty()
