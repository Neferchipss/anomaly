extends RefCounted
## Loading a save or starting a new game keeps nothing of the other game (#2340): after LOAD GAME a purchase
## autosaves the loaded slot's level and arena, a Bad Idea switch reaches the autosave, and NEW GAME forgets the
## Level 3 iced tea order. Every path is a temp file under user://.

const SaveSlotsScript := preload("res://autoload/save_slots.gd")
const SkillsScript := preload("res://autoload/skills.gd")

const DIR := "user://test_save_leftovers"
const SKILLS := "user://test_sl_skills.cfg"
const PROGRESS := "user://test_sl_progress.cfg"
const LEDGER := "user://test_sl_ledger.json"
const FEATS := "user://test_sl_feats.cfg"
const BAD := "user://test_sl_bad.json"
const CODEX := "user://test_sl_codex.cfg"
const EARLY := "res://levels/level1/level_1.tscn"
const LATE := "res://levels/level3/level_3.tscn"

var _failed: Array[String] = []
var _real_bad_path: String = ""


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _clean() -> void:
	for p: String in [SKILLS, PROGRESS, LEDGER, FEATS, BAD, CODEX]:
		for q: String in [p, p + ".tmp", p + ".bak"]:
			if FileAccess.file_exists(q):
				DirAccess.remove_absolute(q)
	if DirAccess.dir_exists_absolute(DIR):
		for file: String in DirAccess.get_files_at(DIR):
			DirAccess.remove_absolute(DIR.path_join(file))
		DirAccess.remove_absolute(DIR)


## A SaveSlots on temp paths with autosave on, hearing the real signals, that never changes scene.
func _slots() -> Node:
	var s: Node = SaveSlotsScript.new()
	s.set(&"dir", DIR)
	s.set(&"file_paths", {"skills": SKILLS, "progress": PROGRESS, "ledger": LEDGER, "feats": FEATS, "bad_ideas": BAD,
			"codex": CODEX})
	s.set(&"reload_systems", func() -> void: pass)
	s.set(&"change_scene", func(_path: String) -> Error: return OK)
	s.set(&"autosave_enabled", true)
	_tree().root.add_child(s)
	return s


func _drop(node: Node) -> void:
	node.get_parent().remove_child(node)
	node.free()


## The real BadIdeas autoload (the one SaveSlots listens to), saving to this test's file.
func _bad_ideas(on: bool) -> void:
	if on:
		_real_bad_path = BadIdeas.save_path
		BadIdeas.save_path = BAD
		BadIdeas.debug_override = true
	else:
		BadIdeas.set_active(&"ink_only", false)
		BadIdeas.debug_override = false
		BadIdeas.save_path = _real_bad_path
		BadIdeas.load_state()


func _data(level: String, arena: String, files: Dictionary) -> Dictionary:
	return {"format": 1, "level": level, "arena": arena, "cleared": [arena], "checkpoint": {"health": 50.0},
			"play_time_s": 100.0, "level_time_s": 40.0, "files": files}


## Slot 1 in Level 1, a newer autosave in Level 3.
func _two_saves(slots: Node) -> void:
	slots.call(&"write_slot", 1, _data(EARLY, "l1_a1_dry_cistern", {"ledger": "{\"slot\": 1}"}))
	slots.call(&"write_slot", 0, _data(LATE, "l3_late_arena", {"ledger": "{\"slot\": 0}"}))


func _autosave_text(slots: Node) -> String:
	return FileAccess.get_file_as_string(slots.call(&"slot_path", 0))


func _ticks(count: int) -> void:
	for i: int in range(count):
		await _tree().process_frame


func _expect_slot_1_place(data: Dictionary, when: String) -> void:
	if data.get("level") != EARLY or data.get("arena") != "l1_a1_dry_cistern" \
			or data.get("cleared") != ["l1_a1_dry_cistern"] or data.get("level_time_s") != 40.0 \
			or (data.get("checkpoint", {}) as Dictionary).get("health") != 50.0:
		fail("%s: autosave is at %s / %s, expected slot 1's place" % [when, data.get("level"), data.get("arena")])


func test_purchase_after_load_saves_the_loaded_place() -> void:
	await _tree().process_frame
	_clean()
	_bad_ideas(true)
	var skills: Node = SkillsScript.new()
	skills.set(&"save_path", SKILLS)
	_tree().root.add_child(skills)
	var slots: Node = _slots()
	_two_saves(slots)
	var before: String = _autosave_text(slots)

	if slots.call(&"load_slot", 1) != OK:
		fail("load_slot(1) failed")
	await _ticks(2)
	if _autosave_text(slots) != before:
		fail("loading without buying changed the autosave")

	Events.arena_cleared.emit(&"l1_a1_dry_cistern")
	Events.arena_cleared.emit(&"l1_a2_windmill_basin")
	if not skills.call(&"buy", &"quick_hands"):
		fail("could not buy quick_hands")
	await _ticks(2)
	var data: Dictionary = slots.call(&"read_slot", 0)
	_expect_slot_1_place(data, "after a purchase")
	var bought: String = str((data.get("files", {}) as Dictionary).get("skills", ""))
	if not bought.contains("quick_hands"):
		fail("autosave lacks the bought skill")

	BadIdeas.set_active(&"ink_only", true)
	await _ticks(2)
	data = slots.call(&"read_slot", 0)
	_expect_slot_1_place(data, "after a Bad Idea switch")
	if str((data.get("files", {}) as Dictionary).get("skills", "")) != bought:
		fail("the Bad Idea switch dropped the skill bought before it")

	_drop(slots)
	_drop(skills)
	_bad_ideas(false)
	_clean()


func test_bad_idea_switch_reaches_the_autosave_alone() -> void:
	await _tree().process_frame
	_clean()
	_bad_ideas(true)
	var slots: Node = _slots()
	_two_saves(slots)
	# A find made after the checkpoint.
	SafeSave.write_text(LEDGER, "{\"found_later\": true}")

	BadIdeas.set_active(&"ink_only", true)
	await _ticks(2)
	var data: Dictionary = slots.call(&"read_slot", 0)
	var files: Dictionary = data.get("files", {})
	if not str(files.get("bad_ideas", "")).contains("ink_only"):
		fail("autosave lacks the Bad Idea switch")
	if files.get("ledger") != "{\"slot\": 0}":
		fail("the switch changed the autosave's ledger: %s" % files.get("ledger"))
	if data.get("level") != LATE:
		fail("the switch moved the autosave to %s" % data.get("level"))

	_drop(slots)
	_bad_ideas(false)
	_clean()


func test_new_game_forgets_the_iced_tea_order() -> void:
	await _tree().process_frame
	_clean()
	var slots: Node = _slots()
	L3IcedTea.ordered_this_run = true
	slots.call(&"start_new_game")
	if L3IcedTea.ordered_this_run:
		fail("the iced tea is still ordered after NEW GAME")
	L3IcedTea.reset_run()
	_drop(slots)
	_clean()
