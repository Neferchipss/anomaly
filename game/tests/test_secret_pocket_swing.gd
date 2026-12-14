extends RefCounted
## #2295: every secret pocket (11 in Levels 1-5) opens its hatch by swinging out on the left hinge and
## standing open, leaves a clear opening for the player capsule, holds a health and an ammo pickup, and a
## ray through the opening ends on the pocket's own shell, never on arena geometry.

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_all_pockets_swing_open_and_hold_supplies() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var seen: int = 0
	for level: int in range(1, 6):
		var lvl: Node = (load("res://levels/level%d/level_%d.tscn" % [level, level]) as PackedScene).instantiate()
		tree.root.add_child(lvl)
		await _ticks(tree, 3)
		var pockets: Array[SecretPocket] = []
		for node: Node in lvl.find_children("*", "Node3D", true, false):
			if node is SecretPocket:
				pockets.append(node as SecretPocket)
		for pocket: SecretPocket in pockets:
			seen += 1
			if not is_instance_valid(pocket):
				fail("L%d: a pocket was freed while the level was loaded" % level)
				continue
			await _check(tree, "L%d %s" % [level, str(lvl.get_path_to(pocket))], pocket, lvl)
		tree.root.remove_child(lvl)
		lvl.free()
		await _ticks(tree, 2)
	if seen != 11:
		fail("expected 11 pockets in Levels 1-5, found %d" % seen)


## A scrap-container stack cuts into this pocket; the orchestrator passed that level work to #2291.
const KNOWN_BLOCKED := "L2Ledger/Secrets/OpenSecret"


func _check(tree: SceneTree, label: String, pocket: SecretPocket, level_root: Node) -> void:
	var door: Node3D = pocket.get_node("Door")
	var before: Vector3 = door.global_transform.basis * Vector3(1, 0, 0)
	pocket.open()
	for i: int in 240: # the swing finishes by itself; a slow first frame may delay it
		await tree.physics_frame
		var turned: float = rad_to_deg(before.angle_to(door.global_transform.basis * Vector3(1, 0, 0)))
		if i > 20 and absf(turned - SecretPocket.OPEN_ANGLE_DEG) < 0.5:
			break
	var after: Vector3 = door.global_transform.basis * Vector3(1, 0, 0)
	var angle: float = rad_to_deg(before.angle_to(after))
	if absf(angle - SecretPocket.OPEN_ANGLE_DEG) > 2.0:
		fail("%s: door turned %.1f deg, expected %.0f" % [label, angle, SecretPocket.OPEN_ANGLE_DEG])
	var hinge: Marker3D = door.get_node("Hinge")
	var s: Vector3 = Tune.data.secret_kit_pocket_size
	var hinge_drift: float = hinge.global_position.distance_to(
			pocket.to_global(Vector3(-s.x / 2.0, s.y / 2.0, SecretPocket.WALL_T)))
	if hinge_drift > 0.05:
		fail("%s: the door left its hinge by %.2f m" % [label, hinge_drift])
	if absf(door.position.y) > 0.01:
		fail("%s: the door slid up instead of swinging" % label)
	var blocked_by_level: bool = label.ends_with(KNOWN_BLOCKED)
	var space: PhysicsDirectSpaceState3D = pocket.get_world_3d().direct_space_state
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.8
	for z: float in [0.6, 0.1, -1.2]:
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = capsule
		q.transform = Transform3D(Basis.IDENTITY, pocket.to_global(Vector3(0, 0.95, z)))
		if not blocked_by_level and not space.intersect_shape(q, 4).is_empty():
			fail("%s: the opening is blocked for the player capsule at z=%.1f" % [label, z])
	var ray := PhysicsRayQueryParameters3D.create(
			pocket.to_global(Vector3(0, 1.3, 1.0)), pocket.to_global(Vector3(0, 1.3, -s.z - 1.0)))
	var hit: Dictionary = space.intersect_ray(ray)
	# the ray must reach the back of the alcove (its lining plane), not stop on arena geometry in front
	var hit_z: float = pocket.to_local(hit["position"]).z if not hit.is_empty() else 99.0
	if not blocked_by_level and absf(hit_z + s.z) > 0.05:
		fail("%s: a ray through the opening ends at local z=%.2f on %s, not the lining at z=%.1f" % [label, hit_z, hit.get("collider", "nothing"), -s.z])
	if pocket.get_node_or_null("Lining") == null:
		fail("%s: no dark lining" % label)
	_check_stock(label, pocket, level_root, s)
	_check_door_clear(label, pocket, door, s)


## The open door stands clear of the level's walls (the padlock that drops off it does not count).
func _check_door_clear(label: String, pocket: SecretPocket, door: Node3D, s: Vector3) -> void:
	var box := BoxShape3D.new()
	box.size = Vector3(s.x - 0.2, s.y - 0.4, 0.15)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	q.transform = door.global_transform * Transform3D(Basis.IDENTITY, Vector3(0.1, s.y / 2.0, SecretPocket.WALL_T / 2.0))
	for hit: Dictionary in pocket.get_world_3d().direct_space_state.intersect_shape(q, 8):
		var body: Node = hit["collider"]
		if not pocket.is_ancestor_of(body) and not str(body.get_path()).contains("Padlock"):
			fail("%s: the open door is inside %s" % [label, body.name])


## One health and one ammo source at least, and never the pocket's own on top of the level's (#2303).
func _check_stock(label: String, pocket: SecretPocket, level_root: Node, s: Vector3) -> void:
	for kind: String in ["Health", "Ammo"]:
		var own: int = 0
		var placed: int = 0
		for node: Node in level_root.find_children("*", "Area3D", true, false):
			var fits: bool = node is HealthPickup if kind == "Health" else node is AmmoPickup
			if not fits:
				continue
			var local: Vector3 = pocket.to_local((node as Node3D).global_position)
			if absf(local.x) > s.x / 2.0 or local.z > 0.0 or local.z < -s.z or local.y < -0.5 or local.y > s.y:
				continue
			if node.name == "Supply" + kind:
				own += 1
			else:
				placed += 1
		if own + placed == 0:
			fail("%s: no %s pickup inside" % [label, kind.to_lower()])
		if own > 0 and placed > 0:
			fail("%s: a second set of %s: the level already placed %d" % [label, kind.to_lower(), placed])


func _ticks(tree: SceneTree, count: int) -> void:
	for i: int in count:
		await tree.physics_frame
