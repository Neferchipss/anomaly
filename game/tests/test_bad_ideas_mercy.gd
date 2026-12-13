extends RefCounted
## Mercy Bad Ideas (#1070): Hot Volley, Spare Parts, and the Borrowed Time rule (no points, Marks, badges).
## Uses the real `BadIdeas` autoload (the weapon, satchel, Skills and Ledger ask it), restored after each test.

const SkillsScript := preload("res://autoload/skills.gd")
const LedgerScript := preload("res://autoload/ledger.gd")
const ClawScene := preload("res://enemies/jackal_claw/jackal_claw.tscn")
const PouncerScene := preload("res://enemies/jackal_pouncer/jackal_pouncer.tscn")
const BruteScene := preload("res://enemies/brute/brute.tscn")
const PlayerScene := preload("res://player/player.tscn")
const PROGRESS := "user://test_bad_ideas_mercy_progress.cfg"
const SKILLS := "user://test_bad_ideas_mercy_skills.cfg"
const LEDGER := "user://test_bad_ideas_mercy_ledger.json"
const L1 := &"level_1"
const L2 := &"level_2"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _bi() -> Node:
	return _tree().root.get_node(^"BadIdeas")


## Puts the real BadIdeas on a clean slate: L1 finished, L2 not, nothing found, nothing saved.
func _begin(level: StringName) -> void:
	var bi: Node = _bi()
	bi.set("autosave", false)
	bi.call("reset")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PROGRESS))
	var progress := Progress.new(PROGRESS)
	Events.level_completed.emit(L1, 12.0)
	bi.set("progress", progress)
	bi.call("set_level", level)


func _end() -> void:
	var bi: Node = _bi()
	bi.call("reset")
	bi.set("progress", null)
	bi.set("level_id", &"")
	bi.set("autosave", true)
	bi.call("set_level", &"")


func _find(n: int) -> void:
	for i: int in n:
		_bi().call("on_contraband", L1, StringName("c%d" % i))


func _ticks(n: int) -> void:
	for i: int in n:
		await _tree().physics_frame


func test_locked_until_second_and_third_contraband() -> void:
	_begin(L1)
	var bi: Node = _bi()
	_find(1)
	if bi.call("unlocked", &"hot_volley") or bi.call("unlocked", &"spare_parts"):
		fail("Mercy ideas unlocked before the 2nd Contraband")
	if bi.call("set_active", &"hot_volley", true):
		fail("locked Hot Volley could be switched on")
	_find(2)
	if not bi.call("unlocked", &"hot_volley") or bi.call("unlocked", &"spare_parts"):
		fail("2nd Contraband should unlock hot_volley, not yet spare_parts")
	_find(3)
	if not bi.call("unlocked", &"spare_parts"):
		fail("3rd Contraband should unlock spare_parts")
	var ids: Array = bi.get("IDS")
	if ids.slice(0, 5) != [&"ink_only", &"red_ink", &"pinata_dead", &"hot_volley", &"spare_parts"]:
		fail("IDS order wrong: %s" % [ids])
	if bi.call("class_of", &"red_ink") != &"looks" or bi.call("class_of", &"hot_volley") != &"mercy" \
			or bi.call("class_of", &"spare_parts") != &"mercy":
		fail("class_of wrong")
	_end()


func test_borrowed_time_only_for_active_mercy_on_a_finished_level() -> void:
	_begin(L1)
	var bi: Node = _bi()
	_find(5)
	bi.call("set_active", &"ink_only", true)
	bi.call("set_active", &"red_ink", true)
	if bi.call("borrowed_time"):
		fail("Looks ideas alone must not make Borrowed Time")
	bi.call("set_active", &"spare_parts", true)
	if not bi.call("borrowed_time"):
		fail("Spare Parts on a finished level should be Borrowed Time")
	bi.call("set_level", L2)
	if bi.call("borrowed_time") or bi.call("applies", &"spare_parts"):
		fail("Mercy must not apply on an unfinished level")
	bi.call("set_level", L1)
	bi.call("set_active", &"spare_parts", false)
	if bi.call("borrowed_time"):
		fail("Borrowed Time still on after switching Mercy off")
	_end()


func test_borrowed_time_pays_no_points_and_completes_no_marks() -> void:
	await _ticks(2)  # the autoloads run _ready (load_state) on the first frame
	_begin(L1)
	var bi: Node = _bi()
	_find(4)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SKILLS))
	var skills: Node = SkillsScript.new()
	skills.set("save_path", SKILLS)
	_tree().root.add_child(skills)
	var ledger: Node = LedgerScript.new()
	ledger.set("save_path", LEDGER)
	ledger.set("autosave", false)
	_tree().root.add_child(ledger)
	await _ticks(2)
	var marks: Array[StringName] = []
	var on_mark := func(_l: StringName, m: StringName) -> void: marks.append(m)
	Events.ledger_mark_completed.connect(on_mark)

	bi.call("set_active", &"hot_volley", true)
	var before: int = skills.call("points_earned")
	if skills.call("award", &"test_source", 1):
		fail("award paid during Borrowed Time")
	if skills.call("points_earned") != before:
		fail("points changed during Borrowed Time")
	ledger.call("report_secret", L1, &"s1", false)
	if not marks.is_empty() or (ledger.call("get_level", L1)["marks"] as Dictionary).get("secret", false):
		fail("Mark completed during Borrowed Time: %s" % [marks])

	bi.call("set_active", &"hot_volley", false)
	if not skills.call("award", &"test_source", 1):
		fail("the same award did not pay after Mercy was switched off")
	if skills.call("points_earned") != before + 1:
		fail("points did not rise after Mercy was switched off")

	Events.ledger_mark_completed.disconnect(on_mark)
	_tree().root.remove_child(skills)
	skills.free()
	_tree().root.remove_child(ledger)
	ledger.free()
	_end()


func test_mercy_finds_do_not_steal_the_mark_from_a_later_honest_run() -> void:
	await _ticks(2)  # the autoloads run _ready (load_state) on the first frame
	_begin(L1)
	var bi: Node = _bi()
	_find(4)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SKILLS))
	var skills: Node = SkillsScript.new()
	skills.set("save_path", SKILLS)
	_tree().root.add_child(skills)
	var ledger: Node = LedgerScript.new()
	ledger.set("save_path", LEDGER)
	ledger.set("autosave", false)
	_tree().root.add_child(ledger)
	await _ticks(2)
	var marks: Array[StringName] = []
	var firsts: Array[StringName] = []
	var on_mark := func(_l: StringName, m: StringName) -> void: marks.append(m)
	var on_first := func(_l: StringName, m: StringName) -> void: firsts.append(m)
	Events.ledger_mark_completed.connect(on_mark)
	Events.ledger_first_mark.connect(on_first)

	for mercy: bool in [true, false]:
		bi.call("set_active", &"hot_volley", mercy)
		for i: int in 11:
			ledger.call("report_salvage", L1, StringName("s%d" % i))
		for i: int in 3:
			ledger.call("report_remnant", L1, StringName("r%d" % i))
		ledger.call("report_secret", L1, &"sec", false)
		if mercy and (not marks.is_empty() or not firsts.is_empty()):
			fail("a Mark fired during Borrowed Time: %s" % [marks])
	if marks.size() != 3:
		fail("expected 3 Marks after the honest run, got %s" % [marks])
	if firsts.size() != 1:
		fail("the first-Mark event should fire once, got %s" % [firsts])
	if skills.call("award", &"fun:level_1", 1):
		fail("Skills should already have paid fun:level_1 for the honest run's first Mark")

	Events.ledger_mark_completed.disconnect(on_mark)
	Events.ledger_first_mark.disconnect(on_first)
	_tree().root.remove_child(skills)
	skills.free()
	_tree().root.remove_child(ledger)
	ledger.free()
	_end()


func test_hot_volley_one_pellet_kills_claw_and_pouncer_not_brute() -> void:
	_begin(L1)
	var bi: Node = _bi()
	_find(4)
	var world := Node3D.new()
	var player: Node3D = PlayerScene.instantiate()
	world.add_child(player)
	_tree().root.add_child(world)
	var gun: Node = player.find_children("MultiF", "", true, false)[0]
	var enemies: Array[Node3D] = []
	for scene: PackedScene in [ClawScene, PouncerScene, BruteScene]:
		var e: Node3D = scene.instantiate()
		e.position = Vector3(0, 0, -30)
		world.add_child(e)
		enemies.append(e)
	await _ticks(10)
	gun.call("set_mode", &"volley")
	await _ticks(25)
	var pellet: float = Tune.data.volley_damage

	# Off: a pellet is just a pellet.
	for e: Node3D in enemies:
		gun.call("_damage", e, e.global_position, Vector3.UP, pellet, false)
		if bool(e.get("is_dead")):
			fail("%s died to one pellet without Hot Volley" % e.name)

	bi.call("set_active", &"hot_volley", true)
	var killed: Array[Node] = []
	var on_kill := func(enemy: Node, _wp: bool) -> void: killed.append(enemy)
	Events.enemy_killed.connect(on_kill)
	for e: Node3D in enemies:
		gun.call("_damage", e, e.global_position, Vector3.UP, pellet, false)
	if not bool(enemies[0].get("is_dead")) or not killed.has(enemies[0]):
		fail("one pellet did not kill a Claw with Hot Volley")
	if not bool(enemies[1].get("is_dead")) and not float(enemies[1].get("health")) <= 0.0:
		# a Pouncer may defer its death (corkscrew), so health at zero also counts
		fail("one pellet did not kill a Pouncer with Hot Volley")
	if bool(enemies[2].get("is_dead")):
		fail("Hot Volley killed a Brute")

	# Unfinished level: no effect.
	bi.call("set_level", L2)
	var fresh: Node3D = ClawScene.instantiate()
	fresh.position = Vector3(0, 0, -30)
	world.add_child(fresh)
	await _ticks(3)
	gun.call("_damage", fresh, fresh.global_position, Vector3.UP, pellet, false)
	if bool(fresh.get("is_dead")):
		fail("Hot Volley worked on an unfinished level")

	Events.enemy_killed.disconnect(on_kill)
	_tree().root.remove_child(world)
	world.free()
	_end()


func test_spare_parts_throws_cost_nothing() -> void:
	_begin(L1)
	var bi: Node = _bi()
	_find(5)
	var world := Node3D.new()
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200, 1, 200)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position = Vector3(0, -0.5, 0)
	world.add_child(floor_body)
	var player: Node3D = PlayerScene.instantiate()
	player.position = Vector3(0, 0.05, 0)
	world.add_child(player)
	_tree().root.add_child(world)
	await _ticks(8)
	var satchel: Node = player.get_node(^"Abilities/Satchel")
	var saved_cd: float = Tune.data.satchel_throw_cooldown_s
	Tune.data.satchel_throw_cooldown_s = 0.0

	var start: int = satchel.call("get_satchel_count")
	if start <= 0:
		satchel.call("set_satchel_count", 2)
		start = 2
	# Without the idea a throw costs one.
	if not satchel.call("throw_charge") or satchel.call("get_satchel_count") != start - 1:
		fail("a normal throw should use one satchel")
	satchel.call("detonate")
	satchel.call("set_satchel_count", start)

	bi.call("set_active", &"spare_parts", true)
	for i: int in 3:
		if not satchel.call("throw_charge"):
			fail("throw %d failed with Spare Parts" % i)
		if satchel.call("throw_charge"):
			fail("a second live charge was allowed with Spare Parts")
		satchel.call("detonate")
	if satchel.call("get_satchel_count") != start:
		fail("count changed with Spare Parts: %d -> %d" % [start, satchel.call("get_satchel_count")])

	Tune.data.satchel_throw_cooldown_s = saved_cd
	_tree().root.remove_child(world)
	world.free()
	_end()
