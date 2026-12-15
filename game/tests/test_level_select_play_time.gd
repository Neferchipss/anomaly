extends RefCounted
## Playing on from LEVEL SELECT keeps the save's total play time (#2391): after a relaunch the running clock
## is 0, and `choose_level` on the autosave's own level (or a later one) takes the saved total first, so the
## next autosave adds to it. A replay of an earlier level keeps the autosave's clock as before (#2346).
## Every path is a temp file under user://.

const SaveSlotsScript := preload("res://autoload/save_slots.gd")

const DIR := "user://test_level_select_play_time"
const SKILLS := "user://test_lspt_skills.cfg"
const PROGRESS := "user://test_lspt_progress.cfg"
const LEDGER := "user://test_lspt_ledger.json"
const FEATS := "user://test_lspt_feats.cfg"
const BAD := "user://test_lspt_bad.json"
const CODEX := "user://test_lspt_codex.cfg"
const L1 := "res://levels/level1/level_1.tscn"
const L3 := "res://levels/level3/level_3.tscn"
const SAVED_S := 5000.0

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


## A SaveSlots on temp paths with autosave on that never changes scene, as just after a launch: no level,
## running clock at 0, and an autosave at Level 3 with 5000 s played.
func _launched() -> Node:
	_clean()
	var s: Node = SaveSlotsScript.new()
	s.set(&"dir", DIR)
	s.set(&"file_paths", {"skills": SKILLS, "progress": PROGRESS, "ledger": LEDGER, "feats": FEATS, "bad_ideas": BAD,
			"codex": CODEX})
	s.set(&"reload_systems", func() -> void: pass)
	s.set(&"change_scene", func(_path: String) -> Error: return OK)
	s.set(&"autosave_enabled", true)
	_tree().root.add_child(s)
	s.call(&"write_slot", 0, {"format": 1, "level": L3, "arena": "l3_a2_overpass_plaza",
			"cleared": ["l3_a1_slanted_bazaar"], "checkpoint": {"health": 50.0}, "play_time_s": SAVED_S,
			"level_time_s": 400.0, "files": {}})
	s.set(&"play_time_s", 0.0)
	return s


## Stands in `path` as the scene change would, then writes the autosave the way an arena clear does.
func _play_and_autosave(slots: Node, path: String) -> void:
	slots.set(&"level_path", path)
	slots.set(&"arena_id", "")
	(slots.get(&"cleared") as Array).clear()
	slots.set(&"checkpoint", {})
	slots.call(&"_autosave")


func _end(slots: Node) -> void:
	slots.get_parent().remove_child(slots)
	slots.free()
	_clean()


func test_playing_on_from_level_select_keeps_the_total_play_time() -> void:
	var slots: Node = _launched()
	slots.call(&"choose_level", L3)
	if float(slots.get(&"play_time_s")) < SAVED_S:
		fail("after choosing the autosave's own level the running clock is %s s, expected at least %s" % [
				slots.get(&"play_time_s"), SAVED_S])
	slots.set(&"play_time_s", float(slots.get(&"play_time_s")) + 30.0)
	_play_and_autosave(slots, L3)
	var stored: float = float((slots.call(&"read_slot", 0) as Dictionary).get("play_time_s", 0.0))
	if stored < SAVED_S + 30.0:
		fail("the autosave written after playing on holds %s s, expected at least %s" % [stored, SAVED_S + 30.0])
	_end(slots)


func test_a_longer_running_clock_is_not_turned_back() -> void:
	var slots: Node = _launched()
	slots.set(&"play_time_s", SAVED_S + 600.0)
	slots.call(&"choose_level", L3)
	if float(slots.get(&"play_time_s")) != SAVED_S + 600.0:
		fail("choose_level turned the running clock back to %s s" % slots.get(&"play_time_s"))
	_end(slots)


func test_a_replay_still_keeps_the_autosaves_clock() -> void:
	var slots: Node = _launched()
	slots.call(&"choose_level", L1)
	if float(slots.get(&"play_time_s")) != 0.0:
		fail("a replay of an earlier level changed the running clock to %s s" % slots.get(&"play_time_s"))
	_play_and_autosave(slots, L1)
	var data: Dictionary = slots.call(&"read_slot", 0)
	if data.get("level") != L3 or float(data.get("play_time_s", 0.0)) != SAVED_S:
		fail("a replay changed the autosave: %s / %s s" % [data.get("level"), data.get("play_time_s")])
	_end(slots)
