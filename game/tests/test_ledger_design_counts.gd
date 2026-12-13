extends RefCounted
## #1325: holds the Ledger to DESIGN.md's fun layer (D-006) across all five levels.
## Counts what each level holds (12 Salvage props, 5 Remnants, 2 Secrets), then checks the one-point rule
## through the real Ledger on a temporary save: Salvage 9 pays nothing and 10 pays 1; Remnants 2 pays nothing
## and 3 pays 1; the open Secret pays 1; a second Mark in the same level pays 0; Borrowed Time (Mercy on)
## pays nothing and records no Marks.

const LedgerScript := preload("res://autoload/ledger.gd")
const SkillsScript := preload("res://autoload/skills.gd")
const BreakableScript := preload("res://systems/breakable/breakable.gd")
const RemnantScript := preload("res://pickups/remnant/remnant_pickup.gd")
const PocketScript := preload("res://systems/secret/secret_pocket.gd")

const TEST_LEDGER := "user://test_ledger_design_counts_ledger.json"
const TEST_SKILLS := "user://test_ledger_design_counts_skills.cfg"
const TEST_PROGRESS := "user://test_ledger_design_counts_progress.cfg"
const L1 := &"level_1"
const L2 := &"level_2"
const L3 := &"level_3"

const DESIGN_SALVAGE := 12
const DESIGN_REMNANTS := 5
const DESIGN_SECRETS := 2
const LEVELS := {
	&"level_1": "res://levels/level1/level_1.tscn",
	&"level_2": "res://levels/level2/level_2.tscn",
	&"level_3": "res://levels/level3/level_3.tscn",
	&"level_4": "res://levels/level4/level_4.tscn",
	&"level_5": "res://levels/level5/level_5.tscn",
}

## A level whose measured count differs from DESIGN.md. Key = level id, value = { count name: measured, "reason": why }.
## Each entry must match what the level holds right now (a stale entry fails the test).
const KNOWN_OFF := {
	&"level_1": {
		"salvage": 19,
		"secrets": 3,
		"reason": "#1509: Level 1 took the Rigger's Gap and Crusher Pit Ledger items; #1517 sets the new per-level totals",
	},
	&"level_2": {
		"salvage": 3,
		"remnants": 3,
		"secrets": 0,
		"reason": "#1510: Level 2 holds only what its three arenas held; #1517 sets the new per-level totals",
	},
	&"level_3": {
		"salvage": 4,
		"remnants": 0,
		"secrets": 0,
		"reason": "#1511 regrouped Level 3 (Rampart, Yard, Foundry); only the three arenas' Ledger props came with it, #1517 gives the new levels their totals",
	},
}

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _all(node: Node, out: Array, type_script: Script) -> void:
	if node.get_script() == type_script:
		out.append(node)
	for child: Node in node.get_children():
		_all(child, out, type_script)


func _load_level(path: String) -> Node3D:
	var level: Node3D = (load(path) as PackedScene).instantiate() as Node3D
	_tree().root.add_child(level)
	_tree().current_scene = level
	for i: int in 3:
		await _tree().physics_frame
	return level


func _free_level(level: Node3D) -> void:
	_tree().root.remove_child(level)
	_tree().current_scene = null
	level.free()


func test_each_level_holds_the_design_counts_or_a_known_off_entry() -> void:
	var design := {"salvage": DESIGN_SALVAGE, "remnants": DESIGN_REMNANTS, "secrets": DESIGN_SECRETS}
	for level_id: StringName in LEVELS:
		var level: Node3D = await _load_level(LEVELS[level_id])
		var props: Array = []
		_all(level, props, BreakableScript)
		var salvage: int = props.filter(func(p: Node) -> bool: return p.marked).size()
		var remnants: Array = []
		_all(level, remnants, RemnantScript)
		var pockets: Array = []
		_all(level, pockets, PocketScript)
		var measured := {"salvage": salvage, "remnants": remnants.size(), "secrets": pockets.size()}
		_free_level(level)

		var off: Dictionary = KNOWN_OFF.get(level_id, {})
		for key: String in ["salvage", "remnants", "secrets"]:
			var want: int = int(design[key])
			if off.has(key):
				want = int(off[key])
				if int(measured[key]) != want:
					fail("%s KNOWN_OFF says %s = %d but the level holds %d; update the entry" % [level_id, key, want, measured[key]])
			elif int(measured[key]) != want:
				fail("%s holds %d %s, the design says %d and it is not in KNOWN_OFF" % [level_id, measured[key], key, want])


func test_salvage_9_pays_nothing_and_10_pays_one_point() -> void:
	var rig: Dictionary = await _rig()
	var ledger: Node = rig["ledger"]
	var skills: Node = rig["skills"]
	for i: int in 9:
		ledger.call("report_salvage", L1, StringName("s%d" % i))
	if _mark(ledger, L1, "salvage") or skills.call("points_earned") != 0:
		fail("Salvage 9 must not complete a Mark or pay")
	ledger.call("report_salvage", L1, &"s9")
	if not _mark(ledger, L1, "salvage"):
		fail("Salvage 10 should complete the Salvage Mark")
	if skills.call("points_earned") != 1:
		fail("Salvage 10 should pay exactly 1 point, paid %d" % skills.call("points_earned"))
	await _drop(rig)


func test_remnants_2_pays_nothing_and_3_pays_one_point() -> void:
	var rig: Dictionary = await _rig()
	var ledger: Node = rig["ledger"]
	var skills: Node = rig["skills"]
	ledger.call("report_remnant", L1, &"r0")
	ledger.call("report_remnant", L1, &"r1")
	if _mark(ledger, L1, "remnants") or skills.call("points_earned") != 0:
		fail("Remnants 2 must not complete a Mark or pay")
	ledger.call("report_remnant", L1, &"r2")
	if not _mark(ledger, L1, "remnants"):
		fail("Remnants 3 should complete the Remnants Mark")
	if skills.call("points_earned") != 1:
		fail("Remnants 3 should pay exactly 1 point, paid %d" % skills.call("points_earned"))
	await _drop(rig)


func test_the_open_secret_pays_one_point_and_a_tool_secret_does_not() -> void:
	var rig: Dictionary = await _rig()
	var ledger: Node = rig["ledger"]
	var skills: Node = rig["skills"]
	ledger.call("report_secret", L3, &"l3_tool", true)
	if _mark(ledger, L3, "secret") or skills.call("points_earned") != 0:
		fail("a tool-gated Secret must not complete the Secret Mark or pay")
	ledger.call("report_secret", L3, &"l3_open", false)
	if not _mark(ledger, L3, "secret"):
		fail("the open Secret should complete the Secret Mark")
	if skills.call("points_earned") != 1:
		fail("the open Secret should pay exactly 1 point, paid %d" % skills.call("points_earned"))
	await _drop(rig)


func test_the_first_mark_pays_and_a_second_pays_in_levels_1_and_2() -> void:
	var rig: Dictionary = await _rig()
	var ledger: Node = rig["ledger"]
	var skills: Node = rig["skills"]
	for i: int in 10:
		ledger.call("report_salvage", L1, StringName("s%d" % i))
	if skills.call("points_earned") != 1:
		fail("Salvage Mark should pay 1, paid %d" % skills.call("points_earned"))
	for i: int in 3:
		ledger.call("report_remnant", L1, StringName("r%d" % i))
	ledger.call("report_secret", L1, &"l1_open", false)
	if not (_mark(ledger, L1, "remnants") and _mark(ledger, L1, "secret")):
		fail("the second and third Marks should still complete")
	# #1507: level 1's second Mark pays 1 more, its third pays 0
	if skills.call("points_earned") != 2:
		fail("level 1 pays 1 for its first Mark and 1 for its second, paid %d in all" % skills.call("points_earned"))
	# the next level's first Mark pays its own point
	ledger.call("report_secret", L2, &"l2_open", false)
	if skills.call("points_earned") != 3:
		fail("level 2's first Mark should pay its own point, total %d" % skills.call("points_earned"))
	ledger.call("report_salvage", L2, &"s0")
	for i: int in 9:
		ledger.call("report_salvage", L2, StringName("t%d" % i))
	if skills.call("points_earned") != 4:
		fail("level 2's second Mark should pay 1 more, total %d" % skills.call("points_earned"))
	# level 3 pays only its first Mark (1); a second there pays 0
	ledger.call("report_secret", L3, &"l3_open", false)
	ledger.call("report_remnant", L3, &"r0")
	ledger.call("report_remnant", L3, &"r1")
	ledger.call("report_remnant", L3, &"r2")
	if skills.call("points_earned") != 5:
		fail("level 3 pays 1 for its first Mark and nothing for its second, total %d" % skills.call("points_earned"))
	await _drop(rig)


func test_borrowed_time_pays_nothing_and_records_no_marks() -> void:
	var bi: Node = _tree().root.get_node(^"BadIdeas")
	bi.set("autosave", false)
	bi.call("reset")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PROGRESS))
	var progress := Progress.new(TEST_PROGRESS)
	Events.level_completed.emit(L1, 12.0)
	bi.set("progress", progress)
	bi.call("set_level", L1)
	for i: int in 4: # every idea unlocked, Hot Volley (a Mercy idea) among them
		bi.call("on_contraband", L1, StringName("c%d" % i))
	var rig: Dictionary = await _rig()
	var ledger: Node = rig["ledger"]
	var skills: Node = rig["skills"]
	bi.call("set_active", &"hot_volley", true)
	if not bi.call("borrowed_time"):
		fail("Borrowed Time should be on with Hot Volley active on a finished level")
	for i: int in 10:
		ledger.call("report_salvage", L1, StringName("s%d" % i))
	for i: int in 3:
		ledger.call("report_remnant", L1, StringName("r%d" % i))
	ledger.call("report_secret", L1, &"l1_open", false)
	if skills.call("points_earned") != 0:
		fail("Borrowed Time run paid %d points" % skills.call("points_earned"))
	for mark: String in ["salvage", "remnants", "secret"]:
		if _mark(ledger, L1, mark):
			fail("Borrowed Time run recorded the %s Mark" % mark)
	if bool((ledger.call("get_level", L1) as Dictionary)["mark_done"]):
		fail("Borrowed Time run set a first Mark")
	bi.call("set_active", &"hot_volley", false)
	bi.call("reset")
	bi.set("progress", null)
	bi.set("level_id", &"")
	bi.set("autosave", true)
	bi.call("set_level", &"")
	await _drop(rig)


func _mark(ledger: Node, level_id: StringName, mark: String) -> bool:
	return bool((ledger.call("get_level", level_id) as Dictionary)["marks"][mark])


## A temporary Ledger and Skills, both writing to test files. The real Skills stops listening to
## ledger_first_mark meanwhile, so its headless save is not touched.
func _rig() -> Dictionary:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_LEDGER))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SKILLS))
	_mute_real_skills(true)
	var ledger: Node = LedgerScript.new()
	ledger.set("save_path", TEST_LEDGER)
	ledger.set("autosave", false)
	var skills: Node = SkillsScript.new()
	skills.set("save_path", TEST_SKILLS)
	_tree().root.add_child(ledger)
	_tree().root.add_child(skills)
	await _tree().process_frame
	return {"ledger": ledger, "skills": skills}


func _drop(rig: Dictionary) -> void:
	var ledger: Node = rig["ledger"]
	var skills: Node = rig["skills"]
	_tree().root.remove_child(skills)
	skills.free()
	_tree().root.remove_child(ledger)
	ledger.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_LEDGER))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SKILLS))
	_mute_real_skills(false)


func _mute_real_skills(muted: bool) -> void:
	var real: Node = _tree().root.get_node_or_null(^"Skills")
	if real == null:
		return
	var handler := Callable(real, &"_on_ledger_first_mark")
	if muted and Events.ledger_first_mark.is_connected(handler):
		Events.ledger_first_mark.disconnect(handler)
	elif not muted and not Events.ledger_first_mark.is_connected(handler):
		Events.ledger_first_mark.connect(handler)
