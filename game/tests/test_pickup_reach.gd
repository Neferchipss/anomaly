extends RefCounted
## Every health, ammo and satchel pickup in the arenas of Levels 1-5 and the boss hall can be reached by a
## player with the tools that level gives, and none sits in a wall (task #1257).
## Doors and shutters (`ArenaDoor`) are ignored: they open when the pickup behind them is wanted.
##  1. PLACEMENT: the pickup is not inside collision geometry and has floor within FLOOR_BELOW_M below it.
##  2. REACH, cheapest way first:
##     WALK    flood-fill over floor cells from the arena entry (`PlayerSpawn`): step up <= JUMP_M, drop <= DROP_M,
##             head-high clear line between cells.
##     GRAPPLE (Level 2+) the pickup is within HOOK_RANGE_M and in line of sight of a `GrapplePoint` that is
##             itself reachable (a flooded cell within range and line of sight, or another reachable point);
##             a hooked point's landing floor is flooded too, so the ledge beyond it counts as reachable.
##     BLAST   (Level 3+, satchel in hand) the pickup is at most BLAST_UP_M above, and BLAST_NEAR_M beside, a
##             reachable standing spot, with a clear line.
## Tools per level use the `ToolUnlocks` ids (Level 1 walks only; Level 2 adds the grapple; Level 3 on adds the
## satchel; the boss hall has all). Prints a table: arena, pickup, how it is reached.

const LEVEL_DIRS: Array[String] = ["level1", "level2", "level3", "level4", "level5"]
const BOSS_HALL := "res://levels/level5/l5_boss_heart.tscn"
const CONTAINER_NAMES: Array[StringName] = [&"Pickups", &"PickupSpots"]
const KINDS_PREFIX: Array[String] = ["health", "ammo", "satchel"]

const FLOOR_BELOW_M := 0.5
const STEP_M := 0.5 ## a kerb the player walks over without jumping
const JUMP_M := 1.6 ## the highest step a jump clears
const DROP_M := 12.0
const HOOK_RANGE_M := 25.0
const BLAST_UP_M := 8.0
const BLAST_NEAR_M := 6.0
const CELL := 1.5
const MAX_CELLS := 9000
const HEAD_M := 1.8
const WALK_TOL_M := 1.5 ## a pickup counts as walked-to within this of a flooded cell
const NEIGHBOURS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1),
]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_every_pickup_is_reachable_and_not_in_a_wall() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var paths: Array[String] = _discover_arena_scenes()
	paths.append(BOSS_HALL)
	if paths.size() < 10:
		fail("expected the 9 arenas plus the boss hall, found %d scenes" % paths.size())
	var rows: Array[String] = []
	var total := 0
	for path: String in paths:
		total += await _check_arena(tree, path, rows)
	if total < 30:
		fail("only %d pickups checked across all arenas, expected more" % total)
	print("pickup reach: arena | pickup | kind | at | how")
	for row: String in rows:
		print(row)
	print("pickup reach: %d pickups checked in %d arenas" % [total, paths.size()])


func _check_arena(tree: SceneTree, path: String, rows: Array[String]) -> int:
	var stem: String = path.get_file().get_basename()
	var packed: PackedScene = load(path) as PackedScene
	if packed == null:
		fail("%s: failed to load" % stem)
		return 0
	var scene: Node3D = packed.instantiate() as Node3D
	tree.root.add_child(scene)
	for _i: int in range(4):
		await tree.physics_frame
	# An arena that locks pickups away until a late wave (the Killing Yard annex) is checked in its opened state.
	if scene.has_method(&"open_bunker"):
		scene.call(&"open_bunker", true)
		for _j: int in range(3):
			await tree.physics_frame
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	var excluded: Array[RID] = _bodies_to_ignore(scene)
	var pickups: Array[Dictionary] = _pickups(scene)
	var tools: Array[StringName] = _tools_for(stem)
	var entry: Node3D = scene.get_node_or_null("PlayerSpawn") as Node3D
	if entry == null:
		entry = scene.get_node_or_null("Arena/CheckpointSpawn") as Node3D
	if entry == null:
		fail("%s: no PlayerSpawn or Arena/CheckpointSpawn to start the walk from" % stem)
		_free(tree, scene)
		return 0
	var no_tools: Array[StringName] = []
	var walk_reach: Dictionary = _flood(space, excluded, scene, entry.global_position, no_tools)
	var reach: Dictionary = _flood(space, excluded, scene, entry.global_position, tools)
	for p: Dictionary in pickups:
		var pos: Vector3 = p["pos"]
		var label := "%s: %s at %s" % [stem, p["name"], str(pos.snapped(Vector3(0.01, 0.01, 0.01)))]
		var placed: bool = _check_placement(space, excluded, pos, label)
		var how: String = "-"
		if placed:
			how = _how_reached(space, excluded, walk_reach, no_tools, pos)
			if how == "":
				how = _how_reached(space, excluded, reach, tools, pos)
				if how.begins_with("walk"):
					how = "grapple, then " + how # the floor it stands on is only reachable by a hooked point
			if how == "":
				how = "UNREACHABLE"
				fail("%s cannot be reached with tools %s (walk cells %d, hooks %d)" % [
					label, str(tools), (reach["cells"] as Array).size(), (reach["hooks"] as Array).size()])
		else:
			how = "BAD PLACEMENT"
		rows.append("%-26s %-28s %-14s (%7.1f,%5.1f,%7.1f)  %s" % [
			stem, p["name"], p["kind"], pos.x, pos.y, pos.z, how])
	_free(tree, scene)
	return pickups.size()


func _free(tree: SceneTree, scene: Node3D) -> void:
	tree.root.remove_child(scene)
	scene.free()


# ---------- placement ----------

func _check_placement(space: PhysicsDirectSpaceState3D, excluded: Array[RID], pos: Vector3, label: String) -> bool:
	var ok := true
	for h: float in [0.3, 1.0]:
		var pt := PhysicsPointQueryParameters3D.new()
		pt.position = pos + Vector3(0, h, 0)
		pt.collide_with_areas = false
		pt.exclude = excluded
		var inside: Array[Dictionary] = space.intersect_point(pt, 1)
		if not inside.is_empty():
			fail("%s is inside collision geometry (%s) at +%.1f m" % [label, str((inside[0]["collider"] as Node).get_path()), h])
			ok = false
			break
	var down := PhysicsRayQueryParameters3D.create(pos + Vector3(0, 0.2, 0), pos + Vector3(0, -FLOOR_BELOW_M, 0))
	down.collide_with_areas = false
	down.exclude = excluded
	if space.intersect_ray(down).is_empty():
		fail("%s has no floor or standing surface within %.1f m below it" % [label, FLOOR_BELOW_M])
		ok = false
	return ok


# ---------- reach ----------

## Floods the walkable floor from `start`, growing through every grapple point it can hook (when the tool is held).
## Returns {cells: Array[Vector3] (standing spots), hooks: Array[Node3D] (reachable points)}.
func _flood(space: PhysicsDirectSpaceState3D, excluded: Array[RID], scene: Node3D, start: Vector3, tools: Array[StringName]) -> Dictionary:
	var cells: Array[Vector3] = []
	var seen: Dictionary = {}
	var hooks: Array[Node3D] = []
	var points: Array[Node3D] = []
	if tools.has(ToolUnlocks.GRAPPLE):
		for n: Node in scene.get_tree().get_nodes_in_group(&"grapple_point"):
			if scene.is_ancestor_of(n) and n is Node3D and bool(n.get(&"enabled")):
				points.append(n as Node3D)
	var seeds: Array[Vector3] = []
	var land: Dictionary = _floor_below(space, excluded, start + Vector3(0, 0.5, 0))
	seeds.append(land.position if not land.is_empty() else start)
	var grew := true
	while grew:
		grew = false
		while not seeds.is_empty():
			_flood_from(space, excluded, seeds.pop_back(), start, cells, seen)
		# Hook any point a flooded cell (or an earlier hooked point) can reach.
		for gp: Node3D in points:
			if hooks.has(gp):
				continue
			if _hookable(space, excluded, gp, cells, hooks):
				hooks.append(gp)
				var gl: Dictionary = _floor_below(space, excluded, gp.global_position + Vector3(0, 0.1, 0))
				if not gl.is_empty():
					seeds.append(gl.position)
				grew = true
	return {"cells": cells, "hooks": hooks}


func _flood_from(space: PhysicsDirectSpaceState3D, excluded: Array[RID], spot: Vector3, origin: Vector3,
		cells: Array[Vector3], seen: Dictionary) -> void:
	var first := Vector3i(roundi((spot.x - origin.x) / CELL), roundi(spot.y), roundi((spot.z - origin.z) / CELL))
	if seen.has(first):
		return
	seen[first] = true
	cells.append(spot)
	var queue: Array[Vector3] = [spot]
	var head := 0
	while head < queue.size() and cells.size() < MAX_CELLS:
		var cur: Vector3 = queue[head]
		head += 1
		var cx: int = roundi((cur.x - origin.x) / CELL)
		var cz: int = roundi((cur.z - origin.z) / CELL)
		var head_pt: Vector3 = cur + Vector3(0, HEAD_M, 0)
		for d: Vector2i in NEIGHBOURS:
			var nx: int = cx + d.x
			var nz: int = cz + d.y
			var ahead := Vector3(origin.x + nx * CELL, head_pt.y, origin.z + nz * CELL)
			if _blocked(space, excluded, head_pt, ahead):
				continue
			var land: Dictionary = _floor_below(space, excluded, ahead)
			if land.is_empty():
				continue
			var p: Vector3 = land.position
			if p.y - cur.y > JUMP_M or cur.y - p.y > DROP_M:
				continue
			var key := Vector3i(nx, roundi(p.y), nz)
			if seen.has(key):
				continue
			seen[key] = true
			cells.append(p)
			queue.append(p)


func _hookable(space: PhysicsDirectSpaceState3D, excluded: Array[RID], gp: Node3D, cells: Array[Vector3], hooks: Array[Node3D]) -> bool:
	var target: Vector3 = gp.global_position
	for c: Vector3 in cells:
		var eye: Vector3 = c + Vector3(0, 1.6, 0)
		var d: float = eye.distance_to(target)
		if d <= HOOK_RANGE_M and d >= 1.5 and not _blocked(space, excluded, eye, target):
			return true
	for other: Node3D in hooks:
		var d2: float = other.global_position.distance_to(target)
		if d2 <= HOOK_RANGE_M and d2 >= 1.5 and not _blocked(space, excluded, other.global_position, target):
			return true
	return false


## "" when not reachable, else a short description of the way.
func _how_reached(space: PhysicsDirectSpaceState3D, excluded: Array[RID], reach: Dictionary, tools: Array[StringName], pos: Vector3) -> String:
	var cells: Array[Vector3] = reach["cells"]
	var hooks: Array[Node3D] = reach["hooks"]
	var best_dy := INF
	for c: Vector3 in cells:
		if Vector2(c.x - pos.x, c.z - pos.z).length() <= WALK_TOL_M and absf(c.y - pos.y) <= JUMP_M:
			best_dy = minf(best_dy, absf(c.y - pos.y))
	if best_dy < INF:
		return "walk" if best_dy <= STEP_M else "walk + jump"
	var lift: Vector3 = pos + Vector3(0, 0.6, 0)
	if tools.has(ToolUnlocks.GRAPPLE):
		for gp: Node3D in hooks:
			var d: float = gp.global_position.distance_to(lift)
			if d <= HOOK_RANGE_M and not _blocked(space, excluded, gp.global_position, lift):
				return "grapple (%s, %.1f m)" % [gp.name, d]
	if tools.has(ToolUnlocks.SATCHEL):
		for c: Vector3 in cells:
			var up: float = pos.y - c.y
			if up > 0.0 and up <= BLAST_UP_M and Vector2(c.x - pos.x, c.z - pos.z).length() <= BLAST_NEAR_M:
				var from: Vector3 = c + Vector3(0, HEAD_M, 0)
				if not _blocked(space, excluded, from, lift):
					return "blast jump (%.1f m up)" % up
	return ""


# ---------- geometry helpers ----------

func _floor_below(space: PhysicsDirectSpaceState3D, excluded: Array[RID], from: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, -80, 0))
	q.exclude = excluded
	q.collide_with_areas = false
	return space.intersect_ray(q)


func _blocked(space: PhysicsDirectSpaceState3D, excluded: Array[RID], a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b)
	q.exclude = excluded
	q.collide_with_areas = false
	return not space.intersect_ray(q).is_empty()


func _bodies_to_ignore(scene: Node3D) -> Array[RID]:
	var out: Array[RID] = []
	var stack: Array[Node] = [scene]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		# Doors and shutters are open by the time a pickup behind one is wanted (the annex cache opens on Wave 3).
		if n is CharacterBody3D or n is ArenaDoor or n.is_in_group(&"player") or n.is_in_group(&"enemy"):
			if n is CollisionObject3D:
				out.append((n as CollisionObject3D).get_rid())
	return out


## Tool ids the player has on entering this arena (the level-start kit; see ToolUnlocks).
func _tools_for(stem: String) -> Array[StringName]:
	var level: int = int(stem.substr(1, 1))
	var tools: Array[StringName] = []
	if level >= 2:
		tools.append(ToolUnlocks.GRAPPLE)
	if level >= 3:
		tools.append(ToolUnlocks.SATCHEL)
	return tools


## Health, ammo and satchel pickups of an arena: `pickup_kind` nodes in `Pickups` / `PickupSpots`, and the
## supply stations of the boss hall (which drop refills at their `Slot`, 0.7 m above the station floor).
func _pickups(scene: Node3D) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for container_name: StringName in CONTAINER_NAMES:
		var container: Node = scene.get_node_or_null(NodePath(String(container_name)))
		if container == null:
			continue
		for p: Node in container.get_children():
			if not (p is Node3D) or p.get("pickup_kind") == null:
				continue
			var kind: String = String(p.get("pickup_kind"))
			for prefix: String in KINDS_PREFIX:
				if kind.begins_with(prefix):
					out.append({"name": p.name, "kind": kind, "pos": (p as Node3D).global_position})
					break
	var stations: Node = scene.get_node_or_null("SupplyStations")
	if stations != null:
		for s: Node in stations.get_children():
			# The slot hovers 0.7 m over the station floor; the floor spot is what the player stands on.
			if s is Node3D and s.get_node_or_null("Slot") != null:
				out.append({"name": s.name, "kind": "supply", "pos": (s as Node3D).global_position})
	return out


func _discover_arena_scenes() -> Array[String]:
	var out: Array[String] = []
	var re := RegEx.new()
	re.compile("^l[1-5]_a[0-9]_[a-z0-9_]+\\.tscn$")
	for dir_name: String in LEVEL_DIRS:
		var dir_path := "res://levels/%s" % dir_name
		for file: String in DirAccess.get_files_at(dir_path):
			if re.search(file) == null or file.get_basename().ends_with("_proof"):
				continue
			out.append("%s/%s" % [dir_path, file])
	out.sort()
	return out
