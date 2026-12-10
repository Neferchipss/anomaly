extends RefCounted
## #630: Level 1 carries 12 marked Breakables (at most 3 inside arenas), 1 open padlocked Secret that report to
## the Ledger, 2 toys, and its arena cover crates break.

const LEVEL := "res://levels/level1/level_1.tscn"
const LEDGER := preload("res://autoload/ledger.gd")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_level1_has_12_marked_props_one_secret_and_breakable_cover() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var level: Node3D = await _load_level(tree)

	var marked: Array[Node] = _marked(level)
	if marked.size() != 12:
		fail("Level 1 has %d marked Breakables, expected 12" % marked.size())
	var ids: Dictionary = {}
	var in_arenas: int = 0
	for prop: Node3D in marked:
		ids[prop.name] = true
		var z: float = prop.global_position.z
		if (z <= -158.0 and z >= -187.0) or (z <= -399.0 and z >= -431.0):
			in_arenas += 1
	if ids.size() != marked.size():
		fail("marked prop ids repeat: %s" % [ids.keys()])
	if in_arenas > 3:
		fail("%d marked props inside arenas, at most 3 allowed" % in_arenas)

	var pockets: Array[Node] = level.find_children("*", "SecretPocket", true, false)
	if pockets.size() != 1:
		fail("expected 1 Secret, found %d" % pockets.size())
	var toys: Array[Node] = level.find_children("*", "StaticBody3D", true, false).filter(
			func(n: Node) -> bool: return n is ToyProp)
	if toys.size() < 2 or toys.size() > 3:
		fail("expected 2-3 toys, found %d" % toys.size())
	for toy: Node in toys:
		if toy.is_in_group(&"marked_prop"):
			fail("toy %s must not be marked" % toy.name)

	var cover: int = 0
	for n: Node in level.find_children("*", "StaticBody3D", true, false):
		if n is Breakable and (n as Breakable).kind == "cover_crate":
			cover += 1
			if (n as Breakable).arena_id == &"" or (n as Breakable).marked:
				fail("cover crate %s needs an arena_id and no mark" % n.name)
	if cover != 12:
		fail("expected 12 arena cover crates, found %d" % cover)

	_free(tree, level)


func test_breaking_the_props_and_opening_the_padlock_registers_with_the_ledger() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var level: Node3D = await _load_level(tree)
	var book: Node = LEDGER.new()
	book.set(&"autosave", false)
	book.set(&"save_path", "user://ledger_test_630.json")
	tree.root.add_child(book)
	book.call(&"reset")

	var pocket: Node3D = level.find_child("Pocket", true, false) as Node3D
	var lock: Node3D = level.find_child("Padlock", true, false) as Node3D
	pocket.set(&"ledger", book)
	if pocket.get(&"is_open"):
		fail("the Secret starts open")
	# a body hit does nothing, the amber weakpoint opens it
	lock.get_node("Body").call(&"hit", 10.0, null)
	if pocket.get(&"is_open"):
		fail("a body hit on the padlock opened the pocket")
	lock.get_node("Weakpoint").call(&"hit", 10.0, null)
	if not pocket.get(&"is_open"):
		fail("a weakpoint hit did not open the pocket")

	var player: CharacterBody3D = level.get_node("Player") as CharacterBody3D
	player.global_position = pocket.global_position + pocket.global_basis * Vector3(0, 0.05, -1.5)
	for i: int in 4:
		await tree.physics_frame

	for prop: Node in _marked(level):
		prop.set(&"ledger", book)
		prop.call(&"apply_damage", 100.0, null)
	await tree.process_frame

	var data: Dictionary = book.call(&"get_level", &"level_1")
	if data["salvage"] != 12:
		fail("Ledger Salvage %s, expected 12" % data["salvage"])
	if data["secrets"] != 1 or not data["marks"]["secret"]:
		fail("Ledger did not register the open Secret: %s" % data)

	_free(tree, level)
	book.queue_free()


func _marked(level: Node) -> Array[Node]:
	return level.find_children("*", "StaticBody3D", true, false).filter(
			func(n: Node) -> bool: return n is Breakable and n.is_in_group(&"marked_prop"))


func _load_level(tree: SceneTree) -> Node3D:
	var level: Node3D = (load(LEVEL) as PackedScene).instantiate()
	tree.root.add_child(level)
	for i: int in 3:
		await tree.physics_frame
	return level


func _free(tree: SceneTree, level: Node) -> void:
	tree.root.remove_child(level)
	level.free()
