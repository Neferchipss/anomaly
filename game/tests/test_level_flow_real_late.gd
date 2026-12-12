extends RefCounted
## Dying, restarting and finishing a level in the REAL Level 4 and Level 5 scenes (#1258), the Level 4/5
## counterpart of test_level_flow_real.gd (#717): no mocks. Arena-entry loadout restore is checked too.
## Saves go to temp files (`user://test1258_*.cfg`), never the player's own `progress.cfg` / `skills.cfg`.

const HUD_SCRIPT := "res://ui/hud/hud.gd"
const PROGRESS_TEMP := "user://test1258_progress.cfg"
const SKILLS_TEMP := "user://test1258_skills.cfg"
const LEVELS: Array[Dictionary] = [
	{"id": &"level_4", "path": "res://levels/level4/level_4.tscn"},
	{"id": &"level_5", "path": "res://levels/level5/level_5.tscn"},
]

var _failed: Array[String] = []
var _respawned: int = 0
var _paid_events: Array[StringName] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_level_4_flow() -> void:
	await _run_level(0)


func test_level_5_flow() -> void:
	await _run_level(1)


func _run_level(index: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var level_id: StringName = LEVELS[index]["id"]
	var label: String = String(level_id)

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

	var scene: Node = (load(LEVELS[index]["path"] as String) as PackedScene).instantiate()
	tree.root.add_child(scene)
	await _ticks(tree, 8)

	if _count(scene, func(n: Node) -> bool: return n is Player) != 1:
		fail("%s: expected exactly 1 Player" % label)
	if _count(scene, func(n: Node) -> bool: return _is_hud(n)) != 1:
		fail("%s: expected exactly 1 HUD" % label)
	var death_screens: Array[Node] = tree.get_nodes_in_group(&"death_screen")
	if death_screens.size() != 1:
		fail("%s: expected 1 death_screen node, found %d" % [label, death_screens.size()])

	var player := _first(scene, func(n: Node) -> bool: return n is Player) as Player
	var death := _first(scene, func(n: Node) -> bool: return n is DeathScreen) as DeathScreen
	var clear := _first(scene, func(n: Node) -> bool: return n is LevelClearScreen) as LevelClearScreen
	if player == null or death == null or clear == null:
		fail("%s: missing Player / DeathScreen / LevelClearScreen" % label)
		await _finish(tree, scene, progress, old_skills_path)
		return
	clear.allow_scene_change = false
	death.allow_scene_change = false
	var ending := _first(scene, func(n: Node) -> bool: return n is EndingScreen) as EndingScreen
	if ending != null:
		ending.allow_scene_change = false
	var is_last: bool = level_id == LevelClearScreen.ENDING_LEVEL
	if is_last and ending == null:
		fail("%s: the last level has no EndingScreen" % label)
	var health: Node = player.get_node("Health")

	# 1. Die for real, then restart.
	health.call(&"apply_damage", 100000.0, null)
	await _ticks(tree, 3)
	if not death.is_open():
		fail("%s: death screen did not open on player_died" % label)
	if not tree.paused:
		fail("%s: tree not paused while the death screen is open" % label)
	Events.restart_requested.emit()
	await _ticks(tree, 3)
	if tree.paused:
		fail("%s: tree still paused after restart" % label)
	if death.is_open():
		fail("%s: death screen still open after restart" % label)
	if bool(health.get(&"is_dead")):
		fail("%s: player still dead after restart" % label)

	# 2. Arena entry loadout, then die and restart.
	var arena := _first(scene, func(n: Node) -> bool: return n is Arena and (n as Arena).get_wave_count() > 0) as Arena
	if arena == null:
		fail("%s: no Arena with waves in the level" % label)
	else:
		var gun: Node = player.get_node("Camera/MultiF")
		var satchel: Node = player.get_node("Abilities/Satchel")
		var rage: Node = player.get_node("Rage")
		gun.call("restore_ammo", {&"pistol": Vector2i(9, -1), &"rifle": Vector2i(0, 40)})
		satchel.call("set_satchel_count", 2)
		rage.call("restore", 20.0)
		health.set("health", 70.0)
		_respawned = 0
		arena.start_arena(player)
		await _ticks(tree, 30)
		var old_enemies: Array[Node] = []
		for e: Node in arena.get_children():
			if e.is_in_group(&"enemies"):
				old_enemies.append(e)
		gun.call("restore_ammo", {&"pistol": Vector2i(1, -1), &"rifle": Vector2i(0, 3)})
		satchel.call("set_satchel_count", 0)
		rage.call("restore", 90.0)
		health.set("health", 5.0)
		health.call(&"apply_damage", 100000.0, null)
		await _ticks(tree, 3)
		if not death.is_open():
			fail("%s: death screen did not open on lethal damage in the arena" % label)
		Events.restart_requested.emit()
		await _ticks(tree, 5)
		if _respawned < 1:
			fail("%s: no player_respawned after the arena restart" % label)
		if bool(health.get(&"is_dead")):
			fail("%s: still dead after the arena restart" % label)
		if tree.paused:
			fail("%s: tree still paused after the arena restart" % label)
		if not is_equal_approx(float(health.get("health")), 70.0):
			fail("%s: health %s after restart, expected 70" % [label, health.get("health")])
		if gun.call("in_mag", &"pistol") != 9:
			fail("%s: pistol mag %s after restart, expected 9" % [label, gun.call("in_mag", &"pistol")])
		if gun.call("reserve", &"rifle") != 40:
			fail("%s: rifle reserve %s after restart, expected 40" % [label, gun.call("reserve", &"rifle")])
		if satchel.call("get_satchel_count") != 2:
			fail("%s: satchels %s after restart, expected 2" % [label, satchel.call("get_satchel_count")])
		if not is_equal_approx(float(rage.get("meter")), 20.0):
			fail("%s: Rage %s after restart, expected 20" % [label, rage.get("meter")])
		if arena.get_current_wave() != 1:
			fail("%s: arena on wave %d after restart, expected 1" % [label, arena.get_current_wave()])
		for e: Node in old_enemies:
			if is_instance_valid(e) and not e.is_queued_for_deletion():
				fail("%s: arena enemy %s survived the restart" % [label, e.name])

	# 3. Finish the level, twice.
	Events.level_completed.emit(level_id, 42.0)
	Events.level_completed.emit(level_id, 42.0)
	await _ticks(tree, 3)
	if is_last:
		if clear.is_open():
			fail("%s: the last level opened a level-clear card instead of the ending" % label)
		if ending != null and not ending.is_open():
			fail("%s: the ending screen did not open" % label)
	elif not clear.is_open():
		fail("%s: level-clear card did not open" % label)
	if not progress.is_completed(level_id):
		fail("%s: Progress did not mark the level completed" % label)
	var level_pays: int = _paid_events.count(StringName("level:" + label))
	var expected: int = SkillTree.level_points(level_id)
	var want_pays: int = 1 if expected > 0 else 0
	if level_pays != want_pays:
		fail("%s: Skills paid the level %d times, expected %d" % [label, level_pays, want_pays])
	if Skills.points_earned() - paid_before < expected:
		fail("%s: earned %d points, expected at least %d" % [label, Skills.points_earned() - paid_before, expected])

	await _finish(tree, scene, progress, old_skills_path)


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
	scene.queue_free()
	await _ticks(tree, 3)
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
