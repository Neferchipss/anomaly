extends RefCounted
## #1356: inside a locked arena you cannot grapple out over the exit shutter. DESIGN.md -> Arena rules: exits are
## sealed by a `BlastShutter` and `GrapplePoint.enabled = false` until `Events.arena_cleared`. Checks:
##   (a) a hook with `sealed_by_arena` is dark after `arena_started`, lit after that arena's `arena_cleared`, not
##       lit by another arena's clear, and dark again when the arena starts again (death restart path);
##   (b) in each of the nine arenas, no enabled hook is within SEAL_RADIUS_M (horizontal) of the exit shutter/door (`ExitDoor`) while it is active;
##   (c) the boss hall has no sealed hook (DESIGN.md -> Final boss: hooks stay enabled all fight).

const LEVELS: Dictionary = {
	"level_1": "res://levels/level1/level_1.tscn",
	"level_2": "res://levels/level2/level_2.tscn",
	"level_3": "res://levels/level3/level_3.tscn",
	"level_4": "res://levels/level4/level_4.tscn",
	"level_5": "res://levels/level5/level_5.tscn",
	# The Bazaar and Plaza are in no level between #1511 and #1510: checked through the old street assembly.
	"street": "res://tests/fixtures/l3_street_assembly.tscn",
}
const BOSS_HALL := "res://levels/level5/l5_boss_heart.tscn"
const GRAPPLE_POINT := "res://levels/props/grapple_point.tscn"
const SEAL_RADIUS_M: float = 8.0
const NINE_ARENAS: int = 10 # Level 2 has three arenas since #1510

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_sealed_hook_follows_its_arena() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var hook: Node3D = (load(GRAPPLE_POINT) as PackedScene).instantiate() as Node3D
	hook.set("sealed_by_arena", &"arena_a")
	tree.root.add_child(hook)
	await _ticks(tree, 2)
	if hook.get("enabled"):
		fail("sealed hook is enabled at _ready")
	Events.arena_started.emit(&"arena_a")
	if hook.get("enabled"):
		fail("sealed hook is enabled after arena_started")
	Events.arena_cleared.emit(&"arena_b")
	if hook.get("enabled"):
		fail("another arena's arena_cleared enabled the hook")
	Events.arena_cleared.emit(&"arena_a")
	if not hook.get("enabled"):
		fail("sealed hook stays dark after its arena_cleared")
	Events.arena_started.emit(&"arena_a")
	if hook.get("enabled"):
		fail("sealed hook is not re-sealed when the arena starts again (restart)")
	hook.free()
	var free_hook: Node3D = (load(GRAPPLE_POINT) as PackedScene).instantiate() as Node3D
	tree.root.add_child(free_hook)
	await _ticks(tree, 2)
	Events.arena_started.emit(&"arena_a")
	if not free_hook.get("enabled"):
		fail("an unsealed hook (sealed_by_arena empty) was disabled by arena_started")
	free_hook.free()


func test_no_enabled_hook_near_exit_shutter_in_active_arena() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var checked: Dictionary = {}
	for level_key: String in LEVELS:
		var scene: Node3D = await _load_scene(tree, LEVELS[level_key])
		if scene == null:
			fail("%s: failed to load" % level_key)
			continue
		var arenas: Array[Node] = []
		_collect_arenas(scene, arenas)
		for a: Node in arenas:
			var shutters: Array[Node3D] = []
			_collect_shutters(a, shutters)
			if shutters.is_empty():
				continue
			checked[a.call(&"resolved_arena_id")] = true
			a.call(&"start_arena", null)
			await _ticks(tree, 4)
			for s: Node3D in shutters:
				for h: Node in tree.get_nodes_in_group(&"grapple_point"):
					if not scene.is_ancestor_of(h):
						continue
					var hp: Vector3 = (h as Node3D).global_position
					var d: float = Vector2(hp.x - s.global_position.x, hp.z - s.global_position.z).length()
					if d <= SEAL_RADIUS_M and h.get("enabled"):
						fail("%s/%s: hook %s is enabled %.1f m from shutter %s while the arena is active" % [
							level_key, a.name, scene.get_path_to(h), d, a.get_path_to(s)])
		_cleanup(tree, scene)
	if checked.size() != NINE_ARENAS:
		fail("expected %d arenas with an exit shutter, found %d" % [NINE_ARENAS, checked.size()])


func test_boss_hall_has_no_sealed_hook() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree, BOSS_HALL)
	if scene == null:
		fail("boss hall failed to load")
		return
	var count: int = 0
	for h: Node in tree.get_nodes_in_group(&"grapple_point"):
		if not scene.is_ancestor_of(h):
			continue
		count += 1
		if h.get("sealed_by_arena") != &"":
			fail("boss hall hook %s is sealed by '%s'" % [scene.get_path_to(h), h.get("sealed_by_arena")])
		if not h.get("enabled"):
			fail("boss hall hook %s is disabled" % scene.get_path_to(h))
	if count == 0:
		fail("boss hall has no grapple hooks")
	_cleanup(tree, scene)


func _collect_arenas(n: Node, out: Array[Node]) -> void:
	if n.has_method(&"start_arena") and n.has_method(&"resolved_arena_id"):
		out.append(n)
	for c: Node in n.get_children():
		_collect_arenas(c, out)


func _collect_shutters(n: Node, out: Array[Node3D]) -> void:
	if n is Node3D and n.name == &"ExitDoor" and n.has_method(&"is_locked"):
		out.append(n as Node3D)
	for c: Node in n.get_children():
		_collect_shutters(c, out)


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
