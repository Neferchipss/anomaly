extends RefCounted
## Replaying an earlier level from LEVEL SELECT keeps CONTINUE where it was (#2346): the autosave keeps its level,
## arena, checkpoint and clocks and only takes the new files. NEW GAME, a load, another row or moving past the
## autosave's level end the replay. Every path is a temp file under user://.

const SaveSlotsScript := preload("res://autoload/save_slots.gd")
const MainMenuScene := preload("res://ui/menu/main_menu.tscn")

const DIR := "user://test_replay_keeps"
const SKILLS := "user://test_rk_skills.cfg"
const PROGRESS := "user://test_rk_progress.cfg"
const LEDGER := "user://test_rk_ledger.json"
const FEATS := "user://test_rk_feats.cfg"
const BAD := "user://test_rk_bad.json"
const CODEX := "user://test_rk_codex.cfg"
const L1 := "res://levels/level1/level_1.tscn"
const L2 := "res://levels/level2/level_2.tscn"
const L3 := "res://levels/level3/level_3.tscn"
const BOSS_ID := &"boss"

var _failed: Array[String] = []
var _muted: Array[Array] = []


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


## The real Skills hears the same Events; mute it so this test's arenas pay nothing into its save.
func _mute_real_skills(muted: bool) -> void:
	var real: Node = _tree().root.get_node_or_null(^"Skills")
	if real == null:
		return
	if not muted:
		for pair: Array in _muted:
			(pair[0] as Signal).connect(pair[1])
		_muted.clear()
		return
	for pair: Array in [[Events.arena_started, &"_on_arena_started"], [Events.arena_cleared, &"_on_arena_cleared"]]:
		var handler := Callable(real, pair[1])
		if (pair[0] as Signal).is_connected(handler):
			(pair[0] as Signal).disconnect(handler)
			_muted.append([pair[0], handler])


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


func _ticks(count: int) -> void:
	for i: int in range(count):
		await _tree().process_frame


func _data(level: String, arena: String) -> Dictionary:
	return {"format": 1, "level": level, "arena": arena, "cleared": ["l3_a1_slanted_bazaar"],
			"checkpoint": {"health": 50.0}, "play_time_s": 5000.0, "level_time_s": 400.0,
			"files": {"ledger": "{\"old\": true}"}}


## A player at Level 3 arena 2 with no manual save.
func _at_level_3(slots: Node) -> void:
	slots.call(&"write_slot", 0, _data(L3, "l3_a2_overpass_plaza"))


## Presses the level's row on the title's LEVEL SELECT, then stands in that level as the scene change would.
func _choose_row(slots: Node, index: int, path: String) -> void:
	var menu: Control = MainMenuScene.instantiate() as Control
	menu.set("save_slots", slots)
	menu.set("allow_scene_change", false)
	_tree().root.add_child(menu)
	await _ticks(1)
	var row: Node = menu.find_child("LevelRow_%d" % (index + 1), true, false)
	if row == null:
		fail("no level row %d" % (index + 1))
	else:
		row.emit_signal(&"pressed")
	_drop(menu)
	_enter(slots, path)


func _enter(slots: Node, path: String) -> void:
	slots.set(&"level_path", path)
	slots.set(&"arena_id", "")
	(slots.get(&"cleared") as Array).clear()
	slots.set(&"checkpoint", {})


func _play_arena(id: StringName) -> void:
	Events.arena_started.emit(id)
	await _ticks(2)
	Events.arena_cleared.emit(id)
	await _ticks(2)


## The handler itself: the real Progress and Ledger must not record a level this test never played.
func _complete(slots: Node, level_id: StringName) -> void:
	slots.call(&"_on_level_completed", level_id, 60.0)
	await _ticks(2)


func _expect_place(slots: Node, level: String, arena: String, when: String) -> void:
	var data: Dictionary = slots.call(&"read_slot", 0)
	if data.get("level") != level or data.get("arena") != arena:
		fail("%s: autosave is at %s / %s, expected %s / %s" % [when, data.get("level"), data.get("arena"), level, arena])


func _expect_kept(slots: Node, when: String) -> void:
	_expect_place(slots, L3, "l3_a2_overpass_plaza", when)
	var data: Dictionary = slots.call(&"read_slot", 0)
	if data.get("cleared") != ["l3_a1_slanted_bazaar"] \
			or (data.get("checkpoint", {}) as Dictionary) != {"health": 50.0} \
			or data.get("play_time_s") != 5000.0 or data.get("level_time_s") != 400.0:
		fail("%s: cleared, checkpoint or clocks changed: %s %s %s %s" % [when, data.get("cleared"),
				data.get("checkpoint"), data.get("play_time_s"), data.get("level_time_s")])


func _begin() -> Node:
	await _tree().process_frame
	_clean()
	_mute_real_skills(true)
	return _slots()


func _end(slots: Node) -> void:
	_drop(slots)
	_mute_real_skills(false)
	_clean()


func test_replaying_level_1_keeps_the_level_3_checkpoint() -> void:
	var slots: Node = await _begin()
	_at_level_3(slots)
	await _choose_row(slots, 0, L1)

	Events.arena_started.emit(&"l1_a1_dry_cistern")
	await _ticks(2)
	_expect_kept(slots, "arena start in the replay")
	SafeSave.write_text(LEDGER, "{\"found_in_replay\": true}")
	Events.arena_cleared.emit(&"l1_a1_dry_cistern")
	await _ticks(2)
	_expect_kept(slots, "arena clear in the replay")
	if not str((slots.call(&"read_slot", 0) as Dictionary).get("files", {}).get("ledger", "")).contains("found_in_replay"):
		fail("the replay's Ledger did not reach the autosave")

	await _complete(slots, &"level_1")
	_expect_kept(slots, "replay level complete")
	_end(slots)


func test_replay_ends_past_the_autosaves_level() -> void:
	var slots: Node = await _begin()
	_at_level_3(slots)
	await _choose_row(slots, 1, L2)
	await _complete(slots, &"level_2")
	_expect_kept(slots, "Level 2 complete leads into the autosave's level")
	_enter(slots, L3)
	await _play_arena(&"l3_a1_slanted_bazaar")
	_expect_kept(slots, "an arena of the autosave's level, still the replay")
	await _complete(slots, &"level_3")
	_expect_place(slots, slots.call(&"level_scene", BOSS_ID), "", "past the autosave's level")
	_end(slots)


func test_new_game_load_and_own_level_write_as_before() -> void:
	var slots: Node = await _begin()
	_at_level_3(slots)
	await _choose_row(slots, 0, L1)
	slots.call(&"start_new_game")
	_enter(slots, L1)
	await _play_arena(&"l1_a1_dry_cistern")
	_expect_place(slots, L1, "l1_a1_dry_cistern", "after NEW GAME")

	_at_level_3(slots)
	slots.call(&"write_slot", 1, _data(L2, "l2_saved_arena"))
	for slot: int in [0, 1]:
		_at_level_3(slots)
		await _choose_row(slots, 0, L1)
		slots.call(&"load_slot", slot)
		var path: String = L3 if slot == 0 else L2
		_enter(slots, path)
		await _play_arena(&"arena_after_load")
		_expect_place(slots, path, "arena_after_load", "after loading slot %d" % slot)

	_at_level_3(slots)
	await _choose_row(slots, 0, L1)
	await _choose_row(slots, 2, L3)
	await _play_arena(&"l3_a1_slanted_bazaar")
	_expect_place(slots, L3, "l3_a1_slanted_bazaar", "choosing the autosave's own level")
	_end(slots)


func test_save_game_in_a_replay_saves_the_replay() -> void:
	var slots: Node = await _begin()
	_at_level_3(slots)
	await _choose_row(slots, 0, L1)
	await _play_arena(&"l1_a1_dry_cistern")
	slots.call(&"save_manual", 1)
	var data: Dictionary = slots.call(&"read_slot", 1)
	if data.get("level") != L1 or data.get("arena") != "l1_a1_dry_cistern":
		fail("SAVE GAME in a replay wrote %s / %s" % [data.get("level"), data.get("arena")])
	_end(slots)
