extends RefCounted
## #1585: Bad Ideas must know which level is running in every level, not just the ones whose root
## declares a `level_id`. With no level set by hand, `BadIdeas.current_level()` reads the current
## scene: its `level_id`, else its root name (`Level3` -> `level_3`), same rule as `breakable.gd`.

const SCENES := {
	&"level_1": "res://levels/level1/level_1.tscn",
	&"level_2": "res://levels/level2/level_2.tscn",
	&"level_3": "res://levels/level3/level_3.tscn",
	&"level_4": "res://levels/level4/level_4.tscn",
	&"level_5": "res://levels/level5/level_5.tscn",
}

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _bi() -> Node:
	return _tree().root.get_node(^"BadIdeas")


func test_every_level_scene_reports_its_id() -> void:
	for id: StringName in Progress.LEVELS:
		if not SCENES.has(id):
			fail("no scene path known for %s; add it to this test" % id)
			continue
		var packed := load(SCENES[id]) as PackedScene
		if packed == null:
			fail("%s did not load" % SCENES[id])
			continue
		var level: Node = packed.instantiate()
		var got: StringName = await _current_level_with_scene(level)
		if got != id:
			fail("%s: BadIdeas.current_level() returned '%s'" % [id, got])


func test_plain_root_names() -> void:
	var level3 := Node3D.new()
	level3.name = "Level3"
	var got: StringName = await _current_level_with_scene(level3)
	if got != &"level_3":
		fail("a root named Level3 should read as level_3, got '%s'" % got)
	var menu := Node3D.new()
	menu.name = "MainMenu"
	got = await _current_level_with_scene(menu)
	if got != &"":
		fail("a root named MainMenu is no level, got '%s'" % got)
	var level9 := Node3D.new()
	level9.name = "Level9"
	got = await _current_level_with_scene(level9)
	if got != &"":
		fail("Level9 is not a level the game has, got '%s'" % got)


## Makes `scene` the current scene for one read of `BadIdeas.current_level()`, then puts everything back.
func _current_level_with_scene(scene: Node) -> StringName:
	var tree := _tree()
	# the runner may call the first test before the tree's root is live
	await tree.process_frame
	var bi: Node = _bi()
	var saved_level: StringName = bi.get(&"level_id")
	var saved_scene: Node = tree.current_scene
	bi.set(&"level_id", &"")
	tree.root.add_child(scene)
	tree.current_scene = scene
	var got: StringName = bi.call(&"current_level")
	tree.current_scene = saved_scene
	bi.set(&"level_id", saved_level)
	tree.root.remove_child(scene)
	scene.free()
	return got
