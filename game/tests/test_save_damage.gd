extends RefCounted
## Damaged or half-written saves (#1243): Ledger, Progress, FeatTracker and BadIdeas load a legal state,
## and a normal save leaves no `.tmp` behind. Headless test paths only.

const LedgerScript := preload("res://autoload/ledger.gd")
const ProgressScript := preload("res://player/progress.gd")
const FeatScript := preload("res://player/feats/feat_tracker.gd")
const BadScript := preload("res://systems/bad_ideas/bad_ideas.gd")

const LEDGER := "user://test_sd_ledger.json"
const PROGRESS := "user://test_sd_progress.cfg"
const FEATS := "user://test_sd_feats.cfg"
const BAD := "user://test_sd_bad.json"

const GARBAGE: Array[String] = [
	"", "   ", "garbage ((( ]]", "[1,2,3]", "42",
	"{\"version\": 1, \"levels\": {\"level_1\": {\"salv",
	"{\"version\": 99, \"levels\": {\"level_1\": {\"salvage\": [\"a\"]}}}",
]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _write(path: String, text: String) -> void:
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _rm(path: String) -> void:
	for p: String in [path, path + ".tmp", path + ".bak"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


func _no_tmp(path: String, who: String) -> void:
	if FileAccess.file_exists(path + ".tmp"):
		fail("%s left a .tmp file" % who)
	if not FileAccess.file_exists(path):
		fail("%s wrote no save" % who)


func _ledger() -> Node:
	var l: Node = LedgerScript.new()
	l.set("save_path", LEDGER)
	l.set("autosave", false)
	return l


func test_ledger_damaged_files_load_empty() -> void:
	for text: String in GARBAGE:
		_write(LEDGER, text)
		var l: Node = _ledger()
		l.call("load_ledger")
		if int((l.call("get_level", &"level_1") as Dictionary)["salvage"]) != 0:
			fail("ledger kept data from damaged file: %s" % text)
		l.free()
	_rm(LEDGER)


func test_ledger_keeps_readable_parts_and_clamps() -> void:
	var salvage: Array = []
	for i in 40:
		salvage.append("s%d" % i)
	var data: Dictionary = {"version": 1, "levels": {
		"level_1": {"salvage": "oops", "remnants": ["r1", "r2"], "secrets": {"a": false, "b": true, "c": false, "d": false}},
		"level_2": {"salvage": salvage, "remnants": ["a", "b", "c", "d", "e", "f", "g"]},
		"level_9": {"salvage": ["x"]},
		"bogus": 5,
	}}
	_write(LEDGER, JSON.stringify(data))
	var l: Node = _ledger()
	l.call("load_ledger")
	var one: Dictionary = l.call("get_level", &"level_1")
	if int(one["remnants"]) != 2 or int(one["salvage"]) != 0:
		fail("level_1 should keep its remnants and drop the bad salvage list")
	if int(one["secrets"]) != 3:
		fail("secrets must clamp to 3, got %d" % int(one["secrets"]))
	var two: Dictionary = l.call("get_level", &"level_2")
	if int(two["salvage"]) != 12 or int(two["remnants"]) != 5:
		fail("counts must clamp to level 2's 12 and 5, got %d / %d" % [int(two["salvage"]), int(two["remnants"])])
	if int((l.call("get_level", &"level_9") as Dictionary)["salvage"]) != 0:
		fail("level beyond level_5 must be dropped")
	l.free()
	_rm(LEDGER)


func test_ledger_save_leaves_no_tmp() -> void:
	_rm(LEDGER)
	var l: Node = _ledger()
	l.call("report_salvage", &"level_1", &"p1")
	if not bool(l.call("save_ledger")):
		fail("ledger save failed")
	_no_tmp(LEDGER, "Ledger")
	var again: Node = _ledger()
	again.call("load_ledger")
	if int((again.call("get_level", &"level_1") as Dictionary)["salvage"]) != 1:
		fail("ledger did not round-trip")
	l.free()
	again.free()
	_rm(LEDGER)


func test_progress_damaged_files_and_order() -> void:
	for text: String in ["", "[level_1\ncompleted=tru ((", "garbage", "[level_1]\ncompleted=\"yes\"\n",
			"[level_3]\ncompleted=true\nbest_time=5.0\n[level_9]\ncompleted=true\n"]:
		_write(PROGRESS, text)
		var p: Progress = ProgressScript.new(PROGRESS)
		if p.is_completed(&"level_1") or not p.is_unlocked(&"level_1") or p.is_unlocked(&"level_2"):
			fail("progress not a fresh start for: %s" % text)
		Events.level_completed.disconnect(p._on_level_completed)
	_write(PROGRESS, "[meta]\nformat=2\n[level_1]\ncompleted=true\nbest_time=9.0\n[level_3]\ncompleted=true\n")
	var q: Progress = ProgressScript.new(PROGRESS)
	if not q.is_completed(&"level_1") or q.is_unlocked(&"level_3") or not q.is_unlocked(&"level_2"):
		fail("progress must not unlock level_3 while level_2 isn't completed")
	Events.level_completed.emit(&"level_2", 20.0)
	if not q.is_completed(&"level_2"):
		fail("progress did not record level_2")
	_no_tmp(PROGRESS, "Progress")
	Events.level_completed.disconnect(q._on_level_completed)
	_rm(PROGRESS)


func test_feats_damaged_files() -> void:
	for text: String in ["", "[feats\ndone=[ ((", "garbage", "[feats]\ndone=5\n", "[feats]\ndone=[1, 2.5, null]\n"]:
		_write(FEATS, text)
		var t: Node = FeatScript.new()
		t.set("save_path", FEATS)
		t.call("_load")
		if not (t.get("_done") as Dictionary).is_empty():
			fail("feats not empty for: %s" % text)
		t.free()
	var t2: Node = FeatScript.new()
	t2.set("save_path", FEATS)
	(t2.get("_done") as Dictionary)[&"level_1"] = true
	t2.call("_save")
	_no_tmp(FEATS, "FeatTracker")
	var t3: Node = FeatScript.new()
	t3.set("save_path", FEATS)
	t3.call("_load")
	if not (t3.get("_done") as Dictionary).has(&"level_1"):
		fail("feats did not round-trip")
	t2.free()
	t3.free()
	_rm(FEATS)


func test_bad_ideas_damaged_files() -> void:
	var cases: Array[String] = GARBAGE.duplicate()
	cases.append("{\"contraband\": 5, \"active\": \"x\"}")
	cases.append("{\"contraband\": [\"level_1:a\", {}, 3], \"active\": [\"pinata_dead\"]}")
	for text: String in cases:
		_write(BAD, text)
		var b: Node = BadScript.new()
		b.set("save_path", BAD)
		b.set("autosave", false)
		b.call("load_state")
		for key: Variant in (b.call("contraband_found") as Array):
			if not key is String:
				fail("non-string contraband key kept")
		b.free()
	var good: Node = BadScript.new()
	good.set("save_path", BAD)
	good.set("autosave", false)
	good.call("on_contraband", &"level_1", &"a")
	if not bool(good.call("save_state")):
		fail("bad ideas save failed")
	_no_tmp(BAD, "BadIdeas")
	good.free()
	_rm(BAD)
