extends RefCounted
## #1507: Progress, Skills and the Ledger count 3 levels plus the boss. A save from before the cut
## (5 levels) maps old 2 -> 1, 3 -> 2, 4 -> 3, 5 -> boss for the reached level, the tools and the
## completed levels, and drops its best times.

const SkillsScript := preload("res://autoload/skills.gd")
const ProgressScript := preload("res://player/progress.gd")
const SKILLS_SAVE := "user://three_levels_skills_test.cfg"
const PROGRESS_SAVE := "user://three_levels_progress_test.cfg"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


func _write(path: String, text: String) -> void:
	DirAccess.remove_absolute(path)
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _skills_from(text: String) -> Node:
	_write(SKILLS_SAVE, text)
	var skills: Node = SkillsScript.new()
	skills.set(&"save_path", SKILLS_SAVE)
	_root().add_child(skills)
	return skills


func _drop(skills: Node) -> void:
	_root().remove_child(skills)
	skills.free()
	DirAccess.remove_absolute(SKILLS_SAVE)


func test_old_progress_save_maps_completed_levels_and_drops_best_times() -> void:
	_write(PROGRESS_SAVE, "[level_1]\ncompleted=true\nbest_time=80.0\n"
			+ "[level_2]\ncompleted=true\nbest_time=50.0\n"
			+ "[level_3]\ncompleted=true\nbest_time=60.0\n"
			+ "[level_5]\ncompleted=true\nbest_time=300.0\n")
	var p: ProgressScript = ProgressScript.new(PROGRESS_SAVE)
	# old 2 -> level_1, old 3 -> level_2, old 5 -> boss; old level_3 is not in the save
	if not p.is_completed(&"level_1") or not p.is_completed(&"level_2") or p.is_completed(&"level_3"):
		fail("old levels 1-3 should map to level_1 and level_2 completed, level_3 not")
	if not p.is_completed(&"boss") or not p.is_unlocked(&"level_3"):
		fail("old level 5 should map to a completed boss, and level_3 should unlock")
	if p.best_time(&"level_1") != ProgressScript.NO_TIME or p.best_time(&"level_2") != ProgressScript.NO_TIME:
		fail("old best times should be dropped")
	DirAccess.remove_absolute(PROGRESS_SAVE)


func test_old_skills_save_maps_reached_level_and_tools() -> void:
	# old reached level 4 -> 3: rage, grapple, volley and satchel all stay given
	var skills: Node = _skills_from("[skills]\nowned=[]\nlevel_reached=4\n"
			+ "tools_given=[\"rage\", \"grapple\", \"volley\", \"satchel\"]\n")
	if int(skills.get(&"_level_reached")) != 3:
		fail("old level 4 should map to level 3, got %d" % int(skills.get(&"_level_reached")))
	for tool: StringName in [&"rage", &"grapple", &"volley", &"satchel"]:
		if not (skills.get(&"_tools_given") as Dictionary).has(tool):
			fail("old save at level 4 should keep %s" % tool)
	_drop(skills)

	# old reached level 5 -> boss (4)
	skills = _skills_from("[skills]\nowned=[]\nlevel_reached=5\n")
	if int(skills.get(&"_level_reached")) != 4:
		fail("old level 5 should map to the boss (4), got %d" % int(skills.get(&"_level_reached")))
	_drop(skills)

	# old reached level 2 -> 1: Rage needs level 2 now, so the saved Rage is not kept
	skills = _skills_from("[skills]\nowned=[]\nlevel_reached=2\ntools_given=[\"rage\"]\n")
	if int(skills.get(&"_level_reached")) != 1:
		fail("old level 2 should map to level 1, got %d" % int(skills.get(&"_level_reached")))
	if (skills.get(&"_tools_given") as Dictionary).has(&"rage"):
		fail("Rage needs level 2 now, so an old level-2 save at level 1 must not keep it")
	_drop(skills)


func test_a_current_format_save_is_not_remapped() -> void:
	var skills: Node = _skills_from("[skills]\nformat=2\nowned=[]\nlevel_reached=3\n")
	if int(skills.get(&"_level_reached")) != 3:
		fail("a current-format save at level 3 must stay at level 3")
	_drop(skills)
