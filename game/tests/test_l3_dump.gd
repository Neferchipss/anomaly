extends RefCounted
## #1126: the Dump, Level 3's smash room (D-006 proposal C section 3). Played through `level_3.tscn`:
## the room is empty until you come to its door, holds 25+ unmarked Breakables, runs a 60 s clock,
## and gives the Contraband `l3_dump` only for a clean sweep.

## #1511: the Bazaar / Plaza street left Level 3; this is its old assembly until #1510 puts it in Level 2.
const SCENE_PATH := "res://tests/fixtures/l3_street_assembly.tscn"
const BREAKABLE := preload("res://systems/breakable/breakable.gd")
## Level-space spots: far up the street, on the doorstep and well inside the room.
const AWAY := Vector3(0.0, 0.1, -195.0)
const DOORSTEP := Vector3(5.5, 0.1, -213.0)
const INSIDE := Vector3(9.5, 0.1, -213.0)

var _failed: Array[String] = []
var _levels_before: Dictionary = {}
var _contraband_before: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _load(tree: SceneTree) -> Node3D:
	_levels_before = Ledger._levels.duplicate(true)
	_contraband_before = BadIdeas._contraband.duplicate()
	Ledger.autosave = false
	BadIdeas.autosave = false
	Ledger._levels = {}
	BadIdeas._contraband.clear()
	var inst: Node3D = (load(SCENE_PATH) as PackedScene).instantiate() as Node3D
	tree.root.add_child(inst)
	tree.current_scene = inst
	await _frames(tree, 4)
	return inst


func _free(tree: SceneTree, node: Node) -> void:
	tree.root.remove_child(node)
	tree.current_scene = null
	node.queue_free()
	Ledger._levels = _levels_before
	BadIdeas._contraband = _contraband_before
	Ledger.autosave = true
	BadIdeas.autosave = true


func _frames(tree: SceneTree, count: int) -> void:
	for i: int in count:
		await tree.physics_frame


func _go(tree: SceneTree, scene: Node3D, spot: Vector3) -> void:
	var player := scene.get_node(^"Player") as CharacterBody3D
	player.velocity = Vector3.ZERO
	player.global_position = spot
	await _frames(tree, 6)


func _smash(tree: SceneTree, props: Array, leave: int = 0) -> void:
	for i: int in props.size() - leave:
		props[i].apply_damage(100.0, null)
	await _frames(tree, 3)


func _dump_breakables(dump: Node) -> Array:
	return dump.find_children("*", "StaticBody3D", true, false).filter(
			func(n: Node) -> bool: return n.get_script() == BREAKABLE)


func test_the_room_is_built_only_when_you_come_to_it() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load(tree)
	var dump: Node = scene.get_node_or_null(^"Dump")
	if dump == null:
		fail("level_3 has no Dump")
		_free(tree, scene)
		return
	if not _dump_breakables(dump).is_empty() or dump.is_room_visible():
		fail("the Dump should cost nothing while the player is away")
	await _go(tree, scene, DOORSTEP)
	var props: Array = _dump_breakables(dump)
	if props.size() < 25:
		fail("expected 25+ Breakables in the Dump, got %d" % props.size())
	for prop: Node in props:
		if prop.marked or prop.is_in_group(&"marked_prop"):
			fail("%s must not count toward Salvage" % prop.name)
		if not prop.kind in ["junk", "drum", "lamp"]:
			fail("%s is a %s: only junk, drum and lamp (no supply drops)" % [prop.name, prop.kind])
	if not dump.is_room_visible() or not dump.is_door_open():
		fail("the door should open and the room show on the doorstep")
	if dump.state != dump.State.IDLE:
		fail("the clock must not start outside the room")
	await _go(tree, scene, AWAY)
	if dump.is_room_visible() or dump.is_door_open():
		fail("walking away should shut the door and hide the room")
	_free(tree, scene)


func test_a_clean_sweep_gives_the_contraband_once() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load(tree)
	var dump: Node = scene.get_node_or_null(^"Dump")
	if dump == null:
		fail("level_3 has no Dump")
		_free(tree, scene)
		return
	var found: Array = []
	var listener := func(_level: StringName, kind: StringName, id: StringName) -> void:
		if kind == &"contraband":
			found.append(id)
	Events.ledger_item_found.connect(listener)
	var salvage_before: Array = (Ledger.get_level(&"level_3")["items"]["salvage"] as Array).duplicate()
	await _go(tree, scene, DOORSTEP)
	await _go(tree, scene, INSIDE)
	if dump.state != dump.State.RUNNING:
		fail("entering the room should start the clock")
	dump.step(30.0)
	await _smash(tree, _dump_breakables(dump), 1)
	if dump.contraband != null:
		fail("the Contraband appeared with a prop still standing")
	await _smash(tree, _dump_breakables(dump))
	if dump.state != dump.State.WON or dump.contraband == null:
		fail("breaking everything in time should show the Contraband")
	else:
		await _go(tree, scene, dump.contraband.global_position)
		await _go(tree, scene, AWAY)
		await _go(tree, scene, INSIDE)
	if found != [&"l3_dump"]:
		fail("expected l3_dump reported once, got %s" % str(found))
	if not (Ledger.get_level(&"level_3")["items"]["contraband"] as Array).has("l3_dump"):
		fail("the Ledger did not record l3_dump")
	if not BadIdeas.contraband_found().has("level_3:l3_dump"):
		fail("BadIdeas did not see l3_dump")
	if Ledger.get_level(&"level_3")["items"]["salvage"] != salvage_before:
		fail("smashing the Dump counted toward Salvage")
	Events.ledger_item_found.disconnect(listener)
	_free(tree, scene)


func test_running_out_of_time_resets_on_the_way_back_in() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load(tree)
	var dump: Node = scene.get_node_or_null(^"Dump")
	if dump == null:
		fail("level_3 has no Dump")
		_free(tree, scene)
		return
	await _go(tree, scene, INSIDE)
	var total: int = _dump_breakables(dump).size()
	await _smash(tree, _dump_breakables(dump), 3)
	dump.step(61.0)
	if dump.state != dump.State.FAILED or dump.clock_text() != "0":
		fail("at 60 s the run should fail with the clock on 0, got %s" % dump.clock_text())
	await _smash(tree, _dump_breakables(dump))
	if dump.contraband != null:
		fail("no Contraband after the clock ran out")
	await _go(tree, scene, AWAY)
	await _go(tree, scene, INSIDE)
	var props: Array = _dump_breakables(dump)
	var standing: int = props.filter(func(p: Node) -> bool: return not p.is_broken).size()
	if props.size() != total or standing != total:
		fail("re-entering should restore all %d props, got %d standing of %d" % [total, standing, props.size()])
	if dump.state != dump.State.RUNNING or dump.time_left < 59.0:
		fail("re-entering should restart the clock at 60 s, got %.1f" % dump.time_left)
	_free(tree, scene)
