extends RefCounted
## #854: the 12 signs and 4 tableaus (#659) sit in the connectors of Levels 1 to 3, off the walking line,
## on the floor, never within 20 m of a SpawnChute or inside an arena's lockdown (trigger) volume.

const CONNECTORS: Array[String] = [
	"res://levels/level1/l1_c1a_sunlit_ridge.tscn",
	"res://levels/level1/l1_c1b_siphon_culvert.tscn",
	"res://levels/level1/l1_c2_exit_connector.tscn",
	"res://levels/level2/l2_c2a_riggers_gap.tscn",
	"res://levels/level2/l2_c2b_cable_catwalk.tscn",
	"res://levels/level3/l3_c3a_shanty_overpass.tscn",
	"res://levels/level3/l3_c3b_blast_breach.tscn",
]
const LEVELS: Array[String] = [
	"res://levels/level1/level_1.tscn",
	"res://levels/level2/level_2.tscn",
	"res://levels/level3/level_3.tscn",
]
const ART_DIR := "res://art/props/signs/"
const TABLEAUS: Array[String] = ["dinner_table", "sign_barricade", "posed_jackal_shell", "brute_oven"]
const CHUTE_CLEARANCE_M := 20.0
const MIN_OFF_LINE_M := 2.5
const MAX_FLOOR_GAP_M := 0.3

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _wanted() -> Array[String]:
	var out: Array[String] = []
	for i in range(1, 13):
		out.append(ART_DIR + "sign_%02d.tscn" % i)
	for t in TABLEAUS:
		out.append(ART_DIR + "tableau_%s.tscn" % t)
	return out


## Sign/tableau instances under a node: any descendant whose scene file lives in the signs art folder.
func _art_nodes(n: Node, out: Array) -> void:
	for c in n.get_children():
		if c.scene_file_path.begins_with(ART_DIR):
			out.append(c)
		else:
			_art_nodes(c, out)


func _find_all(n: Node, pred: Callable, out: Array) -> void:
	if pred.call(n):
		out.append(n)
	for c in n.get_children():
		_find_all(c, pred, out)


func _seg_dist_xz(p: Vector3, a: Vector3, b: Vector3) -> float:
	var pa := Vector2(p.x, p.z)
	var a2 := Vector2(a.x, a.z)
	var ab := Vector2(b.x, b.z) - a2
	var t := 0.0 if ab.length_squared() < 0.0001 else clampf((pa - a2).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return pa.distance_to(a2 + ab * t)


func _route(scene: Node3D) -> Array[Vector3]:
	var pts: Array[Vector3] = []
	pts.append((scene.get_node("Start") as Node3D).global_position)
	var wp: Node = scene.get_node_or_null("PathWaypoints")
	if wp != null:
		for c in wp.get_children():
			pts.append((c as Node3D).global_position)
	pts.append((scene.get_node("End") as Node3D).global_position)
	return pts


func test_every_sign_and_tableau_is_placed_in_a_connector() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var seen: Dictionary = {}
	for path in CONNECTORS:
		var scene := (load(path) as PackedScene).instantiate() as Node3D
		var found: Array = []
		_art_nodes(scene, found)
		for n in found:
			seen[(n as Node).scene_file_path] = true
		scene.free()
	for w in _wanted():
		if not seen.has(w):
			fail("%s is not placed in any connector" % w)


func test_signs_are_on_the_floor_and_off_the_walking_line() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for path in CONNECTORS:
		var scene := (load(path) as PackedScene).instantiate() as Node3D
		tree.root.add_child(scene)
		for i in range(4):
			await tree.physics_frame
		var found: Array = []
		_art_nodes(scene, found)
		if found.is_empty():
			fail("%s has no sign or tableau" % path.get_file())
		var route := _route(scene)
		var space := scene.get_world_3d().direct_space_state
		for n in found:
			var node := n as Node3D
			var p := node.global_position
			var line := 1e9
			for k in range(route.size() - 1):
				line = minf(line, _seg_dist_xz(p, route[k], route[k + 1]))
			if line < MIN_OFF_LINE_M:
				fail("%s/%s is %.1f m from the walking line" % [path.get_file(), node.name, line])
			var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.0, 0), p + Vector3(0, -2.0, 0))
			var hit := space.intersect_ray(q)
			if hit.is_empty():
				fail("%s/%s has no floor under it" % [path.get_file(), node.name])
			elif absf((hit["position"] as Vector3).y - p.y) > MAX_FLOOR_GAP_M:
				fail("%s/%s floats or sinks %.2f m" % [path.get_file(), node.name, (hit["position"] as Vector3).y - p.y])
		tree.root.remove_child(scene)
		scene.free()


func test_no_sign_near_a_chute_or_inside_a_lockdown_volume() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for path in LEVELS:
		var scene := (load(path) as PackedScene).instantiate() as Node3D
		tree.root.add_child(scene)
		await tree.physics_frame
		var arts: Array = []
		_art_nodes(scene, arts)
		if arts.is_empty():
			fail("%s has no placed signs" % path.get_file())
		var chutes: Array = []
		_find_all(scene, func(n: Node) -> bool: return n is SpawnChute, chutes)
		var arenas: Array = []
		_find_all(scene, func(n: Node) -> bool: return n is Arena, arenas)
		# Level 1 arenas spawn from plain markers, not chutes: those count as spawn spots too.
		for ar in arenas:
			for m in (ar as Arena).get_spawn_points():
				chutes.append(m)
		if chutes.is_empty():
			fail("%s: found no SpawnChute or spawn point to check against" % path.get_file())
		for a in arts:
			var p := (a as Node3D).global_position
			for c in chutes:
				var d := p.distance_to((c as Node3D).global_position)
				if d < CHUTE_CLEARANCE_M:
					fail("%s/%s is %.1f m from chute %s" % [path.get_file(), (a as Node).name, d, (c as Node).name])
			for ar in arenas:
				var vol: Node = (ar as Arena).get_node_or_null((ar as Arena).trigger_volume_path)
				if vol == null:
					continue
				for sh in vol.get_children():
					if sh is CollisionShape3D and (sh as CollisionShape3D).shape is BoxShape3D:
						var local := (sh as CollisionShape3D).global_transform.affine_inverse() * p
						var half := ((sh as CollisionShape3D).shape as BoxShape3D).size * 0.5
						if absf(local.x) <= half.x and absf(local.y) <= half.y and absf(local.z) <= half.z:
							fail("%s/%s is inside arena %s's trigger volume" % [path.get_file(), (a as Node).name, (ar as Node).name])
		tree.root.remove_child(scene)
		scene.free()
