extends RefCounted
## Headless tests for `FeatTracker` (#535): one skill-point feat per level, paid once through `Skills.award`.
## Each test uses its own `Skills` node and feat save in `user://`, so the real saves stay untouched.

const SkillsScript := preload("res://autoload/skills.gd")
const FeatScript := preload("res://player/feats/feat_tracker.gd")
const SKILLS_PATH := "user://feats_test_skills.cfg"
const FEATS_PATH := "user://feats_test_feats.cfg"

const BRUTE_SRC := """extends Node3D
signal drum_broken()
signal tank_detonated(damage: float)
"""
const HERALD_SRC := """extends Node3D
signal damaged(amount: float, source: Node, is_weakpoint: bool)
"""

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _clean() -> void:
	DirAccess.remove_absolute(SKILLS_PATH)
	DirAccess.remove_absolute(FEATS_PATH)


func _make_skills() -> Node:
	var skills: Node = SkillsScript.new()
	skills.set(&"save_path", SKILLS_PATH)
	_root().add_child(skills)
	# The real autoload hears the same Events; keep it out of the count.
	var real: Node = _root().get_node_or_null(^"Skills")
	if real != null:
		for pair: Array in [[Events.level_completed, &"_on_level_completed"]]:
			var sig: Signal = pair[0]
			var handler := Callable(real, pair[1])
			if sig.is_connected(handler):
				sig.disconnect(handler)
	return skills


func _restore_real() -> void:
	var real: Node = _root().get_node_or_null(^"Skills")
	if real != null and not Events.level_completed.is_connected(Callable(real, &"_on_level_completed")):
		Events.level_completed.connect(Callable(real, &"_on_level_completed"))


func _make_tracker(level: StringName, skills: Node) -> Node:
	var tracker: Node = FeatScript.new()
	tracker.set(&"level_id", level)
	tracker.set(&"save_path", FEATS_PATH)
	tracker.set(&"skills", skills)
	_root().add_child(tracker)
	return tracker


func _drop(nodes: Array, keep_saves: bool = false) -> void:
	for node: Variant in nodes:
		if is_instance_valid(node):
			(node as Node).get_parent().remove_child(node)
			(node as Node).free()
	if not keep_saves:
		_clean()
	_restore_real()


func _paid(skills: Node, level: StringName) -> bool:
	# `award` refuses a repeat, so a refused award means the feat paid already.
	return not skills.call(&"award", StringName("feat:" + String(level)), 1)


func _kills(n: int, by_weakpoint: bool) -> void:
	for i: int in n:
		var dummy := Node.new()
		Events.enemy_killed.emit(dummy, by_weakpoint)
		dummy.free()


func test_l1_pays_at_half_weakpoint_kills() -> void:
	_clean()
	var skills: Node = _make_skills()
	var tracker: Node = _make_tracker(&"level_1", skills)
	_kills(2, true)
	_kills(2, false)
	Events.level_completed.emit(&"level_1", 60.0)
	if not _paid(skills, &"level_1"):
		fail("L1: 2 of 4 kills by weakpoint (50%) should pay")
	if not tracker.call(&"status", &"level_1")["done"]:
		fail("L1: status should say done")
	_drop([tracker, skills])


func test_l1_fails_at_49_percent() -> void:
	_clean()
	var skills: Node = _make_skills()
	var tracker: Node = _make_tracker(&"level_1", skills)
	_kills(49, true)
	_kills(51, false)
	Events.level_completed.emit(&"level_1", 60.0)
	if _paid(skills, &"level_1"):
		fail("L1: 49% weakpoint kills must not pay")
	if tracker.call(&"status", &"level_1")["done"]:
		fail("L1: status must not say done at 49%")
	_drop([tracker, skills])


func test_l1_pays_only_when_the_level_completes() -> void:
	_clean()
	var skills: Node = _make_skills()
	var tracker: Node = _make_tracker(&"level_1", skills)
	_kills(4, true)
	if _paid(skills, &"level_1"):
		fail("L1 is judged at level_completed, not before")
	_drop([tracker, skills])


func test_l2_pays_on_the_third_parry() -> void:
	_clean()
	var skills: Node = _make_skills()
	var tracker: Node = _make_tracker(&"level_2", skills)
	Events.parry_succeeded.emit(null)
	Events.parry_succeeded.emit(null)
	if _paid(skills, &"level_2"):
		fail("L2: two parries must not pay")
	Events.parry_succeeded.emit(null)
	if not _paid(skills, &"level_2"):
		fail("L2: the third parry pays at once")
	_drop([tracker, skills])


func test_borrowed_time_does_not_mark_the_feat_done() -> void:
	await (Engine.get_main_loop() as SceneTree).physics_frame  # autoloads settle
	_clean()
	var bi: Node = _root().get_node(^"BadIdeas")
	bi.set("autosave", false)
	bi.call("reset")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://feats_test_progress.cfg"))
	var progress := Progress.new("user://feats_test_progress.cfg")
	Events.level_completed.emit(&"level_1", 12.0)
	bi.set("progress", progress)
	bi.call("set_level", &"level_1")
	for i: int in 5:
		bi.call("on_contraband", &"level_1", StringName("c%d" % i))
	bi.call("set_active", &"spare_parts", true)
	var skills: Node = _make_skills()
	var tracker: Node = _make_tracker(&"level_2", skills)
	var before: int = skills.call(&"points_earned")
	for i: int in 3:
		Events.parry_succeeded.emit(null)
	if skills.call(&"points_earned") != before:
		fail("L2: a Borrowed Time run paid a point")
	if tracker.call(&"status", &"level_2")["done"]:
		fail("L2: the feat was marked done under Borrowed Time")
	bi.call("set_active", &"spare_parts", false)
	for i: int in 3:
		Events.parry_succeeded.emit(null)
	if skills.call(&"points_earned") != before + 1:
		fail("L2: the honest repeat did not pay 1 point")
	_drop([tracker, skills])
	bi.call("reset")
	bi.set("progress", null)
	bi.set("autosave", true)
	bi.call("set_level", &"")
	DirAccess.remove_absolute("user://feats_test_progress.cfg")


## #1551: Mercy left switched on never applies to a first clear, even though `Progress` (created by the menu,
## so before the player's FeatTracker) records the finish first. A replay of that level is Borrowed Time.
func test_left_on_mercy_keeps_the_first_clear_feat_and_blocks_the_replay() -> void:
	await (Engine.get_main_loop() as SceneTree).physics_frame  # autoloads settle
	_clean()
	var path := "user://feats_test_progress.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var bi: Node = _root().get_node(^"BadIdeas")
	bi.set("autosave", false)
	bi.call("reset")
	for i: int in 4:
		bi.call("on_contraband", &"level_1", StringName("c%d" % i))
	var progress: Progress = _boss_progress(path)
	bi.set("progress", progress)
	bi.call("set_active", &"hot_volley", true)

	var skills: Node = _make_skills()
	bi.call("set_level", &"boss")  # the run starts, the boss not finished
	var tracker: Node = _make_tracker(&"boss", skills)
	Events.level_completed.emit(&"boss", 300.0)
	if not progress.is_completed(&"boss"):
		fail("setup: Progress should have recorded the finish before the tracker judged it")
	if not tracker.call(&"status", &"boss")["done"] or not _paid(skills, &"level_5"):
		fail("L5: a first deathless clear with Mercy left on must pay the feat")
	_drop([tracker, skills])

	skills = _make_skills()
	bi.call("set_level", &"boss")  # replay: finished when the run starts
	tracker = _make_tracker(&"boss", skills)
	Events.level_completed.emit(&"boss", 250.0)
	if tracker.call(&"status", &"boss")["done"] or int(skills.call(&"points_earned")) != 0:
		fail("L5: a replay with Mercy on must pay nothing")
	_drop([tracker, skills])
	Events.level_completed.disconnect(progress._on_level_completed)
	bi.call("reset")
	bi.set("progress", null)
	bi.set("autosave", true)
	bi.call("set_level", &"")
	DirAccess.remove_absolute(path)


func test_l3_needs_both_brute_weakpoints() -> void:
	_clean()
	var skills: Node = _make_skills()
	var tracker: Node = _make_tracker(&"level_3", skills)
	var brute: Node3D = _mock(BRUTE_SRC, &"brute")
	brute.emit_signal(&"drum_broken")
	brute.emit_signal(&"drum_broken")
	if _paid(skills, &"level_3"):
		fail("L3: the drum alone must not pay")
	brute.emit_signal(&"tank_detonated", 100.0)
	if not _paid(skills, &"level_3"):
		fail("L3: drum and tank broken pays at once")
	_drop([tracker, brute, skills])


func test_l4_pays_for_a_clean_weakpoint_kill() -> void:
	_clean()
	var skills: Node = _make_skills()
	var tracker: Node = _make_tracker(&"level_3", skills)
	var herald: Node3D = _mock(HERALD_SRC, &"herald")
	herald.emit_signal(&"damaged", 40.0, null, true)
	Events.enemy_killed.emit(herald, true)
	if not _paid(skills, &"level_4"):
		fail("L4: a weakpoint-only Herald kill pays")
	_drop([tracker, herald, skills])


func test_l4_fails_after_one_body_hit() -> void:
	_clean()
	var skills: Node = _make_skills()
	var tracker: Node = _make_tracker(&"level_3", skills)
	var herald: Node3D = _mock(HERALD_SRC, &"herald")
	herald.emit_signal(&"damaged", 10.0, null, false)
	herald.emit_signal(&"damaged", 40.0, null, true)
	Events.enemy_killed.emit(herald, true)
	if _paid(skills, &"level_4"):
		fail("L4: one body hit on that Herald must spoil the feat")
	# A second, clean Herald still counts.
	var second: Node3D = _mock(HERALD_SRC, &"herald")
	Events.enemy_killed.emit(second, true)
	if not _paid(skills, &"level_4"):
		fail("L4: another Herald killed cleanly pays")
	_drop([tracker, herald, second, skills])


func test_l5_pays_without_dying_and_fails_after_a_death() -> void:
	_clean()
	var skills: Node = _make_skills()
	var tracker: Node = _make_tracker(&"boss", skills)
	Events.player_died.emit()
	Events.level_completed.emit(&"boss", 300.0)
	if _paid(skills, &"level_5"):
		fail("L5: finishing after a death must not pay")
	_drop([tracker, skills])
	skills = _make_skills()
	tracker = _make_tracker(&"boss", skills)
	Events.level_completed.emit(&"boss", 300.0)
	if not _paid(skills, &"level_5"):
		fail("L5: a deathless clear pays")
	_drop([tracker, skills])


func test_a_feat_never_pays_twice_across_a_save_reload() -> void:
	_clean()
	var skills: Node = _make_skills()
	var tracker: Node = _make_tracker(&"level_2", skills)
	for i: int in 3:
		Events.parry_succeeded.emit(null)
	var earned: int = int(skills.call(&"points_earned"))
	# More parries after payment change nothing.
	Events.parry_succeeded.emit(null)
	_drop([tracker, skills], true)
	# Reload: same saves, fresh nodes. The feat is done and a new run of parries pays nothing more.
	skills = SkillsScript.new()
	skills.set(&"save_path", SKILLS_PATH)
	_root().add_child(skills)
	tracker = _make_tracker(&"level_2", skills)
	if int(skills.call(&"points_earned")) != earned or earned != 1:
		fail("L2: expected 1 point kept across reload, got %d then %d" % [earned, skills.call(&"points_earned")])
	if not tracker.call(&"status", &"level_2")["done"]:
		fail("L2: status should still say done after a reload")
	for i: int in 3:
		Events.parry_succeeded.emit(null)
	if int(skills.call(&"points_earned")) != 1:
		fail("L2: paid twice across a save reload")
	_drop([tracker, skills])


func test_feats_only_count_in_their_own_level() -> void:
	_clean()
	var skills: Node = _make_skills()
	var tracker: Node = _make_tracker(&"level_3", skills)
	for i: int in 3:
		Events.parry_succeeded.emit(null)
	if _paid(skills, &"level_2") or _paid(skills, &"level_3"):
		fail("parries in level 3 must not pay the level 2 feat")
	_drop([tracker, skills])


func test_status_text_for_every_level() -> void:
	_clean()
	var skills: Node = _make_skills()
	var tracker: Node = _make_tracker(&"level_2", skills)
	for id: StringName in [&"level_1", &"level_2", &"level_3", &"level_4", &"level_5", &"boss"]:
		var st: Dictionary = tracker.call(&"status", id)
		if String(st.get("text", "")) == "" or st.get("done", true) != false:
			fail("status(%s) should have text and not be done: %s" % [id, st])
	_drop([tracker, skills])


## #1870: the Herald and no-death feats moved to Level 3 and the boss; all five still add up to 5 points.
func test_all_five_feats_pay_five_points() -> void:
	_clean()
	var skills: Node = _make_skills()
	# Only feat points are counted here, not the level clear points.
	Events.level_completed.disconnect(Callable(skills, &"_on_level_completed"))
	var tracker: Node = _make_tracker(&"level_1", skills)
	_kills(2, true)
	Events.level_completed.emit(&"level_1", 60.0)
	tracker.set(&"level_id", &"level_2")
	for i: int in 3:
		Events.parry_succeeded.emit(null)
	tracker.set(&"level_id", &"level_3")
	var brute: Node3D = _mock(BRUTE_SRC, &"brute")
	brute.emit_signal(&"drum_broken")
	brute.emit_signal(&"tank_detonated", 100.0)
	var herald: Node3D = _mock(HERALD_SRC, &"herald")
	Events.enemy_killed.emit(herald, true)
	tracker.set(&"level_id", &"boss")
	Events.level_completed.emit(&"boss", 300.0)
	if int(skills.call(&"points_earned")) != 5:
		fail("all five feats should pay 5 points, got %d" % int(skills.call(&"points_earned")))
	_drop([tracker, brute, herald, skills])


func test_l3_line_shows_both_feats_and_is_done_only_with_both() -> void:
	_clean()
	var skills: Node = _make_skills()
	var tracker: Node = _make_tracker(&"level_3", skills)
	var brute: Node3D = _mock(BRUTE_SRC, &"brute")
	var st: Dictionary = tracker.call(&"status", &"level_3")
	_expect_line(st, "Break both of the Brute's weakpoints (0 of 2); Kill a Herald with weakpoint damage only", false)
	brute.emit_signal(&"drum_broken")
	brute.emit_signal(&"tank_detonated", 100.0)
	st = tracker.call(&"status", &"level_3")
	_expect_line(st, "Break both of the Brute's weakpoints (earned); Kill a Herald with weakpoint damage only", false)
	if int(skills.call(&"points_earned")) != 1:
		fail("the Brute alone pays 1 point")
	var herald: Node3D = _mock(HERALD_SRC, &"herald")
	Events.enemy_killed.emit(herald, true)
	st = tracker.call(&"status", &"level_3")
	_expect_line(st, "Break both of the Brute's weakpoints (earned); Kill a Herald with weakpoint damage only (earned)", true)
	if int(skills.call(&"points_earned")) != 2:
		fail("the Herald pays its own point, got %d" % int(skills.call(&"points_earned")))
	_drop([tracker, brute, herald, skills])


func test_boss_line_is_the_no_death_feat() -> void:
	_clean()
	var skills: Node = _make_skills()
	var tracker: Node = _make_tracker(&"boss", skills)
	_expect_line(tracker.call(&"status", &"boss"), "Clear the level without dying", false)
	Events.level_completed.emit(&"boss", 300.0)
	_expect_line(tracker.call(&"status", &"boss"), "Clear the level without dying", true)
	_drop([tracker, skills])


## The pause line without a live tracker (read from the save) and with one in the current scene.
func test_pause_line_with_and_without_a_live_tracker() -> void:
	for pair: Array in [["res://levels/boss/boss_stage.tscn", &"boss"], ["res://levels/level3/level3.tscn", &"level_3"]]:
		if SkillFeats.level_id_for_path(pair[0]) != pair[1]:
			fail("%s should be %s, got '%s'" % [pair[0], pair[1], SkillFeats.level_id_for_path(pair[0])])
	var cfg := ConfigFile.new()
	cfg.set_value(FeatTracker.SECTION, "done", ["level_4"])
	cfg.save(FeatTracker.HEADLESS_PATH)
	_expect_line(SkillFeats.status(&"level_3"), "Break both of the Brute's weakpoints; Kill a Herald with weakpoint damage only (earned)", false)
	_expect_line(SkillFeats.status(&"boss"), "Clear the level without dying", false)
	cfg.set_value(FeatTracker.SECTION, "done", ["level_3", "level_4", "level_5"])
	cfg.save(FeatTracker.HEADLESS_PATH)
	_expect_line(SkillFeats.status(&"level_3"), "Break both of the Brute's weakpoints (earned); Kill a Herald with weakpoint damage only (earned)", true)
	_expect_line(SkillFeats.status(&"boss"), "Clear the level without dying", true)
	DirAccess.remove_absolute(FeatTracker.HEADLESS_PATH)

	_clean()
	var tree := Engine.get_main_loop() as SceneTree
	var before: Node = tree.current_scene
	var scene := Node.new()
	tree.root.add_child(scene)
	tree.current_scene = scene
	var skills: Node = _make_skills()
	var tracker: Node = FeatScript.new()
	tracker.set(&"level_id", &"level_3")
	tracker.set(&"save_path", FEATS_PATH)
	tracker.set(&"skills", skills)
	scene.add_child(tracker)
	var brute: Node3D = _mock(BRUTE_SRC, &"brute")
	tracker.call(&"_watch", brute)
	brute.emit_signal(&"drum_broken")
	_expect_line(SkillFeats.status(&"level_3"), "Break both of the Brute's weakpoints (1 of 2); Kill a Herald with weakpoint damage only", false)
	_expect_line(SkillFeats.status(&"boss"), "Clear the level without dying", false)
	tree.current_scene = before
	_drop([brute, scene, skills])


func _expect_line(st: Dictionary, text: String, done: bool) -> void:
	if st.get("text") != text or st.get("done") != done:
		fail("expected '%s' done=%s, got %s" % [text, done, st])


## A `Progress` that also records the boss: `Progress.LEVELS` gets "boss" with #1507.
func _boss_progress(path: String) -> Progress:
	var script := GDScript.new()
	script.source_code = """extends Progress
func _on_level_completed(level_id: StringName, time_sec: float) -> void:
	_best[level_id] = time_sec
"""
	script.reload()
	return script.new(path)


func _mock(source: String, group: StringName) -> Node3D:
	var script := GDScript.new()
	script.source_code = source
	script.reload()
	var node := Node3D.new()
	node.set_script(script)
	node.add_to_group(group)
	_root().add_child(node)
	# `FeatTracker` hooks nodes already in the group when it starts or after `node_added` (deferred);
	# connect it directly here since tests do not wait a frame.
	for t: Node in _root().get_children():
		if t is FeatTracker:
			t.call(&"_watch", node)
	return node
