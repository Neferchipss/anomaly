extends RefCounted
## Borrowed Time (D-006, DESIGN → Bad Ideas) and best times (Decided 2026-12-11: Borrowed Time runs still record a best time).
## A Mercy run (Hot Volley on a finished level) keeps Progress's best time, but pays no skill points, Marks or feats.
## Uses the real `BadIdeas` autoload and its own `Progress`, `Ledger` and `Skills` on their own `user://` saves.
## The real `Skills` autoload is unhooked from `Events.level_completed` meanwhile so only the test instance counts.
## Badges: no badge code exists in `game/` yet (`bad_ideas.gd` says Spite badges "come later"), so no badge is asserted here.

const SkillsScript := preload("res://autoload/skills.gd")
const LedgerScript := preload("res://autoload/ledger.gd")
const PROGRESS := "user://test_borrowed_time_best_time_progress.cfg"
const SKILLS := "user://test_borrowed_time_best_time_skills.cfg"
const LEDGER := "user://test_borrowed_time_best_time_ledger.json"
const L1 := &"level_1"

var _failed: Array[String] = []
var _unhooked: Array[Callable] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _bi() -> Node:
	return _tree().root.get_node(^"BadIdeas")


## Clean BadIdeas and fresh Progress. With `replay`, Level 1 is already finished when the run starts
## (Borrowed Time needs that); otherwise nothing is completed, so a first finish is still ahead.
func _begin(replay: bool = true) -> Progress:
	var real: Node = _tree().root.get_node_or_null(^"Skills")
	for c: Dictionary in Events.level_completed.get_connections():
		var handler: Callable = c["callable"]
		if real != null and handler.get_object() == real:
			Events.level_completed.disconnect(handler)
			_unhooked.append(handler)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PROGRESS))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SKILLS))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(LEDGER))
	var bi: Node = _bi()
	bi.set("autosave", false)
	bi.call("reset")
	var progress := Progress.new(PROGRESS)
	bi.set("progress", progress)
	if replay:
		# Finished before this run, with no time recorded.
		progress._on_level_completed(L1, 0.0)
	bi.call("set_level", L1)
	return progress


func _end(progress: Progress, nodes: Array) -> void:
	for node: Node in nodes:
		node.get_parent().remove_child(node)
		node.free()
	Events.level_completed.disconnect(progress._on_level_completed)
	var bi: Node = _bi()
	bi.call("reset")
	bi.set("progress", null)
	bi.set("level_id", &"")
	bi.set("autosave", true)
	bi.call("set_level", &"")
	for handler: Callable in _unhooked:
		Events.level_completed.connect(handler)
	_unhooked.clear()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PROGRESS))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SKILLS))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(LEDGER))


## Four Contraband unlocks Hot Volley (the Mercy idea) on Level 1.
func _find_four() -> void:
	for i: int in 4:
		_bi().call("on_contraband", L1, StringName("c%d" % i))


func _ticks(n: int) -> void:
	for i: int in n:
		await _tree().physics_frame


func _make_skills() -> Node:
	var skills: Node = SkillsScript.new()
	skills.set("save_path", SKILLS)
	_tree().root.add_child(skills)
	return skills


func _make_ledger() -> Node:
	var ledger: Node = LedgerScript.new()
	ledger.set("save_path", LEDGER)
	ledger.set("autosave", false)
	_tree().root.add_child(ledger)
	return ledger


## 1. A Hot Volley run that finishes sets the best time when none exists, and beats it when faster.
func test_borrowed_time_finish_records_best_time() -> void:
	var progress: Progress = _begin()
	var bi: Node = _bi()
	_find_four()
	bi.call("set_active", &"hot_volley", true)
	if progress.best_time(L1) != Progress.NO_TIME:
		fail("best time should start empty, got %s" % progress.best_time(L1))

	Events.level_completed.emit(L1, 40.0)
	if not bi.call("borrowed_time"):
		fail("finishing with Hot Volley on should make the run Borrowed Time")
	if progress.best_time(L1) != 40.0:
		fail("first Borrowed Time finish should set best time 40.0, got %s" % progress.best_time(L1))

	Events.level_completed.emit(L1, 30.0)
	if progress.best_time(L1) != 30.0:
		fail("faster Borrowed Time finish should replace best time with 30.0, got %s" % progress.best_time(L1))
	_end(progress, [])


## 2. In the same Borrowed Time run: Skills pays nothing, the Ledger Mark and the level's feat do not count.
## Then, with Mercy switched off, the same actions pay again (positive control).
func test_borrowed_time_pays_no_points_marks_or_feat() -> void:
	var progress: Progress = _begin()
	var bi: Node = _bi()
	var skills: Node = _make_skills()
	var ledger: Node = _make_ledger()
	# Let the new nodes enter the tree before the run starts (same order as the Mercy suite).
	await _ticks(2)
	_find_four()
	bi.call("set_active", &"hot_volley", true)
	var marks: Array[StringName] = []
	var on_mark := func(_l: StringName, m: StringName) -> void: marks.append(m)
	Events.ledger_mark_completed.connect(on_mark)

	Events.level_completed.emit(L1, 40.0)
	if not bi.call("borrowed_time"):
		fail("run should be Borrowed Time after the finish")
	if int(skills.call("points_earned")) != 0:
		fail("finish under Borrowed Time paid points: %d" % int(skills.call("points_earned")))
	if skills.call("award", &"feat:level_1", 1):
		fail("the level's feat paid during Borrowed Time")
	if skills.call("award", &"test_source", 1):
		fail("an award paid during Borrowed Time")
	if int(skills.call("points_earned")) != 0:
		fail("points changed during Borrowed Time: %d" % int(skills.call("points_earned")))
	ledger.call("report_secret", L1, &"s1", false)
	if not marks.is_empty():
		fail("Mark completed during Borrowed Time: %s" % [marks])

	# Positive control: Mercy off, the same kinds of action pay and complete a Mark.
	bi.call("set_active", &"hot_volley", false)
	if bi.call("borrowed_time"):
		fail("Borrowed Time still on after Mercy was switched off")
	if not skills.call("award", &"feat:level_1", 1):
		fail("the feat did not pay after Mercy was switched off")
	ledger.call("report_secret", L1, &"s2", false)
	if marks.is_empty():
		fail("Mark did not complete after Mercy was switched off")

	Events.ledger_mark_completed.disconnect(on_mark)
	_end(progress, [ledger, skills])


## 3. A slower Borrowed Time run never replaces a faster best time.
func test_slower_borrowed_time_run_keeps_faster_best() -> void:
	var progress: Progress = _begin()
	var bi: Node = _bi()
	# Finish once with Mercy off to set a best time of 30 s.
	Events.level_completed.emit(L1, 30.0)
	if progress.best_time(L1) != 30.0:
		fail("setup: best time should be 30.0, got %s" % progress.best_time(L1))
	_find_four()
	bi.call("set_active", &"hot_volley", true)
	Events.level_completed.emit(L1, 50.0)
	if progress.best_time(L1) != 30.0:
		fail("slower Borrowed Time run (50 s) replaced the 30 s best: %s" % progress.best_time(L1))
	_end(progress, [])
