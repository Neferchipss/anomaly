extends RefCounted
## #1774: the filler walls that close the joins between arenas wear the painted wall material of the arena
## beside them, never a plain colour.

## level -> [node holding the join walls, how many (with the EXTRA ones)]
const LEVELS := {
	"res://levels/level1/level_1.tscn": ["Joins", 19],
	"res://levels/level2/level_2.tscn": ["Joins", 4],
	"res://levels/level3/level_3.tscn": ["Seams", 3],
}
## Filler walls around a doorway that live outside that node (#1514's gate).
const EXTRA := {
	"res://levels/level1/level_1.tscn": ["LoopBack/GateFillWest", "LoopBack/GateFillEast", "LoopBack/GateFillTop"],
}

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_no_join_wall_is_a_plain_colour() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for path: String in LEVELS:
		var level: Node = (load(path) as PackedScene).instantiate()
		tree.root.add_child(level)
		await tree.process_frame
		await tree.process_frame
		var walls: Array = level.get_node(NodePath(String(LEVELS[path][0]))).find_children("*", "CSGBox3D", true, false)
		for extra: String in EXTRA.get(path, []):
			walls.append(level.get_node(NodePath(extra)))
		if walls.size() != int(LEVELS[path][1]):
			fail("%s: %d join walls, wanted %d" % [path, walls.size(), LEVELS[path][1]])
		for wall: CSGBox3D in walls:
			var m := wall.material as ShaderMaterial
			if m == null:
				fail("%s %s: plain or no material" % [path, wall.name])
				continue
			var strength: Variant = m.get_shader_parameter("detail_strength")
			if strength == null or float(strength) <= 0.0:
				fail("%s %s: material %s has no painted detail" % [path, wall.name, m.shader.resource_path])
		level.queue_free()
		await tree.process_frame
