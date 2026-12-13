extends RefCounted
## #1927: Level 3 holds its full Ledger again (12 Salvage, 5 Remnants, a padlock Secret, a tool Secret with the
## Contraband), every find stands on a floor outside geometry, and a player brought next to each one collects it.

const SCENE_PATH := "res://levels/level3/level_3.tscn"
const LEVEL := &"level_3"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _all(node: Node, pred: Callable, out: Array) -> Array:
	if pred.call(node):
		out.append(node)
	for child: Node in node.get_children():
		_all(child, pred, out)
	return out


func _ticks(tree: SceneTree, n: int) -> void:
	for i: int in n:
		await tree.physics_frame


func _load(tree: SceneTree) -> Node3D:
	var scene: Node3D = (load(SCENE_PATH) as PackedScene).instantiate() as Node3D
	tree.root.add_child(scene)
	tree.current_scene = scene
	await _ticks(tree, 6)
	# no fights: the arenas must not lock or spawn while the player is carried around
	for area: Node in _all(scene, func(n: Node) -> bool: return n is Arena, []):
		var trigger := area.get_node_or_null((area as Arena).trigger_volume_path) as Area3D
		if trigger != null:
			trigger.monitoring = false
	return scene


func _put(tree: SceneTree, player: CharacterBody3D, at: Vector3) -> void:
	player.velocity = Vector3.ZERO
	player.global_position = at
	await _ticks(tree, 20)


## Solid world only: the finds themselves and their Damageable bodies are not obstacles.
func _buried(space: PhysicsDirectSpaceState3D, item: Node3D) -> String:
	var query := PhysicsShapeQueryParameters3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.25
	query.shape = sphere
	query.collision_mask = 1
	query.transform = Transform3D(Basis.IDENTITY, item.global_position + Vector3.UP * 0.6)
	for hit: Dictionary in space.intersect_shape(query, 8):
		var other: Node = hit["collider"]
		if other != item and not item.is_ancestor_of(other) and not other is CharacterBody3D:
			return "%s overlaps %s at %s" % [item.name, other.get_path(), str(item.global_position)]
	var ray := PhysicsRayQueryParameters3D.create(item.global_position + Vector3.UP * 0.5,
			item.global_position + Vector3.DOWN * 0.4, 1)
	if item is CollisionObject3D:
		ray.exclude = [(item as CollisionObject3D).get_rid()]
	if space.intersect_ray(ray).is_empty():
		return "%s floats at %s" % [item.name, str(item.global_position)]
	return ""


func test_every_find_of_level_3_can_be_collected() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var ledger: Node = tree.root.get_node(^"Ledger")
	ledger.call(&"reset")
	var scene: Node3D = await _load(tree)
	var player := scene.get_node("Player") as CharacterBody3D
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state

	var props: Array = _all(scene, func(n: Node) -> bool: return n is Breakable and n.marked, [])
	var remnants: Array = _all(scene, func(n: Node) -> bool: return n is RemnantPickup, [])
	var pockets: Array = _all(scene, func(n: Node) -> bool: return n is SecretPocket, [])
	var contraband: Array = _all(scene, func(n: Node) -> bool: return n.get(&"contraband_id") != null, [])
	for pair: Array in [["Salvage", props.size(), 12], ["Remnants", remnants.size(), 5],
			["Secrets", pockets.size(), 2], ["Contraband", contraband.size(), 1]]:
		if pair[1] != pair[2]:
			fail("%d %s in the level, expected %d" % [pair[1], pair[0], pair[2]])
	var tools: Array = pockets.filter(func(p: SecretPocket) -> bool: return p.tool != &"")
	if tools.size() != 1:
		fail("expected exactly 1 tool Secret, got %d" % tools.size())
	elif not contraband.is_empty() and not tools[0].is_ancestor_of(contraband[0]):
		fail("the Contraband is not inside the tool Secret")

	for item: Node3D in props + remnants + contraband:
		var why: String = _buried(space, item)
		if why != "":
			fail(why)

	# Secrets: the padlock's keyhole for the plain one, a satchel blast on the vent for the tool one
	for pocket: SecretPocket in pockets:
		if pocket.tool == &"":
			var lock: Node = pocket.get_node_or_null(^"Padlock")
			if lock == null:
				fail("%s has no padlock" % pocket.name)
				continue
			(lock.get_node("Weakpoint") as Hurtbox).hit(20.0, null)
		else:
			var plate := pocket.get_node_or_null(^"Door/VentPlate") as Node3D
			if plate == null:
				fail("%s has no vent plate" % pocket.name)
				continue
			Events.explosion.emit(plate.global_position, 4.0, 10.0, null)
		await _ticks(tree, 60)
		if not pocket.is_open:
			fail("%s did not open" % pocket.name)
			continue
		await _put(tree, player, pocket.to_global(Vector3(0.0, 0.1, -1.2)))

	# the pocket's Remnant is already taken (and freed) by walking in
	for pickup: Variant in remnants + contraband:
		if is_instance_valid(pickup):
			await _put(tree, player, (pickup as Node3D).global_position + Vector3.UP * 0.1)

	for prop: Breakable in props:
		await _put(tree, player, prop.global_position + Vector3(0.0, 1.2, 0.0))
		prop.apply_damage(100.0, player)
		await tree.physics_frame

	var got: Dictionary = ledger.call(&"get_level", LEVEL)
	for key: String in ["salvage", "remnants", "secrets", "contraband"]:
		var want: int = {"salvage": 12, "remnants": 5, "secrets": 2, "contraband": 1}[key]
		if int(got[key]) != want:
			fail("the Ledger counted %d %s for %s, expected %d: %s" % [got[key], key, LEVEL, want, str(got["items"][key])])
	ledger.call(&"reset")
	tree.root.remove_child(scene)
	tree.current_scene = null
	scene.free()
