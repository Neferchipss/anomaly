extends RefCounted
## Every arena scene in Levels 1 to 5 carries the pickups DESIGN → Arenas promises (task #721):
## >= 2 health, >= 1 rifle ammo, a pistol-compatible refill path (rifle in Level 1, rifle or
## volley from Level 2), >= 1 satchel in Levels 3 to 5. Each pickup sits within 6 m of the
## arena's boundary wall, over solid floor, and not inside a collider.
## Arenas are discovered by file name (`l<level>_a<n>_*.tscn`), so a new arena is checked
## the moment it lands. Prints a count table per arena.

const LEVEL_DIRS: Array[String] = ["level1", "level2", "level3", "level4", "level5"]
const CONTAINER_NAMES: Array[StringName] = [&"Pickups", &"PickupSpots"]
const MIN_HEALTH := 2
const MIN_RIFLE := 1
const MIN_SATCHEL := 1
const SATCHEL_FROM_LEVEL := 3
const VOLLEY_FROM_LEVEL := 2
const EDGE_MAX_M := 6.0
## A boundary is a wall at least this tall (rays start this far above the pickup).
const WALL_PROBE_UP_M := 8.0
const RAY_DIRS := 16
## Task #1208: exactly one large health per arena (DESIGN D-003 proposal C), high or exposed;
## ammo in both halves of the arena (split at the middle of the entry-to-exit-door line).
const LARGE_HEALTH_SCENE := "res://pickups/health_large.tscn"
## "High": at least this far above the arena origin plane.
const LARGE_HIGH_Y_M := 1.0
## "Exposed": within this distance of the outer wall.
const LARGE_EDGE_M := 4.0
const AMMO_KINDS: Array[StringName] = [&"ammo_rifle", &"ammo_volley"]
## Large health pickups outside the arena fight (a secret annex room), by scene stem.
const LARGE_HEALTH_EXEMPT: Dictionary = {
	"l4_a2_killing_yard": ["HealthLarge_AnnexCache"],
}
## Stages that are not `Arena` scenes with hand-placed pickups, with the reason.
const EXEMPT: Dictionary = {
	"l5_boss_heart": "boss stage: rotating SupplyStation drops (test_l5_boss_phases)",
}

## Deliberate high-ground rewards that sit mid-arena (existing arena tests require them). They still
## must stand on solid floor and not in a collider, but are exempt from the 6 m edge rule and do
## NOT count toward the minimums, so a fight never depends on a pickup in the open.
const CENTRAL_BONUS: Dictionary = {
	"l2_a2_hanging_derrick": ["HealthSmall_Landing", "HealthLarge_LandingFar"],
	"l3_a2_overpass_plaza": ["HealthLarge_OverpassDeck", "Satchel_OverpassEast"],
	"l4_a2_killing_yard": ["HealthLarge_Gantry", "HealthSmall_WestBunkerRoof"],
	"l5_a1_furnace_foundry": ["Satchel_PitFloor"],
}

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_every_arena_has_edge_pickups() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scenes: Array[String] = _discover_arena_scenes()
	if scenes.size() < 7:
		fail("expected at least 7 arena scenes in Levels 1-5, found %d" % scenes.size())
	var rows: Array[String] = []
	for path: String in scenes:
		var row: String = await _check_arena(tree, path)
		rows.append(row)
	rows.sort()
	print("arena pickup counts (edge)   health  rifle  volley  satchel   other  mid-arena")
	for row: String in rows:
		print(row)


func _check_arena(tree: SceneTree, path: String) -> String:
	var stem: String = path.get_file().get_basename()
	var level: int = int(stem.substr(1, 1))
	var packed: PackedScene = load(path) as PackedScene
	if packed == null:
		fail("%s: failed to load" % stem)
		return "%-26s LOAD FAILED" % stem
	var scene: Node3D = packed.instantiate() as Node3D
	tree.root.add_child(scene)
	for _i: int in range(4):
		await tree.physics_frame
	var container: Node = null
	for container_name: StringName in CONTAINER_NAMES:
		container = scene.get_node_or_null(NodePath(String(container_name)))
		if container != null:
			break
	var counts := {&"health": 0, &"ammo_rifle": 0, &"ammo_volley": 0, &"satchel": 0, &"other": 0, &"bonus": 0}
	if container == null:
		fail("%s: no Pickups / PickupSpots container" % stem)
	else:
		var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
		var larges: Array[Node3D] = []
		var ammo: Array[Node3D] = []
		for p: Node in container.get_children():
			if not (p is Node3D) or p.get("pickup_kind") == null:
				continue
			var kind: StringName = p.get("pickup_kind")
			if kind == &"health" and p.scene_file_path == LARGE_HEALTH_SCENE \
					and not LARGE_HEALTH_EXEMPT.get(stem, []).has(String(p.name)):
				larges.append(p as Node3D)
			if AMMO_KINDS.has(kind):
				ammo.append(p as Node3D)
			var bonus: bool = CENTRAL_BONUS.get(stem, []).has(String(p.name))
			var at_edge: bool = _check_placement(stem, p as Node3D, kind, space, bonus)
			if bonus or not at_edge:
				counts[&"bonus"] += 1
				continue
			counts[kind if counts.has(kind) else &"other"] += 1
		_check_large_health(stem, larges, space)
		_check_ammo_halves(stem, scene, ammo)
		var health: int = counts[&"health"]
		var rifle: int = counts[&"ammo_rifle"]
		var volley: int = counts[&"ammo_volley"]
		var satchel: int = counts[&"satchel"]
		if health < MIN_HEALTH:
			fail("%s: needs >= %d health pickups, has %d" % [stem, MIN_HEALTH, health])
		if rifle < MIN_RIFLE:
			fail("%s: needs >= %d rifle ammo pickup, has %d" % [stem, MIN_RIFLE, rifle])
		var refill: int = rifle + (volley if level >= VOLLEY_FROM_LEVEL else 0)
		if refill < 1:
			fail("%s: no pistol-compatible ammo refill path" % stem)
		if level >= SATCHEL_FROM_LEVEL and satchel < MIN_SATCHEL:
			fail("%s: Level %d needs >= %d satchel pickup, has %d" % [stem, level, MIN_SATCHEL, satchel])
	tree.root.remove_child(scene)
	scene.free()
	return "%-26s %5d  %5d  %6d  %7d  %6d  %8d" % [
		stem, counts[&"health"], counts[&"ammo_rifle"], counts[&"ammo_volley"],
		counts[&"satchel"], counts[&"other"], counts[&"bonus"]]


## Exactly one large health, high or exposed (not a floor-level spot in the open).
func _check_large_health(stem: String, larges: Array[Node3D], space: PhysicsDirectSpaceState3D) -> void:
	if larges.size() != 1:
		fail("%s: needs exactly 1 large health pickup, has %d" % [stem, larges.size()])
		return
	var pos: Vector3 = larges[0].global_position
	var wall: float = _nearest_wall(pos, space)
	if pos.y < LARGE_HIGH_Y_M and wall > LARGE_EDGE_M:
		fail("%s: %s at %s is neither above the floor (y >= %.1f) nor within %.0f m of the outer wall (%.1f m)"
				% [stem, larges[0].name, str(pos), LARGE_HIGH_Y_M, LARGE_EDGE_M, wall])


## At least one ammo pickup on each side of the middle of the entry-to-exit line.
func _check_ammo_halves(stem: String, scene: Node3D, ammo: Array[Node3D]) -> void:
	var entry: Node3D = scene.get_node_or_null(^"PlayerSpawn") as Node3D
	if entry == null:
		entry = scene.get_node_or_null(^"Player") as Node3D
	var exit_door: Node3D = scene.get_node_or_null(^"Arena/Doors/ExitDoor") as Node3D
	if entry == null or exit_door == null:
		fail("%s: no PlayerSpawn/Player or Arena/Doors/ExitDoor to split the arena by" % stem)
		return
	var a: Vector3 = entry.global_position
	var b: Vector3 = exit_door.global_position
	a.y = 0.0
	b.y = 0.0
	var axis: Vector3 = b - a
	var mid: float = axis.length_squared() * 0.5
	var near_entry := 0
	var near_exit := 0
	for p: Node3D in ammo:
		var q: Vector3 = p.global_position
		q.y = 0.0
		if (q - a).dot(axis) < mid:
			near_entry += 1
		else:
			near_exit += 1
	if near_entry < 1 or near_exit < 1:
		fail("%s: ammo must sit in both halves of the arena (entry half %d, exit half %d)"
				% [stem, near_entry, near_exit])


func _nearest_wall(pos: Vector3, space: PhysicsDirectSpaceState3D) -> float:
	var nearest: float = INF
	for i: int in range(RAY_DIRS):
		var ang: float = TAU * float(i) / float(RAY_DIRS)
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var from: Vector3 = pos + Vector3(0, WALL_PROBE_UP_M, 0)
		var q := PhysicsRayQueryParameters3D.create(from, from + dir * (EDGE_MAX_M + 20.0))
		q.collide_with_areas = false
		var hit: Dictionary = space.intersect_ray(q)
		if not hit.is_empty():
			nearest = minf(nearest, from.distance_to(hit["position"] as Vector3))
	return nearest


## Returns true when the pickup counts as an edge pickup (floor, free, within the edge range).
func _check_placement(stem: String, p: Node3D, kind: StringName, space: PhysicsDirectSpaceState3D,
		bonus: bool) -> bool:
	var pos: Vector3 = p.global_position
	var label := "%s: %s (%s) at %s" % [stem, p.name, kind, str(pos.snapped(Vector3(0.01, 0.01, 0.01)))]
	# Solid floor right under it.
	var down := PhysicsRayQueryParameters3D.create(pos + Vector3(0, 0.6, 0), pos + Vector3(0, -1.5, 0))
	down.collide_with_areas = false
	if space.intersect_ray(down).is_empty():
		fail("%s has no solid floor under it" % label)
	# Not buried in a collider (probe at chest-of-pickup height).
	var point := PhysicsPointQueryParameters3D.new()
	point.position = pos + Vector3(0, 0.5, 0)
	point.collide_with_areas = false
	var inside: Array[Dictionary] = space.intersect_point(point, 1)
	if not inside.is_empty():
		fail("%s is inside a collider (%s)" % [label, str((inside[0]["collider"] as Node).get_path())])
	# Boundary: nearest tall wall in 16 horizontal directions.
	var nearest: float = INF
	var nearest_dir := Vector3.ZERO
	for i: int in range(RAY_DIRS):
		var ang: float = TAU * float(i) / float(RAY_DIRS)
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var from: Vector3 = pos + Vector3(0, WALL_PROBE_UP_M, 0)
		var q := PhysicsRayQueryParameters3D.create(from, from + dir * (EDGE_MAX_M + 20.0))
		q.collide_with_areas = false
		var hit: Dictionary = space.intersect_ray(q)
		if not hit.is_empty():
			var d: float = from.distance_to(hit["position"] as Vector3)
			if d < nearest:
				nearest = d
				nearest_dir = dir
	if bonus:
		return false
	if nearest > EDGE_MAX_M:
		fail("%s is %s m from the nearest wall (toward %s), must be within %.0f m of the boundary"
				% [label, "no" if is_inf(nearest) else "%.1f" % nearest, str(nearest_dir), EDGE_MAX_M])
		return false
	return true


func _discover_arena_scenes() -> Array[String]:
	var out: Array[String] = []
	var re := RegEx.new()
	re.compile("^l[1-5]_a[0-9]_[a-z0-9_]+\\.tscn$")
	for dir_name: String in LEVEL_DIRS:
		var dir_path := "res://levels/%s" % dir_name
		for file: String in DirAccess.get_files_at(dir_path):
			var stem: String = file.get_basename()
			if re.search(file) == null or stem.ends_with("_proof") or EXEMPT.has(stem):
				continue
			out.append("%s/%s" % [dir_path, file])
	out.sort()
	return out
