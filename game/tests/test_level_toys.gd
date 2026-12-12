extends RefCounted
## #1125: Levels 2, 3 and 5 each hold 2-3 unmarked toys (like Level 1's sign and jackal shell). A toy is a
## ToyProp, never a Breakable, pays nothing, falls flat on a hit, stands again within 3 s, and sits well
## away from every SpawnChute.

const LEVELS: Dictionary = {
	"level_2": "res://levels/level2/level_2.tscn",
	"level_3": "res://levels/level3/level_3.tscn",
	"level_5": "res://levels/level5/level_5.tscn",
}
const LEDGER := preload("res://autoload/ledger.gd")
const MIN_CHUTE_M := 20.0

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _load(tree: SceneTree, path: String) -> Node3D:
	var inst: Node3D = (load(path) as PackedScene).instantiate() as Node3D
	tree.root.add_child(inst)
	tree.current_scene = inst
	for i: int in 4:
		await tree.physics_frame
	return inst


func _free(tree: SceneTree, node: Node) -> void:
	tree.root.remove_child(node)
	tree.current_scene = null
	node.queue_free()


func _toys(level: Node) -> Array[Node]:
	return level.find_children("*", "StaticBody3D", true, false).filter(
			func(n: Node) -> bool: return n is ToyProp)


func test_each_level_has_two_or_three_unmarked_toys_away_from_chutes() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for level_id: String in LEVELS:
		var level: Node3D = await _load(tree, LEVELS[level_id])
		var toys: Array[Node] = _toys(level)
		if toys.size() < 2 or toys.size() > 3:
			fail("%s: expected 2-3 toys, found %d" % [level_id, toys.size()])
		var chutes: Array[Node] = level.find_children("*", "Marker3D", true, false).filter(
				func(n: Node) -> bool: return n is SpawnChute)
		if chutes.is_empty():
			fail("%s: found no SpawnChute to measure against" % level_id)
		for toy: Node in toys:
			if toy is Breakable or toy.is_in_group(&"marked_prop"):
				fail("%s: toy %s must not be a Breakable or marked" % [level_id, toy.name])
			if toy.get_node_or_null(^"Visual") == null:
				fail("%s: toy %s has no Visual" % [level_id, toy.name])
			var pos: Vector3 = (toy as Node3D).global_position
			var query := PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 1.0, pos + Vector3.DOWN * 1.0)
			if (level.get_world_3d().direct_space_state.intersect_ray(query)).is_empty():
				fail("%s: toy %s has no floor within 1 m below it (%s)" % [level_id, toy.name, pos])
			for chute: Node in chutes:
				var d: float = pos.distance_to((chute as Node3D).global_position)
				if d < MIN_CHUTE_M:
					fail("%s: toy %s is %.1f m from chute %s" % [level_id, toy.name, d, chute.get_path()])
		_free(tree, level)


func test_a_toy_falls_when_shot_pays_nothing_and_stands_again() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for level_id: String in LEVELS:
		var level: Node3D = await _load(tree, LEVELS[level_id])
		var book: Node = LEDGER.new()
		book.set(&"autosave", false)
		book.set(&"save_path", "user://ledger_test_1125.json")
		tree.root.add_child(book)
		book.call(&"reset")
		var before: Dictionary = book.call(&"get_level", StringName(level_id))
		for toy: Node in _toys(level):
			var visual := toy.get_node(^"Visual") as Node3D
			if toy.call(&"apply_damage", 10.0, null) <= 0.0:
				fail("%s: toy %s ignored a hit" % [level_id, toy.name])
			await tree.create_timer(0.5).timeout
			if not toy.is_down or visual.rotation.x > -1.0:
				fail("%s: toy %s is not flat 0.5 s after a hit (rot %.2f)" % [level_id, toy.name, visual.rotation.x])
			await tree.create_timer(2.6).timeout
			if toy.is_down or absf(visual.rotation.x) > 0.01:
				fail("%s: toy %s is not standing 3.1 s after a hit" % [level_id, toy.name])
		var after: Dictionary = book.call(&"get_level", StringName(level_id))
		if after != before:
			fail("%s: shooting toys changed the Ledger: %s -> %s" % [level_id, before, after])
		_free(tree, level)
		book.queue_free()
