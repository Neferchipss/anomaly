extends RefCounted
## Dying, restarting and finishing a level in the REAL Level 1, 2 and 3 scenes (#717): no mocks.
## Saves go to temp files (`user://test717_*.cfg`), never the player's own `progress.cfg` / `skills.cfg`.

const HUD_SCRIPT := "res://ui/hud/hud.gd"
const PROGRESS_TEMP := "user://test717_progress.cfg"
const SKILLS_TEMP := "user://test717_skills.cfg"
const LEVELS: Array[Dictionary] = [
	{"id": &"level_1", "path": "res://levels/level1/level_1.tscn"},
	{"id": &"level_2", "path": "res://levels/level2/level_2.tscn"},
	{"id": &"level_3", "path": "res://levels/level3/level_3.tscn"},
]

var _failed: Array[String] = []
var _respawned: int = 0
var _paid_events: Array[StringName] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_level_1_flow() -> void:
	await _run_level(0)


func test_level_2_flow() -> void:
	await _run_level(1)


func test_level_3_flow() -> void:
	await _run_level(2)


func _run_level(index: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var level_id: StringName = LEVELS[index]["id"]
	var path: String = LEVELS[index]["path"]
	var label: String = String(level_id)

	# Temp saves: a fresh Progress and the Skills autoload both write to test files for this run.
	_remove(PROGRESS_TEMP)
	_remove(SKILLS_TEMP)
	var progress := Progress.new(PROGRESS_TEMP)
	var old_skills_path: String = Skills.save_path
	Skills.save_path = SKILLS_TEMP
	var paid_before: int = Skills.points_earned()
	_paid_events.clear()
	_respawned = 0
	Events.skill_point_awarded.connect(_on_paid)
	Events.player_respawned.connect(_on_respawned)

	var scene: Node = (load(path) as PackedScene).instantiate()
	tree.root.add_child(scene)
	await _ticks(tree, 6)

	# One HUD, one Player, one death screen, one clear card (arena sub-scenes must not add a second).
	var players: int = _count(scene, func(n: Node) -> bool: return n is Player)
	var huds: int = _count(scene, func(n: Node) -> bool: return _is_hud(n))
	if players != 1:
		fail("%s: expected 1 Player, found %d" % [label, players])
	if huds != 1:
		fail("%s: expected 1 HUD, found %d" % [label, huds])
	var death_screens: Array[Node] = tree.get_nodes_in_group(&"death_screen")
	if death_screens.size() != 1:
		fail("%s: expected 1 node in group death_screen, found %d" % [label, death_screens.size()])
	var clear_cards: int = _count(scene, func(n: Node) -> bool: return n is LevelClearScreen)
	if clear_cards != 1:
		fail("%s: expected 1 LevelClearScreen, found %d" % [label, clear_cards])

	var player := _first(scene, func(n: Node) -> bool: return n is Player) as Player
	var death := _first(scene, func(n: Node) -> bool: return n is DeathScreen) as DeathScreen
	var clear := _first(scene, func(n: Node) -> bool: return n is LevelClearScreen) as LevelClearScreen
	if player == null or death == null or clear == null:
		fail("%s: missing Player / DeathScreen / LevelClearScreen" % label)
		_finish(tree, scene, progress, old_skills_path)
		return
	clear.allow_scene_change = false
	death.allow_scene_change = false

	# Die: real damage through the player's health node, which emits Events.player_died.
	var health: Node = player.get_node("Health")
	health.call(&"apply_damage", 100000.0, null)
	await _ticks(tree, 3)
	if not death.is_open():
		fail("%s: death screen did not open on player_died" % label)
	if not tree.paused:
		fail("%s: tree not paused while the death screen is open" % label)
	if not bool(health.get(&"is_dead")):
		fail("%s: player is not dead after lethal damage" % label)

	# Restart.
	Events.restart_requested.emit()
	await _ticks(tree, 3)
	if _respawned != 1:
		fail("%s: expected 1 player_respawned after restart_requested, got %d" % [label, _respawned])
	if bool(health.get(&"is_dead")):
		fail("%s: player still dead after restart" % label)
	if tree.paused:
		fail("%s: tree still paused after restart" % label)
	if death.is_open():
		fail("%s: death screen still open after restart" % label)

	# Finish the level.
	Events.level_completed.emit(level_id, 42.0)
	await _ticks(tree, 3)
	if not clear.is_open():
		fail("%s: level-clear card did not open on level_completed" % label)
	if not tree.paused:
		fail("%s: tree not paused on the level-clear card" % label)
	if not progress.is_completed(level_id):
		fail("%s: Progress did not mark the level completed" % label)
	if not is_equal_approx(progress.best_time(level_id), 42.0):
		fail("%s: Progress best time is %s, expected 42" % [label, progress.best_time(level_id)])
	var expected: int = SkillTree.level_points(level_id)
	var level_pays: int = _paid_events.count(StringName("level:" + label))
	if level_pays != 1:
		fail("%s: Skills paid the level %d times, expected 1" % [label, level_pays])
	if Skills.points_earned() - paid_before < expected:
		fail("%s: Skills earned %d new points, expected at least %d" % [label, Skills.points_earned() - paid_before, expected])

	_finish(tree, scene, progress, old_skills_path)


func _finish(tree: SceneTree, scene: Node, progress: Progress, old_skills_path: String) -> void:
	if Events.player_respawned.is_connected(_on_respawned):
		Events.player_respawned.disconnect(_on_respawned)
	if Events.skill_point_awarded.is_connected(_on_paid):
		Events.skill_point_awarded.disconnect(_on_paid)
	if Events.level_completed.is_connected(progress._on_level_completed):
		Events.level_completed.disconnect(progress._on_level_completed)
	tree.paused = false
	if scene.get_parent() == tree.root:
		tree.root.remove_child(scene)
	scene.free()
	Skills.save_path = old_skills_path
	_remove(PROGRESS_TEMP)
	_remove(SKILLS_TEMP)


func _on_respawned() -> void:
	_respawned += 1


func _on_paid(source: StringName, _amount: int) -> void:
	_paid_events.append(source)


func _is_hud(n: Node) -> bool:
	var script := n.get_script() as Script
	return script != null and script.resource_path == HUD_SCRIPT


func _count(root: Node, pred: Callable) -> int:
	var total: int = 1 if pred.call(root) else 0
	for child: Node in root.get_children():
		total += _count(child, pred)
	return total


func _first(root: Node, pred: Callable) -> Node:
	if pred.call(root):
		return root
	for child: Node in root.get_children():
		var found: Node = _first(child, pred)
		if found != null:
			return found
	return null


func _remove(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


func _ticks(tree: SceneTree, count: int) -> void:
	for i: int in range(count):
		await tree.physics_frame
