extends RefCounted
## Headless test for #1123: weakpoint kills and damage windows restock empty rim stations.

const SCENE_PATH := "res://levels/level5/l5_boss_heart.tscn"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _empty(st: SupplyStation) -> void:
	var p: Node3D = st.get_pickup()
	if p != null:
		p.emit_signal(&"collected", 1.0)
		p.queue_free()


func test_weakpoint_and_window_restock() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var stage: BossHeartStage = (load(SCENE_PATH) as PackedScene).instantiate() as BossHeartStage
	tree.root.add_child(stage)
	for _i: int in range(4):
		await tree.physics_frame
	var normal: Array[SupplyStation] = []
	for s: SupplyStation in stage.get_supply_stations():
		if not s.always_on:
			normal.append(s)
	var satchel: SupplyStation = stage.get_satchel_station()
	if normal.size() < 3 or satchel == null:
		fail("need 3+ normal stations and a satchel station")
		_cleanup(tree, stage)
		return
	# Outside an active fight nothing changes.
	_empty(normal[0])
	await tree.physics_frame
	await tree.physics_frame
	Events.boss_weakpoint_destroyed.emit(&"joint_0", 3)
	if normal[0].has_pickup():
		fail("restocked outside a fight")
	stage.begin_fight(stage.get_node("Player"))
	_empty(normal[1])
	await tree.physics_frame
	await tree.physics_frame
	var full: Node3D = normal[2].get_pickup()
	_empty(satchel)
	await tree.physics_frame
	await tree.physics_frame
	Events.boss_weakpoint_destroyed.emit(&"joint_0", 3)
	if not normal[0].has_pickup() or not normal[1].has_pickup():
		fail("emptied stations were not restocked")
	if normal[2].get_pickup() != full:
		fail("a full station changed its pickup")
	if satchel.has_pickup():
		fail("the satchel station must be untouched")
	# boss_window restocks the same way.
	_empty(normal[0])
	await tree.physics_frame
	await tree.physics_frame
	Events.boss_window.emit(4.0)
	if not normal[0].has_pickup():
		fail("boss_window did not restock")
	_cleanup(tree, stage)


## #1545: a taken satchel must not pile up. After collecting it and waiting past the 20 s pickup
## respawn, the always-on pedestal holds exactly one pickup under its slot.
func test_satchel_station_never_stacks() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var stage: BossHeartStage = (load(SCENE_PATH) as PackedScene).instantiate() as BossHeartStage
	tree.root.add_child(stage)
	for _i: int in range(4):
		await tree.physics_frame
	var st: SupplyStation = stage.get_satchel_station()
	if st == null:
		fail("no satchel station")
		_cleanup(tree, stage)
		return
	var slot: Node = st.get_node("Slot")
	var first: Node3D = st.get_pickup()
	first.emit_signal(&"collected", 1.0)
	# What a real pickup does when taken: hide (and, if it self-respawns, come back on its own).
	first.call(&"_hide_for_respawn", 1.0) if first.call(&"respawn_delay_s") > 0.0 else first.queue_free()
	await tree.create_timer(st.respawn_s + 21.0).timeout
	var count: int = 0
	for c: Node in slot.get_children():
		if c is Pickup and not c.is_queued_for_deletion():
			count += 1
	if count != 1:
		fail("satchel pedestal holds %d pickups, want exactly 1" % count)
	_cleanup(tree, stage)


func test_pedestal_does_not_restock_while_paused() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var stage: BossHeartStage = (load(SCENE_PATH) as PackedScene).instantiate() as BossHeartStage
	tree.root.add_child(stage)
	for _i: int in range(4):
		await tree.physics_frame
	var st: SupplyStation = stage.get_satchel_station()
	if st == null:
		fail("no satchel station")
		_cleanup(tree, stage)
		return
	st.respawn_s = 1.0
	_empty(st)
	tree.paused = true
	await tree.create_timer(2.0, true, false, true).timeout
	var restocked: bool = st.has_pickup()
	tree.paused = false
	if restocked:
		fail("pedestal restocked while paused")
	_cleanup(tree, stage)


func _cleanup(tree: SceneTree, node: Node) -> void:
	if node.get_parent() == tree.root:
		tree.root.remove_child(node)
	node.free()
