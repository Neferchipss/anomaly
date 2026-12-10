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
## Arenas still being built, keyed by the scene file stem the finished arena will have.
## If the scene exists, it is checked like any other; if not, the row prints as pending.
const KNOWN_PENDING: Dictionary = {
	"l4_a1_checkpoint_rampart": "#449 Level 4 Arena 1 (Checkpoint Rampart)",
	"l5_a1_furnace_foundry": "#452 Level 5 Arena 1 (Furnace Foundry)",
}
## Stages that are not `Arena` scenes with hand-placed pickups, with the reason.
const EXEMPT: Dictionary = {
	"l5_boss_heart": "boss stage: rotating SupplyStation drops (test_l5_boss_phases)",
}

## Deliberate high-ground rewards that sit mid-arena (existing arena tests require them). They still
## must stand on solid floor and not in a collider, but are exempt from the 6 m edge rule and do
## NOT count toward the minimums, so a fight never depends on a pickup in the open.
const CENTRAL_BONUS: Dictionary = {
	"l2_a2_hanging_derrick": ["HealthSmall_Landing"],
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
	for stem: String in KNOWN_PENDING:
		var found := false
		for path: String in scenes:
			if path.get_file().get_basename() == stem:
				found = true
		if not found:
			rows.append("%-26s pending: %s" % [stem, KNOWN_PENDING[stem]])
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
		for p: Node in container.get_children():
			if not (p is Node3D) or p.get("pickup_kind") == null:
				continue
			var kind: StringName = p.get("pickup_kind")
			var bonus: bool = CENTRAL_BONUS.get(stem, []).has(String(p.name))
			var at_edge: bool = _check_placement(stem, p as Node3D, kind, space, bonus)
			if bonus or not at_edge:
				counts[&"bonus"] += 1
				continue
			counts[kind if counts.has(kind) else &"other"] += 1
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
