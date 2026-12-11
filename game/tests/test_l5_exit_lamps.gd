extends RefCounted
## #1187: the Furnace Foundry and the Spine Catwalk each have an ExitLamps trail that is dark
## while the arena is locked, switches on at Events.arena_cleared, is warm-white #fff4e0 and
## never a reserved colour, and walks from the arena to the exit (lamps get closer to it).

const ARENA_ID := &"l5_a1_furnace_foundry"
const WARM := Color("#fff4e0")
## name -> [scene path, exit node path, max distance of the last lamp to the exit]
const CASES: Dictionary = {
	"foundry": ["res://levels/level5/l5_a1_furnace_foundry.tscn", "Arena/Doors/ExitDoor", 3.0],
	"catwalk": ["res://levels/level5/l5_c5b_spine_catwalk.tscn", "End", 9.0],
}

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _near(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) < 0.02 and absf(a.g - b.g) < 0.02 and absf(a.b - b.b) < 0.02


## Reserved gameplay colours (amber, cyan, red, acid green) are saturated; warm-white and
## the neutral dark housing are not.
func _reserved(c: Color) -> bool:
	return c.s > 0.3 and c.v > 0.3


func test_exit_lamps_dark_then_lit_on_clear() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for key: String in CASES.keys():
		var info: Array = CASES[key]
		var scene: Node3D = (load(info[0] as String) as PackedScene).instantiate() as Node3D
		tree.root.add_child(scene)
		await tree.process_frame
		var trail: L5ExitLamps = scene.get_node_or_null("ExitLamps") as L5ExitLamps
		if trail == null:
			fail("%s: no ExitLamps" % key)
			_free(tree, scene)
			continue
		if not trail.arena_ids.has(ARENA_ID):
			fail("%s: arena_ids is %s" % [key, trail.arena_ids])
		var lamps: Array[MeshInstance3D] = trail.lamps()
		if lamps.size() < 6:
			fail("%s: %d lamps, need at least 6" % [key, lamps.size()])
		for c: Node in trail.get_children():
			if c is Light3D:
				fail("%s: %s is a real light (room is over the light limit)" % [key, c.name])
		for l: MeshInstance3D in lamps:
			if trail.is_lamp_lit(l):
				fail("%s: %s lit before the clear" % [key, l.name])
		Events.arena_cleared.emit(&"some_other_arena")
		if trail.lit:
			fail("%s: lit by another arena's clear" % key)
		Events.arena_cleared.emit(ARENA_ID)
		if not trail.lit:
			fail("%s: not lit after the clear" % key)
		for i: int in range(40):
			await tree.create_timer(0.25).timeout
			if trail.is_lamp_lit(lamps[lamps.size() - 1]):
				break
		await tree.create_timer(0.8).timeout
		for l: MeshInstance3D in lamps:
			if not trail.is_lamp_lit(l):
				fail("%s: %s not lit after the clear" % [key, l.name])
			var mat := l.material_override as StandardMaterial3D
			if mat == null:
				fail("%s: %s has no material" % [key, l.name])
				continue
			if not _near(mat.emission, WARM):
				fail("%s: %s emission %s is not #fff4e0" % [key, l.name, mat.emission])
			if not _near(mat.albedo_color, WARM):
				fail("%s: %s lit colour %s is not #fff4e0" % [key, l.name, mat.albedo_color])
			if _reserved(mat.emission) or _reserved(mat.albedo_color):
				fail("%s: %s is a reserved colour" % [key, l.name])
		# The lit path reaches the exit: lamps step closer, the last one stands at it.
		var exit_node := scene.get_node_or_null(info[1] as String) as Node3D
		if exit_node == null:
			fail("%s: no exit node %s" % [key, info[1]])
		elif lamps.size() > 0:
			var prev: float = INF
			for l: MeshInstance3D in lamps:
				var d: float = _flat(l.global_position - exit_node.global_position)
				if d > prev + 3.5:
					fail("%s: %s is further from the exit (%.1f) than the lamp before" % [key, l.name, d])
				prev = d
			var last: float = _flat(lamps[lamps.size() - 1].global_position - exit_node.global_position)
			if last > float(info[2]):
				fail("%s: last lamp is %.1f m from the exit, max %.1f" % [key, last, float(info[2])])
			var first: float = _flat(lamps[0].global_position - exit_node.global_position)
			if first < 15.0:
				fail("%s: first lamp only %.1f m from the exit, the trail is too short" % [key, first])
		_free(tree, scene)


func _flat(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()


func _free(tree: SceneTree, n: Node) -> void:
	if n.get_parent() == tree.root:
		tree.root.remove_child(n)
	n.free()
