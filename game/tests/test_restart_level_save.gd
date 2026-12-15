extends RefCounted
## #2399: a confirmed RESTART LEVEL writes the autosave as a fresh start of that level once the reloaded level is
## up, so CONTINUE no longer brings back the old checkpoint. Autosave off writes nothing, a replay from LEVEL
## SELECT keeps CONTINUE where it was, and a level start without a restart writes nothing, as before.
## Every path is a temp file under user://.

const SaveSlotsScript := preload("res://autoload/save_slots.gd")

const DIR := "user://test_restart_level_save"
const SKILLS := "user://test_rls_skills.cfg"
const PROGRESS := "user://test_rls_progress.cfg"
const LEDGER := "user://test_rls_ledger.json"
const FEATS := "user://test_rls_feats.cfg"
const BAD := "user://test_rls_bad.json"
const CODEX := "user://test_rls_codex.cfg"
const L1 := "res://levels/level1/level_1.tscn"
const L3 := "res://levels/level3/level_3.tscn"

var _failed: Array[String] = []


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


## A SaveSlots on temp paths with autosave on that never changes scene, and an autosave at `level` with a
## cleared arena and a checkpoint.
func _slots_with_autosave(level: String) -> Node:
	_clean()
	var s: Node = SaveSlotsScript.new()
	s.set(&"dir", DIR)
	s.set(&"file_paths", {"skills": SKILLS, "progress": PROGRESS, "ledger": LEDGER, "feats": FEATS, "bad_ideas": BAD,
			"codex": CODEX})
	s.set(&"reload_systems", func() -> void: pass)
	s.set(&"change_scene", func(_path: String) -> Error: return OK)
	s.set(&"autosave_enabled", true)
	_tree().root.add_child(s)
	s.call(&"write_slot", 0, _old_run(level))
	return s


func _old_run(level: String) -> Dictionary:
	return {"format": 1, "level": level, "arena": "a2", "cleared": ["a1"], "checkpoint": {"health": 40.0},
			"play_time_s": 900.0, "level_time_s": 300.0, "files": {}}


## The level at `path` has just been (re)loaded: what `_on_scene_changed` sets, then its deferred level start.
func _level_start(slots: Node, path: String) -> void:
	slots.set(&"level_path", path)
	slots.set(&"arena_id", "")
	(slots.get(&"cleared") as Array).clear()
	slots.set(&"checkpoint", {})
	slots.call(&"_capture_level_start")


func _autosave(slots: Node) -> Dictionary:
	return slots.call(&"read_slot", 0)


func _end(slots: Node) -> void:
	slots.get_parent().remove_child(slots)
	slots.free()
	_clean()


func test_restart_level_writes_a_fresh_start_of_the_level() -> void:
	var slots: Node = _slots_with_autosave(L1)
	slots.call(&"mark_restart")
	_level_start(slots, L1)
	var data: Dictionary = _autosave(slots)
	if data.get("level") != L1:
		fail("after RESTART LEVEL the autosave should stay on %s, got %s" % [L1, data.get("level")])
	if data.get("arena") != "" or not (data.get("cleared", ["?"]) as Array).is_empty() \
			or not (data.get("checkpoint", {"?": 0}) as Dictionary).is_empty():
		fail("after RESTART LEVEL the autosave still holds the old run: arena %s, cleared %s, checkpoint %s" % [
				data.get("arena"), data.get("cleared"), data.get("checkpoint")])
	if float(data.get("level_time_s", -1.0)) != 0.0:
		fail("after RESTART LEVEL the level clock should be 0, got %s" % data.get("level_time_s"))
	# One restart writes once: the next plain level start leaves the autosave alone.
	slots.call(&"write_slot", 0, _old_run(L1))
	_level_start(slots, L1)
	if _autosave(slots).get("arena") != "a2":
		fail("the restart flag stayed set and rewrote the autosave on a later level start")
	_end(slots)


func test_a_level_start_without_a_restart_keeps_the_autosave() -> void:
	var slots: Node = _slots_with_autosave(L1)
	_level_start(slots, L1)
	var data: Dictionary = _autosave(slots)
	if data.get("arena") != "a2" or data.get("cleared") != ["a1"]:
		fail("a level start with no RESTART LEVEL changed the autosave: %s / %s" % [data.get("arena"),
				data.get("cleared")])
	_end(slots)


func test_a_restart_in_a_replay_keeps_continue_where_it_was() -> void:
	var slots: Node = _slots_with_autosave(L3)
	slots.call(&"choose_level", L1)
	slots.call(&"mark_restart")
	_level_start(slots, L1)
	var data: Dictionary = _autosave(slots)
	if data.get("level") != L3 or data.get("arena") != "a2" or data.get("cleared") != ["a1"]:
		fail("restarting a replayed Level 1 moved CONTINUE: %s / %s / %s" % [data.get("level"), data.get("arena"),
				data.get("cleared")])
	_end(slots)


func test_a_restart_with_autosave_off_writes_nothing() -> void:
	var slots: Node = _slots_with_autosave(L1)
	slots.set(&"autosave_enabled", false)
	slots.call(&"mark_restart")
	_level_start(slots, L1)
	if _autosave(slots).get("arena") != "a2":
		fail("autosave is off, but RESTART LEVEL rewrote the autosave")
	_end(slots)
