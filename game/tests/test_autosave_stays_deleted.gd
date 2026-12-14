extends RefCounted
## A deleted autosave stays deleted (#2367): the take-over of an older build's loose files runs on the first launch
## only. Every path here is a temp file or folder under user://; the player's own saves are never touched.

const SaveSlotsScript := preload("res://autoload/save_slots.gd")

const DIR := "user://test_autosave_stays_deleted"
const SKILLS := "user://test_asd_skills.cfg"
const PROGRESS := "user://test_asd_progress.cfg"
const LEDGER := "user://test_asd_ledger.json"
const NONE := "user://test_asd_none"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _clean() -> void:
	for p: String in [SKILLS, PROGRESS, LEDGER]:
		for q: String in [p, p + ".tmp", p + ".bak"]:
			if FileAccess.file_exists(q):
				DirAccess.remove_absolute(q)
	if DirAccess.dir_exists_absolute(DIR):
		for file: String in DirAccess.get_files_at(DIR):
			DirAccess.remove_absolute(DIR.path_join(file))
		DirAccess.remove_absolute(DIR)


## What an older build leaves behind: progress (Level 1 done), skills and the Ledger.
func _write_loose_files() -> void:
	_write(PROGRESS, "[meta]\nformat=2\n\n[level_1]\ncompleted=true\n")
	_write(SKILLS, "[skills]\nformat=1\n")
	_write(LEDGER, "{}")


func _write(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


## One launch of the game: a new SaveSlots on the temp paths runs the launch step.
func _launch() -> Node:
	var s: Node = SaveSlotsScript.new()
	s.set(&"dir", DIR)
	s.set(&"file_paths", {"skills": SKILLS, "progress": PROGRESS, "ledger": LEDGER, "feats": NONE, "bad_ideas": NONE,
			"codex": NONE})
	s.call(&"migrate_once")
	return s


func _relaunch(slots: Node) -> Node:
	slots.free()
	return _launch()


func test_first_launch_takes_over_and_a_deleted_autosave_stays_deleted() -> void:
	_clean()
	_write_loose_files()
	var slots: Node = _launch()
	if slots.call(&"is_empty", 0):
		fail("first launch did not build the autosave from the loose files")
	slots.call(&"delete_slot", 0)
	slots = _relaunch(slots)
	if not slots.call(&"is_empty", 0):
		fail("the deleted autosave came back on the next launch")
	if slots.call(&"newest_slot") != -1:
		fail("CONTINUE has a save to take although the only one was deleted")
	slots.free()
	_clean()


func test_an_autosave_already_there_stays_deleted_too() -> void:
	_clean()
	_write_loose_files()
	var seed: Node = SaveSlotsScript.new()
	seed.set(&"dir", DIR)
	seed.call(&"write_slot", 0, {"format": 1, "level": "res://levels/level1/level_1.tscn", "files": {}})
	seed.free()
	var slots: Node = _launch()
	slots.call(&"delete_slot", 0)
	slots = _relaunch(slots)
	if not slots.call(&"is_empty", 0):
		fail("an autosave from before the first check came back after deleting it")
	slots.free()
	_clean()


func test_a_first_launch_with_nothing_to_take_over_is_the_only_check() -> void:
	_clean()
	var slots: Node = _launch()
	if not slots.call(&"is_empty", 0):
		fail("wrote an autosave from nothing")
	_write_loose_files()  # this build's own files, written by playing
	slots = _relaunch(slots)
	if not slots.call(&"is_empty", 0):
		fail("a later launch still took the loose files over")
	slots.free()
	_clean()
