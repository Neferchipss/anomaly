extends RefCounted
## #720: no arena in Levels 1 to 3 can be skipped. For each level: the exit's `required_arena_ids` names every Arena in
## the level (so the gate cannot open early), the player standing in the exit before any arena started does not fire
## `Events.level_completed`, and every arena's doors lock (a collidable slab) when the fight starts.

const LEVELS: Dictionary = {
	"level_1": "res://levels/level1/level_1.tscn",
	"level_2": "res://levels/level2/level_2.tscn",
	"level_3": "res://levels/level3/level_3.tscn",
}

var _failed: Array[String] = []
var _completed: Array = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_exit_stays_shut_until_arenas_cleared() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for level_key: String in LEVELS:
		var scene: Node3D = await _load_scene(tree, LEVELS[level_key])
		if scene == null:
			fail("%s: failed to load" % level_key)
			continue
		var arenas: Array[Node] = []
		_collect_arenas(scene, arenas)
		var exit: LevelExit = _find_exit(scene)
		if exit == null:
			fail("%s: no LevelExit" % level_key)
			_cleanup(tree, scene)
			continue
		if arenas.size() < 2:
			fail("%s: expected at least 2 arenas, found %d" % [level_key, arenas.size()])
		var ids: Array[String] = []
		for a: Node in arenas:
			var id: StringName = a.call(&"resolved_arena_id")
			ids.append(String(id))
			if not exit.required_arena_ids.has(id):
				fail("%s: arena '%s' is not in LevelExit.required_arena_ids" % [level_key, id])
		for req: StringName in exit.required_arena_ids:
			if not ids.has(String(req)):
				fail("%s: required id '%s' matches no Arena (exit could never open)" % [level_key, req])
		if exit.is_open():
			fail("%s: exit reports open before any arena cleared" % level_key)
		# Teleport the player into the exit before any arena has started.
		_completed.clear()
		var cb := func(level_id: StringName, time_sec: float) -> void: _completed.append([level_id, time_sec])
		Events.level_completed.connect(cb)
		var player: CharacterBody3D = scene.get_node("Player") as CharacterBody3D
		player.global_position = exit.global_position
		player.velocity = Vector3.ZERO
		await _ticks(tree, 12)
		if not _completed.is_empty():
			fail("%s: level_completed fired with no arena cleared" % level_key)
		# Clearing only some arenas must not open it either.
		if exit.required_arena_ids.size() > 1:
			Events.arena_cleared.emit(exit.required_arena_ids[0])
			await _ticks(tree, 6)
			if not _completed.is_empty():
				fail("%s: level_completed fired with only one arena cleared" % level_key)
		Events.level_completed.disconnect(cb)
		print("test_level_no_skip: %s checked %d arenas (%s)" % [level_key, arenas.size(), ", ".join(ids)])
		_cleanup(tree, scene)


func test_every_arena_has_doors_that_lock_with_a_collider() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for level_key: String in LEVELS:
		var scene: Node3D = await _load_scene(tree, LEVELS[level_key])
		if scene == null:
			fail("%s: failed to load" % level_key)
			continue
		var arenas: Array[Node] = []
		_collect_arenas(scene, arenas)
		for a: Node in arenas:
			var doors: Array[Node] = []
			_collect_doors(a, doors)
			if doors.is_empty():
				fail("%s/%s: arena has no doors" % [level_key, a.name])
				continue
			for d: Node in doors:
				var slab: Node = d.get_node_or_null("Slab")
				var has_shape: bool = false
				if slab != null:
					for c: Node in slab.get_children():
						if c is CollisionShape3D and not (c as CollisionShape3D).disabled:
							has_shape = true
					if (slab as CollisionObject3D).collision_layer == 0:
						fail("%s/%s: door %s slab is on no collision layer" % [level_key, a.name, d.name])
				if not has_shape:
					fail("%s/%s: door %s has no enabled slab collider" % [level_key, a.name, d.name])
			# Start the fight: doors that guard the arena must lock.
			a.call(&"start_arena", null)
			await _ticks(tree, 40)
			var any_locked: bool = false
			for d: Node in doors:
				if d.call(&"is_locked"):
					any_locked = true
			if not any_locked:
				fail("%s/%s: no door locked when the arena started" % [level_key, a.name])
		_cleanup(tree, scene)


func _collect_arenas(n: Node, out: Array[Node]) -> void:
	if n.has_method(&"start_arena") and n.has_method(&"resolved_arena_id"):
		out.append(n)
	for c: Node in n.get_children():
		_collect_arenas(c, out)


func _collect_doors(n: Node, out: Array[Node]) -> void:
	if n.has_method(&"is_locked") and n.has_method(&"lock") and n.has_method(&"unlock"):
		out.append(n)
	for c: Node in n.get_children():
		_collect_doors(c, out)


func _find_exit(n: Node) -> LevelExit:
	if n is LevelExit:
		return n as LevelExit
	for c: Node in n.get_children():
		var r: LevelExit = _find_exit(c)
		if r != null:
			return r
	return null


func _load_scene(tree: SceneTree, path: String) -> Node3D:
	var packed: PackedScene = load(path) as PackedScene
	if packed == null:
		return null
	var inst: Node3D = packed.instantiate() as Node3D
	tree.root.add_child(inst)
	await _ticks(tree, 4)
	return inst


func _cleanup(tree: SceneTree, node: Node) -> void:
	if node.get_parent() == tree.root:
		tree.root.remove_child(node)
	node.free()


func _ticks(tree: SceneTree, count: int) -> void:
	for i: int in range(count):
		await tree.physics_frame
