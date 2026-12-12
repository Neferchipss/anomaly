extends RefCounted
## Leaving a level leaves nothing behind (#1271): after dying and restarting the arena, after leaving
## with the pause menu and a hit-stop on (next level), and after going to the title, the game runs at
## speed 1.0, is not paused, the mouse suits the screen, and nodes, orphans and `Events` listeners are
## back where they were before the level loaded. One row per scene and exit is printed.

const HurtboxScript := preload("res://combat/hurtbox.gd")
const MAIN_MENU := "res://ui/menu/main_menu.tscn"
const SCENES: Array[String] = [
	"res://levels/level1/level_1.tscn",
	"res://levels/level2/level_2.tscn",
	"res://levels/level3/level_3.tscn",
	"res://levels/level4/level_4.tscn",
	"res://levels/level5/level_5.tscn",
	"res://levels/level5/l5_boss_heart.tscn", # the boss hall
]
const EXITS: Array[StringName] = [&"death_restart", &"next_level", &"title"]
const HITSTOP_S := 0.12
const ORPHAN_SLACK := 2
const NODE_SLACK := 0.05

var _failed: Array[String] = []
## Orphans before the scene's first load: every exit is held to it, so a one-node-per-visit leak shows.
var _scene_orphans: int = 0
var _table: PackedStringArray = PackedStringArray()


func fail(msg: String) -> void:
	_failed.append(msg)


func test_every_level_exit_leaves_nothing_behind() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	_table.clear()
	for path: String in SCENES:
		if not ResourceLoader.exists(path):
			fail("%s does not exist" % path)
			continue
		_scene_orphans = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
		# Warm-up: the first load fills caches (shaders, resources) that stay for the session.
		var warm: Node = (load(path) as PackedScene).instantiate()
		tree.root.add_child(warm)
		await _ticks(tree, 4)
		await _leave(tree, warm)
		for exit_kind: StringName in EXITS:
			await _run_exit(tree, path, exit_kind)
	print("--- level exit clean (scene / exit: before -> after) ---")
	print("\n".join(_table))


func _run_exit(tree: SceneTree, path: String, exit_kind: StringName) -> void:
	var label := "%s / %s" % [path.get_file().get_basename(), exit_kind]
	var before := _snapshot()
	var scene: Node = (load(path) as PackedScene).instantiate()
	tree.root.add_child(scene)
	await _ticks(tree, 4)
	var player := _first(scene, func(n: Node) -> bool: return n is Player)
	var death := _first(scene, func(n: Node) -> bool: return n is DeathScreen) as DeathScreen
	var pause := _first(scene, func(n: Node) -> bool: return n is PauseMenu) as PauseMenu
	if death != null:
		death.allow_scene_change = false
	if pause != null:
		pause.allow_scene_change = false

	match exit_kind:
		&"death_restart":
			if player != null:
				var health: Node = player.get_node_or_null("Health")
				if health != null:
					health.call(&"apply_damage", 100000.0, null)
					await _ticks(tree, 3)
					HurtboxScript.hit_stop(tree, HITSTOP_S, 0.05)
					Events.restart_requested.emit()
					await _ticks(tree, 3)
					if tree.paused:
						fail("%s: still paused after the arena restart" % label)
		&"next_level":
			HurtboxScript.hit_stop(tree, HITSTOP_S, 0.05)
			if pause != null:
				pause.set_paused(true)
		&"title":
			HurtboxScript.hit_stop(tree, HITSTOP_S, 0.05)
			if pause != null:
				pause.set_paused(true)
				pause.go_to_main_menu()
	await _leave(tree, scene)

	if exit_kind == &"title":
		var menu: Node = (load(MAIN_MENU) as PackedScene).instantiate()
		tree.root.add_child(menu)
		await _ticks(tree, 3)
		if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
			fail("%s: title menu with mouse mode %d, not visible" % [label, Input.mouse_mode])
		menu.free()
		await _ticks(tree, 3)
	elif exit_kind == &"next_level":
		# The next level loads straight after (headless cannot capture the mouse, so only the load is checked).
		var next: Node = (load(path) as PackedScene).instantiate()
		tree.root.add_child(next)
		await _ticks(tree, 3)
		await _leave(tree, next)

	var after := _snapshot()
	if after["orphans"] > before["orphans"]:
		print("ORPHANS grew in ", label)
		Node.print_orphan_nodes()
	if not is_equal_approx(after["time_scale"], 1.0):
		fail("%s: time scale %s after leaving" % [label, after["time_scale"]])
	if after["paused"]:
		fail("%s: tree still paused after leaving" % label)
	if after["orphans"] > before["orphans"] + ORPHAN_SLACK or after["orphans"] > _scene_orphans + ORPHAN_SLACK:
		fail("%s: orphan nodes %d -> %d" % [label, before["orphans"], after["orphans"]])
	if absf(float(after["nodes"] - before["nodes"])) > maxf(before["nodes"] * NODE_SLACK, 1.0):
		fail("%s: node count %d -> %d" % [label, before["nodes"], after["nodes"]])
	var gained: PackedStringArray = PackedStringArray()
	for sig: String in after["events"]:
		var was: int = int(before["events"].get(sig, 0))
		if int(after["events"][sig]) > was:
			gained.append("%s %d -> %d" % [sig, was, after["events"][sig]])
	if not gained.is_empty():
		fail("%s: Events listeners leaked: %s" % [label, ", ".join(gained)])
	_table.append("  %-34s nodes %5d -> %5d  orphans %3d -> %3d  listeners %4d -> %4d  time %.2f  paused %s" % [
		label, before["nodes"], after["nodes"], before["orphans"], after["orphans"],
		_sum(before["events"]), _sum(after["events"]), after["time_scale"], after["paused"]])


## Frees the scene the way a scene change does, then waits out any hit-stop timer (it runs in real time).
func _leave(tree: SceneTree, scene: Node) -> void:
	scene.queue_free()
	await _ticks(tree, 3)
	var waited_ms: int = 0
	while Engine.time_scale != 1.0 and waited_ms < 1000:
		await tree.create_timer(0.05, true, false, true).timeout
		waited_ms += 50
	await _ticks(tree, 3)


func _snapshot() -> Dictionary:
	var tree := Engine.get_main_loop() as SceneTree
	var events: Dictionary = {}
	for sig: Dictionary in (Events.get_script() as Script).get_script_signal_list():
		events[sig["name"]] = Events.get_signal_connection_list(sig["name"]).size()
	return {
		"time_scale": Engine.time_scale,
		"paused": tree.paused,
		"orphans": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"events": events,
	}


func _sum(events: Dictionary) -> int:
	var total: int = 0
	for sig: String in events:
		total += int(events[sig])
	return total


func _first(node: Node, test: Callable) -> Node:
	if test.call(node):
		return node
	for child: Node in node.get_children():
		var hit: Node = _first(child, test)
		if hit != null:
			return hit
	return null


func _ticks(tree: SceneTree, n: int) -> void:
	for i: int in n:
		await tree.process_frame
