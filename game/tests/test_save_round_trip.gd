extends RefCounted
## Quit mid-campaign and press Continue (#1344): every saved piece comes back identical after the
## save-owning objects are freed and built again. All save paths are temp files under user://.
## Not saved by design: the tool kit (each level sets it on entry) and the position inside an arena
## (Continue loads the level scene; the arena restarts from its entry checkpoint).

const LedgerScript := preload("res://autoload/ledger.gd")
const SkillsScript := preload("res://autoload/skills.gd")
const ProgressScript := preload("res://player/progress.gd")
const FeatScript := preload("res://player/feats/feat_tracker.gd")
const BadScript := preload("res://systems/bad_ideas/bad_ideas.gd")
const SettingsScript := preload("res://ui/options/settings.gd")

const LEDGER := "user://test_rt_ledger.json"
const SKILLS := "user://test_rt_skills.cfg"
const PROGRESS := "user://test_rt_progress.cfg"
const FEATS := "user://test_rt_feats.cfg"
const BAD := "user://test_rt_bad.json"
const SETTINGS := "user://test_rt_settings.cfg"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


func _clean() -> void:
	for p: String in [LEDGER, SKILLS, PROGRESS, FEATS, BAD, SETTINGS]:
		for q: String in [p, p + ".tmp", p + ".bak"]:
			if FileAccess.file_exists(q):
				DirAccess.remove_absolute(q)


## The real autoload hears the same Events; mute it so points are counted once.
func _mute_real_skills(muted: bool) -> void:
	var real: Node = _root().get_node_or_null(^"Skills")
	if real == null:
		return
	var pairs: Array = [
		[Events.arena_started, &"_on_arena_started"], [Events.arena_cleared, &"_on_arena_cleared"],
		[Events.level_completed, &"_on_level_completed"], [Events.restart_requested, &"_on_restart_requested"],
		[Events.ledger_first_mark, &"_on_ledger_first_mark"],
	]
	for pair: Array in pairs:
		var sig: Signal = pair[0]
		var handler := Callable(real, pair[1])
		if muted and sig.is_connected(handler):
			sig.disconnect(handler)
		elif not muted and not sig.is_connected(handler):
			sig.connect(handler)


func _skills() -> Node:
	var s: Node = SkillsScript.new()
	s.set(&"save_path", SKILLS)
	_root().add_child(s)
	return s


func _feats(skills: Node) -> Node:
	var f: Node = FeatScript.new()
	f.set(&"save_path", FEATS)
	f.set(&"skills", skills)
	_root().add_child(f)
	return f


func _bad() -> Node:
	var b: Node = BadScript.new()
	b.set(&"save_path", BAD)
	_root().add_child(b)
	return b


func _ledger() -> Node:
	var l: Node = LedgerScript.new()
	l.set(&"save_path", LEDGER)
	l.call(&"load_ledger")
	return l


func _drop(node: Node) -> void:
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	node.free()


## First level that is not finished: where Continue goes.
func _continue_target(progress: Progress) -> StringName:
	for id: StringName in Progress.LEVELS:
		if not progress.is_completed(id):
			return id
	return Progress.LEVELS[Progress.LEVELS.size() - 1]


func _clear_arena(arena: StringName) -> void:
	Events.arena_started.emit(arena)
	Events.arena_cleared.emit(arena)


func test_campaign_survives_quit_and_continue() -> void:
	# run_all starts inside _initialize: wait a frame so autoloads and new nodes get their _ready.
	await (Engine.get_main_loop() as SceneTree).process_frame
	_clean()
	_mute_real_skills(true)
	var skills: Node = _skills()
	var feats: Node = _feats(skills)
	var bad: Node = _bad()
	var ledger: Node = _ledger()
	var progress: Progress = ProgressScript.new(PROGRESS)
	var settings: Settings = SettingsScript.new(SETTINGS)

	# Play: Level 1 and 2 finished, marks, a feat, three skill picks, a Bad Idea, a setting.
	for i in 10:
		ledger.call(&"report_salvage", &"level_1", StringName("s%d" % i))
	for i in 3:
		ledger.call(&"report_remnant", &"level_1", StringName("r%d" % i))
	_clear_arena(&"l1_a1_dry_cistern")
	_clear_arena(&"l1_a2_windmill_basin")
	feats.call(&"_pay", &"level_1")
	Events.level_completed.emit(&"level_1", 61.5)
	_clear_arena(&"l2_a1_crusher_pit")
	_clear_arena(&"l2_a2_hanging_derrick")
	Events.level_completed.emit(&"level_2", 88.0)
	bad.call(&"on_contraband", &"level_1", &"c1")
	var bad_on: bool = bad.call(&"set_active", &"ink_only", true)
	settings.set_value(&"damage_number_size", "l")
	settings.set_value(&"story_captions", false)
	for id: StringName in [&"quick_hands", &"hang_time", &"chain_feed"]:
		if not skills.call(&"buy", id):
			fail("could not buy %s" % id)
	if not bad_on:
		fail("Bad Idea ink_only would not switch on")

	var owned_before: Array = skills.call(&"owned_ids")
	var free_before: int = skills.call(&"points_free")
	var earned_before: int = skills.call(&"points_earned")
	var l1_before: Dictionary = ledger.call(&"get_level", &"level_1")
	if free_before <= 0 or earned_before < 8:
		fail("scripted play: %d earned, %d free; expected 8+ and some free" % [earned_before, free_before])
	var feat_before: String = str(feats.call(&"status", &"level_1"))

	# Quit.
	for n: Node in [skills, feats, bad, ledger]:
		_drop(n)
	progress = null
	settings = null

	# Continue: build everything fresh from the files.
	var skills2: Node = _skills()
	var feats2: Node = _feats(skills2)
	var bad2: Node = _bad()
	var ledger2: Node = _ledger()
	var progress2: Progress = ProgressScript.new(PROGRESS)
	var settings2: Settings = SettingsScript.new(SETTINGS)
	settings2.load_and_apply()

	if _continue_target(progress2) != &"level_3":
		fail("Continue should target level_3, got %s" % _continue_target(progress2))
	if not progress2.is_unlocked(&"level_3") or progress2.is_unlocked(&"level_4"):
		fail("level unlocks changed after reload")
	if progress2.best_time(&"level_1") != 61.5 or progress2.best_time(&"level_2") != 88.0:
		fail("best times lost")
	var owned_after: Array = skills2.call(&"owned_ids")
	owned_before.sort()
	owned_after.sort()
	if owned_after != owned_before:
		fail("skill picks changed: %s -> %s" % [owned_before, owned_after])
	if int(skills2.call(&"points_free")) != free_before or int(skills2.call(&"points_earned")) != earned_before:
		fail("skill points changed")
	if (ledger2.call(&"get_level", &"level_1") as Dictionary) != l1_before:
		fail("Ledger counts or marks changed")
	if int((ledger2.call(&"get_level", &"level_1") as Dictionary)["salvage"]) != 10:
		fail("Salvage count lost")
	if str(feats2.call(&"status", &"level_1")) != feat_before:
		fail("feat status changed")
	if not (feats2.get(&"_done") as Dictionary).has(&"level_1"):
		fail("feat lost")
	if not bool(bad2.call(&"unlocked", &"ink_only")) or not bool(bad2.call(&"is_active", &"ink_only")):
		fail("Bad Idea unlock or switch lost")
	if settings2.get_value(&"damage_number_size") != "l" or settings2.get_value(&"story_captions") != false:
		fail("settings lost")

	for n: Node in [skills2, feats2, bad2, ledger2]:
		_drop(n)
	_mute_real_skills(false)
	_clean()


func test_quit_during_an_arena_comes_back_with_the_entry_picks() -> void:
	await (Engine.get_main_loop() as SceneTree).process_frame
	_clean()
	_mute_real_skills(true)
	var skills: Node = _skills()
	Events.level_completed.emit(&"level_1", 50.0)
	Events.level_completed.emit(&"level_2", 50.0)
	skills.call(&"buy", &"quick_hands")
	var picks_at_entry: Array = skills.call(&"owned_ids")
	Events.arena_started.emit(&"l3_a1_slanted_bazaar")
	if bool(skills.call(&"buy", &"hang_time")):
		fail("a pick was possible inside a running arena")
	_drop(skills)  # quit mid-fight

	var skills2: Node = _skills()
	var after: Array = skills2.call(&"owned_ids")
	if after != picks_at_entry:
		fail("arena quit: picks %s, expected the entry picks %s" % [after, picks_at_entry])
	if not bool(skills2.call(&"forks_open")):
		fail("arena quit: level reached lost (forks should be open from level 3)")
	if not bool(skills2.call(&"is_open")):
		fail("arena quit: the tree must start open after a reload")
	_drop(skills2)
	_mute_real_skills(false)
	_clean()
