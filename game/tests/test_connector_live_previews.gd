extends RefCounted
## #1188: the Brute seen from the Level 3 overlook and the Kite that lifts off in Level 2 are scenery, not
## combatants: in no enemy group, not counted, no attack tokens, nothing to hit or be hit by, and they free themselves.

const C2B := "res://levels/level2/l2_c2b_cable_catwalk.tscn"
const C3B := "res://levels/level3/l3_c3b_blast_breach.tscn"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_brute_patrols_and_is_scenery() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var piece: Node = (load(C3B) as PackedScene).instantiate()
	tree.root.add_child(piece)
	await tree.process_frame
	var brute := piece.get_node_or_null("Geometry/Story/PlazaBrutePatrol") as ConnectorLivePreview
	if brute == null:
		fail("C3B has no PlazaBrutePatrol")
		_free(tree, piece)
		return
	if brute.visual != null:
		fail("the Brute model exists with no player near (costs frames elsewhere)")
	var player := Node3D.new()
	player.add_to_group(&"player")
	piece.add_child(player)
	player.global_position = brute.global_position + Vector3(0, 16, 40)
	brute.step(0.1)
	if piece.get_node_or_null("Geometry/Story/PlazaBrutePlaceholder") != null:
		fail("the static placeholder box is still there")
	if brute.visual == null or brute.visual.get_child_count() == 0:
		fail("the Brute has no real model")
	_check_scenery(brute, "Brute")
	var start: Vector3 = brute.position
	for i: int in 120:
		brute.step(0.1)
	if brute.position.distance_to(start) < 1.0:
		fail("the Brute does not walk")
	if absf(brute.position.y - start.y) > 0.001:
		fail("the Brute left the plaza floor")
	Events.arena_started.emit(&"l3_a2_overpass_plaza")
	if not brute.is_queued_for_deletion():
		fail("the Brute is still there when arena 2 starts")
	player.global_position = brute.global_position + Vector3(0, 0, 900)
	brute.step(0.1)
	if brute.visual != null:
		fail("the Brute model stays loaded when the player is far away")
	_free(tree, piece)


func test_kite_lifts_off_and_frees_itself() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var piece: Node = (load(C2B) as PackedScene).instantiate()
	tree.root.add_child(piece)
	await tree.process_frame
	var kite := piece.get_node_or_null("PerchedKite") as ConnectorLivePreview
	if kite == null:
		fail("C2B has no PerchedKite")
		_free(tree, piece)
		return
	var player := Node3D.new()
	player.add_to_group(&"player")
	piece.add_child(player)
	player.global_position = kite.global_position + Vector3(0, 0, 30)
	kite.step(0.1)
	if kite.visual == null:
		fail("the Kite model is not built when the player is near")
	_check_scenery(kite, "Kite")
	var perch: Vector3 = kite.position
	for i: int in 10:
		kite.step(0.1)
	if kite.position != perch or kite.triggered:
		fail("the Kite moved before the drop-in trigger")
	if kite.get_node_or_null("DropInTrigger") == null:
		fail("the Kite has no DropInTrigger")
	else:
		var body := Node3D.new()
		body.add_to_group(&"player")
		kite._on_body_entered(body)
		body.free()
	if not kite.triggered:
		fail("the player entering the trigger does not start the lift-off")
	kite.step(kite.liftoff_climb_delay_s + 0.5)
	if kite.position.y <= perch.y:
		fail("the Kite does not rise")
	for i: int in 80:
		if kite.is_queued_for_deletion():
			break
		kite.step(0.1)
	if not kite.is_queued_for_deletion():
		fail("the Kite never frees itself")
	_free(tree, piece)


func _check_scenery(p: Node3D, label: String) -> void:
	for g: StringName in EnemyCounter.ENEMY_GROUPS:
		if p.is_in_group(g):
			fail("%s is in enemy group %s" % [label, g])
	_walk(p, label)
	var pool: AttackTokenPool = AttackTokenPool.get_for_node(p)
	if pool != null:
		if pool.has_token(p):
			fail("%s holds an attack token" % label)
		if pool.active_count(AttackTokenPool.AttackKind.MELEE) + pool.active_count(AttackTokenPool.AttackKind.RANGED) != 0:
			fail("%s uses an attack token" % label)
		if pool.get_parent() == p.get_tree().root:
			pool.get_parent().remove_child(pool)
			pool.free()


func _walk(n: Node, label: String) -> void:
	for c: Node in n.get_children():
		for g: StringName in c.get_groups():
			if not String(g).begins_with("_"):
				fail("%s: %s is in group %s" % [label, c.get_path(), g])
		if c.has_method(&"apply_damage") or c.has_method(&"take_damage") or c is Damageable:
			fail("%s: %s has hit points" % [label, c.get_path()])
		if c is CollisionObject3D and c.name != &"DropInTrigger":
			var co := c as CollisionObject3D
			if co.collision_layer != 0 or co.collision_mask != 0:
				fail("%s: %s can still collide (%d/%d)" % [label, c.get_path(), co.collision_layer, co.collision_mask])
		_walk(c, label)


func _free(tree: SceneTree, node: Node) -> void:
	tree.root.remove_child(node)
	node.free()
