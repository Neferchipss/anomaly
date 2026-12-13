extends RefCounted
## Save slots (#1952): one save holds the whole campaign at a checkpoint and brings it all back; old loose
## files become the autosave once; a damaged slot shows as damaged and never crashes; NEW GAME leaves the manual
## slots alone; loading puts the player at the start of the saved arena with the earlier arenas cleared and
## their doors open, in each level. The slot list and the title work with keys and pad.
## Every path here is a temp file or folder under user://; the real autoloads never see these saves.

const SaveSlotsScript := preload("res://autoload/save_slots.gd")
const SkillsScript := preload("res://autoload/skills.gd")
const LedgerScript := preload("res://autoload/ledger.gd")
const BadScript := preload("res://systems/bad_ideas/bad_ideas.gd")
const FeatScript := preload("res://player/feats/feat_tracker.gd")
const ProgressScript := preload("res://player/progress.gd")
const PanelScene := preload("res://ui/save/save_slots_panel.tscn")
const MarkScene := preload("res://ui/hud/saved_mark.tscn")
const MainMenuScene := preload("res://ui/menu/main_menu.tscn")

const DIR := "user://test_save_slots"
const SKILLS := "user://test_ss_skills.cfg"
const PROGRESS := "user://test_ss_progress.cfg"
const LEDGER := "user://test_ss_ledger.json"
const FEATS := "user://test_ss_feats.cfg"
const BAD := "user://test_ss_bad.json"
const CODEX := "user://test_ss_codex.cfg"
const LEVELS: Array[String] = [
	"res://levels/level1/level_1.tscn", "res://levels/level2/level_2.tscn", "res://levels/level3/level_3.tscn",
]

var _failed: Array[String] = []
var _went_to: Array[String] = []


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
	for pair: Array in [[Events.arena_started, &"_on_arena_started"], [Events.arena_cleared, &"_on_arena_cleared"],
			[Events.level_completed, &"_on_level_completed"]]:
		var sig: Signal = pair[0]
		var handler := Callable(real, pair[1])
		if muted and sig.is_connected(handler):
			sig.disconnect(handler)
		elif not muted and not sig.is_connected(handler):
			sig.connect(handler)


## A SaveSlots on temp paths that never changes scene: it records where it would go.
func _slots(reload: Callable = Callable()) -> Node:
	var s: Node = SaveSlotsScript.new()
	s.set(&"dir", DIR)
	s.set(&"file_paths", {"skills": SKILLS, "progress": PROGRESS, "ledger": LEDGER, "feats": FEATS, "bad_ideas": BAD,
			"codex": CODEX})
	s.set(&"reload_systems", reload if reload.is_valid() else func() -> void: pass)
	s.set(&"change_scene", func(path: String) -> Error:
		_went_to.append(path)
		return OK)
	return s


func _skills() -> Node:
	var s: Node = SkillsScript.new()
	s.set(&"save_path", SKILLS)
	_tree().root.add_child(s)
	return s


func _drop(node: Node) -> void:
	if node == null:
		return
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	node.free()


func _ticks(count: int) -> void:
	for i: int in range(count):
		await _tree().process_frame


func _pad(node: Node, button: JoyButton) -> void:
	for pressed: bool in [true, false]:
		var ev := InputEventJoypadButton.new()
		ev.button_index = button
		ev.pressed = pressed
		node.call(&"_input", ev)


func _key_cancel(node: Node) -> void:
	var ev := InputEventAction.new()
	ev.action = &"ui_cancel"
	ev.pressed = true
	node.call(&"_unhandled_input", ev)


func test_save_change_everything_load_everything_back() -> void:
	await _tree().process_frame
	_clean()
	_mute_real_skills(true)
	var skills: Node = _skills()
	var ledger: Node = LedgerScript.new()
	ledger.set(&"save_path", LEDGER)
	ledger.call(&"load_ledger")
	var bad: Node = BadScript.new()
	bad.set(&"save_path", BAD)
	_tree().root.add_child(bad)
	var progress: Progress = ProgressScript.new(PROGRESS)
	var feats: Node = FeatScript.new()
	feats.set(&"save_path", FEATS)
	feats.set(&"skills", skills)
	_tree().root.add_child(feats)

	# Play: Level 1 done with a feat, salvage, a Bad Idea, two picks.
	for i in 6:
		ledger.call(&"report_salvage", &"level_1", StringName("s%d" % i))
	Events.arena_started.emit(&"l1_a1_dry_cistern")
	Events.arena_cleared.emit(&"l1_a1_dry_cistern")
	Events.arena_started.emit(&"l1_a2_windmill_basin")
	Events.arena_cleared.emit(&"l1_a2_windmill_basin")
	feats.call(&"_pay", &"level_1")
	Events.level_completed.emit(&"level_1", 70.0)
	bad.call(&"on_contraband", &"level_1", &"c1")
	bad.call(&"set_active", &"ink_only", true)
	skills.call(&"buy", &"quick_hands")
	var owned_saved: Array = skills.call(&"owned_ids")
	var free_saved: int = skills.call(&"points_free")
	var ledger_saved: Dictionary = ledger.call(&"get_level", &"level_1")

	var slots: Node = _slots(func() -> void:
		skills.call(&"reload")
		ledger.call(&"load_ledger")
		bad.call(&"load_state"))
	slots.set(&"level_path", LEVELS[1])
	slots.set(&"arena_id", "l2_a2_hanging_derrick")
	slots.get(&"cleared").assign(["l2_a1_crusher_pit"])
	slots.set(&"checkpoint", {"health": 61.0, "ammo": {"pistol": [9, 40]}, "rage": 0.5, "satchels": 2})
	slots.set(&"play_time_s", 754.0)
	if not slots.call(&"write_slot", 3, slots.call(&"capture")):
		fail("could not write slot 3")

	# Change everything: more salvage, another pick, Bad Idea off, Level 2 done, the feat gone, more time.
	for i in 6:
		ledger.call(&"report_salvage", &"level_1", StringName("t%d" % i))
	Events.level_completed.emit(&"level_2", 90.0)
	skills.call(&"buy", &"hang_time")
	bad.call(&"set_active", &"ink_only", false)
	_drop(feats)
	for q: String in [FEATS, FEATS + ".bak"]:
		if FileAccess.file_exists(q):
			DirAccess.remove_absolute(q)
	slots.set(&"play_time_s", 9000.0)
	slots.set(&"level_path", "")

	_went_to.clear()
	if slots.call(&"load_slot", 3) != OK:
		fail("load_slot(3) failed")
	if _went_to != [LEVELS[1]]:
		fail("load went to %s, expected Level 2" % [_went_to])
	var owned_after: Array = skills.call(&"owned_ids")
	owned_saved.sort()
	owned_after.sort()
	if owned_after != owned_saved or int(skills.call(&"points_free")) != free_saved:
		fail("skills not back: %s (%d free), saved %s (%d free)" % [owned_after, skills.call(&"points_free"),
				owned_saved, free_saved])
	if (ledger.call(&"get_level", &"level_1") as Dictionary) != ledger_saved:
		fail("Ledger not back")
	if not bool(bad.call(&"is_active", &"ink_only")):
		fail("Bad Idea switch not back")
	var progress2: Progress = ProgressScript.new(PROGRESS)
	if not progress2.is_completed(&"level_1") or progress2.is_completed(&"level_2"):
		fail("progress not back: Level 2 should not be done in the save")
	var feats2: Node = FeatScript.new()
	feats2.set(&"save_path", FEATS)
	feats2.set(&"skills", skills)
	_tree().root.add_child(feats2)
	if not (feats2.get(&"_done") as Dictionary).has(&"level_1"):
		fail("feat not back")
	if absf(float(slots.get(&"play_time_s")) - 754.0) > 0.01:
		fail("play time %.1f, expected 754" % float(slots.get(&"play_time_s")))
	var info: Dictionary = slots.call(&"slot_info", 3)
	if info["empty"] or info["damaged"] or not String(info["level_name"]).contains("Junkyard to the Street") \
			or info["arena_name"] != "Hanging Derrick" or info["play_time"] != "12:34" or info["date"] == "":
		fail("slot info wrong: %s" % info)
	var pending: Dictionary = slots.get(&"_pending")
	if pending.get("arena") != "l2_a2_hanging_derrick" or pending.get("checkpoint", {}).get("health") != 61.0:
		fail("the level would not resume at the saved arena: %s" % pending)

	for n: Node in [skills, bad, ledger, feats2, slots]:
		_drop(n)
	progress = null
	_mute_real_skills(false)
	_clean()


func test_old_loose_files_become_the_autosave_once() -> void:
	await _tree().process_frame
	_clean()
	_mute_real_skills(true)
	var progress: Progress = ProgressScript.new(PROGRESS)
	var skills: Node = _skills()
	Events.level_completed.emit(&"level_1", 50.0)  # both write their file
	var slots: Node = _slots()
	if not slots.call(&"take_over_loose_files"):
		fail("loose files were not taken over")
	var data: Dictionary = slots.call(&"read_slot", 0)
	if data.get("level") != LEVELS[1]:
		fail("taken-over save should start Level 2 (Level 1 done), got %s" % data.get("level"))
	var files: Dictionary = data.get("files", {})
	if not files.has("progress") or not files.has("skills") or str(files["progress"]) != FileAccess.get_file_as_string(PROGRESS):
		fail("taken-over save lacks the old files: %s" % files.keys())
	if slots.call(&"take_over_loose_files"):
		fail("took the loose files over twice")
	_drop(skills)
	_drop(slots)
	progress = null
	_mute_real_skills(false)
	_clean()


func test_damaged_slot_shows_damaged_and_never_loads() -> void:
	await _tree().process_frame
	_clean()
	var slots: Node = _slots()
	DirAccess.make_dir_recursive_absolute(DIR)
	var f := FileAccess.open(slots.call(&"slot_path", 2), FileAccess.WRITE)
	f.store_string("{ not json at all")
	f.close()
	if not slots.call(&"is_damaged", 2) or not (slots.call(&"slot_info", 2) as Dictionary)["damaged"]:
		fail("garbage slot should read as damaged")
	if slots.call(&"newest_slot") != -1 or slots.call(&"has_any_save"):
		fail("a damaged slot counts as a save to continue")
	_went_to.clear()
	if slots.call(&"load_slot", 2) != ERR_FILE_CORRUPT or not _went_to.is_empty():
		fail("loading a damaged slot should refuse without changing scene")

	var panel: SaveSlotsPanel = PanelScene.instantiate() as SaveSlotsPanel
	panel.save_slots = slots
	_tree().root.add_child(panel)
	await _ticks(1)
	panel.open(SaveSlotsPanel.Mode.LOAD)
	var button: Button = panel.slot_button(2)
	if button == null or not button.text.contains("DAMAGED") or not button.disabled:
		fail("damaged row should say so and be greyed: %s" % (button.text if button else "missing"))
	if not panel.delete_button(2).visible:
		fail("a damaged slot should still be deletable")
	panel.delete_button(2).pressed.emit()
	(panel.get_node("%YesButton") as Button).pressed.emit()
	if not slots.call(&"is_empty", 2):
		fail("DELETE + confirm left the damaged slot")
	_drop(panel)
	_drop(slots)
	_clean()


func test_new_game_starts_clean_and_keeps_manual_slots() -> void:
	await _tree().process_frame
	_clean()
	var reloads: Array[int] = [0]
	var slots: Node = _slots(func() -> void: reloads[0] += 1)
	for path: String in [SKILLS, PROGRESS, LEDGER]:
		SafeSave.write_text(path, "old")
	slots.set(&"level_path", LEVELS[2])
	slots.call(&"write_slot", 1, slots.call(&"capture"))
	slots.call(&"write_slot", 4, slots.call(&"capture"))
	slots.call(&"write_slot", 0, slots.call(&"capture"))
	var kept: Array[String] = [FileAccess.get_file_as_string(slots.call(&"slot_path", 1)),
			FileAccess.get_file_as_string(slots.call(&"slot_path", 4))]
	_went_to.clear()
	slots.call(&"start_new_game")
	if _went_to != [LEVELS[0]]:
		fail("NEW GAME went to %s, expected Level 1" % [_went_to])
	if reloads[0] != 1:
		fail("NEW GAME should reload the systems once, did %d" % reloads[0])
	for path: String in [SKILLS, PROGRESS, LEDGER]:
		if FileAccess.file_exists(path):
			fail("NEW GAME left %s" % path)
	if FileAccess.get_file_as_string(slots.call(&"slot_path", 1)) != kept[0] \
			or FileAccess.get_file_as_string(slots.call(&"slot_path", 4)) != kept[1]:
		fail("NEW GAME changed a manual slot")
	var auto: Dictionary = slots.call(&"read_slot", 0)
	if auto.get("level") != LEVELS[0] or not (auto.get("files", {}) as Dictionary).is_empty():
		fail("the autosave should be the new game's: %s" % auto)
	_drop(slots)
	_clean()


func test_autosave_on_entering_and_clearing_an_arena() -> void:
	await _tree().process_frame
	_clean()
	_mute_real_skills(true)
	var slots: Node = _slots()
	slots.set(&"autosave_enabled", true)
	_tree().root.add_child(slots)
	var mark: Label = MarkScene.instantiate() as Label
	mark.set(&"save_slots", slots)
	_tree().root.add_child(mark)
	await _ticks(1)
	slots.set(&"level_path", LEVELS[0])
	Events.arena_started.emit(&"l1_a1_dry_cistern")
	await _ticks(1)
	var data: Dictionary = slots.call(&"read_slot", 0)
	if data.get("arena") != "l1_a1_dry_cistern" or data.get("level") != LEVELS[0]:
		fail("entering an arena should autosave it: %s" % data)
	if not mark.call(&"is_showing"):
		fail("the HUD SAVED mark did not show")
	Events.arena_cleared.emit(&"l1_a1_dry_cistern")
	await _ticks(1)
	if (slots.call(&"read_slot", 0) as Dictionary).get("cleared") != ["l1_a1_dry_cistern"]:
		fail("clearing an arena should autosave it as cleared")
	Events.level_completed.emit(&"level_1", 40.0)
	await _ticks(1)
	data = slots.call(&"read_slot", 0)
	if data.get("level") != LEVELS[1] or data.get("arena") != "":
		fail("finishing Level 1 should autosave the start of Level 2: %s" % data)
	_drop(mark)
	_drop(slots)
	_mute_real_skills(false)
	_clean()


func test_load_starts_at_the_saved_arena_in_each_level() -> void:
	await _tree().process_frame
	_mute_real_skills(true)
	for path: String in LEVELS:
		var scene: Node = (load(path) as PackedScene).instantiate()
		_tree().root.add_child(scene)
		await _ticks(4)
		var arenas: Array[Node] = []
		for arena: Node in _tree().get_nodes_in_group(&"arena_checkpoint_source"):
			if scene.is_ancestor_of(arena):
				arenas.append(arena)
		if arenas.size() < 2:
			fail("%s: expected 2+ arenas, found %d" % [path.get_file(), arenas.size()])
			_drop(scene)
			continue
		var target: Node = arenas[arenas.size() - 1]
		var cleared: Array = []
		for arena: Node in arenas.slice(0, arenas.size() - 1):
			cleared.append(String(arena.call(&"resolved_arena_id")))
		var slots: Node = _slots()
		slots.call(&"apply_resume", scene, {"level": path, "arena": String(target.call(&"resolved_arena_id")),
				"cleared": cleared, "checkpoint": {"health": 37.0}})
		await _ticks(2)
		for arena: Node in arenas.slice(0, arenas.size() - 1):
			if not arena.call(&"is_cleared"):
				fail("%s: %s should be cleared" % [path.get_file(), arena.name])
			for door: Node in arena.call(&"get_doors"):
				if door.call(&"is_locked"):
					fail("%s: a door of cleared %s is locked" % [path.get_file(), arena.name])
		if target.call(&"is_cleared"):
			fail("%s: the saved arena should not be cleared" % path.get_file())
		var health: Node = null
		for node: Node in _tree().get_nodes_in_group(&"player_health"):
			if scene.is_ancestor_of(node):
				health = node
		var spawn: Node3D = target.get_node_or_null(target.get(&"checkpoint_spawn_path")) as Node3D
		if health == null or spawn == null:
			fail("%s: no player or no CheckpointSpawn in %s" % [path.get_file(), target.name])
		else:
			var player: Node3D = health.get_parent() as Node3D
			if player.global_position.distance_to(spawn.global_position) > 2.0:
				fail("%s: player at %s, the arena start is %s" % [path.get_file(), player.global_position,
						spawn.global_position])
			if absf(float(health.get(&"health")) - 37.0) > 0.01:
				fail("%s: health %.1f, saved 37" % [path.get_file(), float(health.get(&"health"))])
		_drop(slots)
		_drop(scene)
		await _ticks(2)
	_mute_real_skills(false)


## The same resume on a small built scene: three arenas in a row, a player stand-in with the real health
## node's surface. Runs without the levels' art.
func test_load_resumes_a_built_scene() -> void:
	await _tree().process_frame
	_mute_real_skills(true)
	var root := Node3D.new()
	root.name = "ResumeRoom"
	var arenas: Array[Node] = []
	for i: int in range(3):
		var arena: Node3D = (load("res://levels/arena/arena.gd") as GDScript).new() as Node3D
		arena.name = "Arena%d" % i
		arena.set(&"arena_id", StringName("t_a%d" % i))
		arena.position = Vector3(40.0 * i, 0.0, 0.0)
		var doors := Node3D.new()
		doors.name = "Doors"
		arena.add_child(doors)
		var door: Node3D = (load("res://levels/arena/arena_door.tscn") as PackedScene).instantiate() as Node3D
		door.set(&"start_locked", true)
		doors.add_child(door)
		var spawn := Marker3D.new()
		spawn.name = "CheckpointSpawn"
		spawn.position = Vector3(2.0, 1.0, 3.0)
		arena.add_child(spawn)
		root.add_child(arena)
		arenas.append(arena)
	var player := CharacterBody3D.new()
	player.name = "Player"
	var health_script := GDScript.new()
	health_script.source_code = """extends Node
var health: float = 100.0
var saved: int = 0
func max_health() -> float:
	return 100.0
func save_checkpoint() -> void:
	saved += 1
"""
	health_script.reload()
	var health := Node.new()
	health.set_script(health_script)
	health.add_to_group(&"player_health")
	player.add_child(health)
	root.add_child(player)
	_tree().root.add_child(root)
	await _ticks(2)
	var slots: Node = _slots()
	slots.call(&"apply_resume", root, {"level": LEVELS[0], "arena": "t_a2", "cleared": ["t_a0", "t_a1"],
			"checkpoint": {"health": 42.0}})
	await _ticks(1)
	for i: int in range(2):
		if not arenas[i].call(&"is_cleared"):
			fail("built scene: arena %d should be cleared" % i)
		for door: Node in arenas[i].call(&"get_doors"):
			if door.call(&"is_locked"):
				fail("built scene: a door of cleared arena %d is locked" % i)
	if arenas[2].call(&"is_cleared"):
		fail("built scene: the saved arena should not be cleared")
	var spawn_at: Vector3 = (arenas[2].get_node(^"CheckpointSpawn") as Node3D).global_position
	if player.global_position.distance_to(spawn_at) > 0.01:
		fail("built scene: player at %s, arena start %s" % [player.global_position, spawn_at])
	if absf(float(health.get(&"health")) - 42.0) > 0.01 or int(health.get(&"saved")) != 1:
		fail("built scene: health %.1f (saved 42), checkpoint taken %d times" % [float(health.get(&"health")),
				int(health.get(&"saved"))])
	if slots.get(&"arena_id") != "t_a2" or slots.get(&"cleared") != ["t_a0", "t_a1"]:
		fail("built scene: the save state did not follow the resume")
	_drop(slots)
	_drop(root)
	_mute_real_skills(false)


func test_slot_list_with_keys_and_pad() -> void:
	await _tree().process_frame
	_clean()
	var slots: Node = _slots()
	slots.set(&"level_path", LEVELS[0])
	slots.set(&"last_capture", slots.call(&"capture"))
	var panel: SaveSlotsPanel = PanelScene.instantiate() as SaveSlotsPanel
	panel.save_slots = slots
	_tree().root.add_child(panel)
	await _ticks(1)
	var closed: Array[int] = [0]
	panel.closed.connect(func() -> void: closed[0] += 1)

	panel.open(SaveSlotsPanel.Mode.SAVE)
	if panel.slot_button(0) != null or panel.slot_button(5) == null:
		fail("SAVE lists the five manual slots only")
	if not panel.slot_button(1).has_focus():
		fail("SAVE should focus SLOT 1")
	_pad(panel, JOY_BUTTON_A)  # empty slot: saves at once
	if slots.call(&"is_empty", 1):
		fail("pad A on an empty slot did not save")
	panel.slot_button(1).grab_focus()
	_pad(panel, JOY_BUTTON_A)  # now taken: asks first
	if not panel.is_confirm_open() or not panel.confirm_text().contains("Overwrite"):
		fail("saving over a slot should ask first")
	_pad(panel, JOY_BUTTON_B)
	if panel.is_confirm_open() or not panel.is_open():
		fail("pad B should close the confirm only")
	panel.slot_button(1).pressed.emit()
	(panel.get_node("%YesButton") as Button).pressed.emit()
	if panel.is_confirm_open() or slots.call(&"is_empty", 1):
		fail("OVERWRITE should save and close the confirm")
	_key_cancel(panel)
	if panel.is_open() or closed[0] != 1:
		fail("Escape should close the list")

	var chosen: Array[int] = []
	panel.load_chosen.connect(func(slot: int) -> void: chosen.append(slot))
	panel.open(SaveSlotsPanel.Mode.LOAD)
	if panel.slot_button(0) == null or not panel.slot_button(0).disabled or not panel.slot_button(2).disabled:
		fail("LOAD lists the autosave too, empty rows greyed")
	if not panel.slot_button(1).has_focus():
		fail("LOAD should focus the first save")
	_pad(panel, JOY_BUTTON_A)
	if chosen != [1]:
		fail("pad A in LOAD should pick slot 1, got %s" % [chosen])
	panel.delete_button(1).pressed.emit()
	_key_cancel(panel)
	if panel.is_confirm_open() or slots.call(&"is_empty", 1):
		fail("Escape on the delete confirm should keep the slot")
	_pad(panel, JOY_BUTTON_B)
	if panel.is_open():
		fail("pad B should close the list")
	_drop(panel)
	_drop(slots)
	_clean()


func test_title_continue_new_game_and_load_game() -> void:
	await _tree().process_frame
	_clean()
	var slots: Node = _slots()
	var menu: Control = MainMenuScene.instantiate() as Control
	menu.set("save_slots", slots)
	menu.set("allow_scene_change", false)
	_tree().root.add_child(menu)
	await _ticks(1)
	if menu.call(&"get_play_mode") == &"save" or (menu.get_node("%SaveRow") as Control).visible:
		fail("no saves: the title should not offer CONTINUE from a slot")

	slots.set(&"level_path", LEVELS[2])
	slots.call(&"write_slot", 2, slots.call(&"capture"))
	slots.set(&"level_path", "")
	menu.call(&"refresh_play_entry")
	var play: Button = menu.get_node("%PlayButton") as Button
	if play.text != "CONTINUE" or not (menu.get_node("%SaveRow") as Control).visible:
		fail("with a save the title should read CONTINUE with NEW GAME and LOAD GAME, got '%s'" % play.text)
	_went_to.clear()
	play.pressed.emit()
	if _went_to != [LEVELS[2]]:
		fail("CONTINUE should load the newest save (Level 3), went %s" % [_went_to])
	(menu.get_node("%LoadGameButton") as Button).pressed.emit()
	var panel: SaveSlotsPanel = menu.call(&"get_load_panel")
	if not panel.is_open() or panel.mode() != SaveSlotsPanel.Mode.LOAD:
		fail("LOAD GAME should open the slot list")
	panel.close()
	_went_to.clear()
	(menu.get_node("%NewGameButton") as Button).pressed.emit()
	if _went_to != [LEVELS[0]] or slots.call(&"is_empty", 2):
		fail("NEW GAME should start Level 1 and keep slot 2")

	# Now an autosave exists (the new game's): NEW GAME asks first, focus on the safe answer.
	if slots.call(&"is_empty", 0):
		fail("starting a new game should have written the autosave")
	var new_game: Button = menu.get_node("%NewGameButton") as Button
	# The title maps pad B onto ui_cancel, so B and Escape take the same path.
	for answer: String in ["B / Escape", "NO", "START OVER"]:
		_went_to.clear()
		new_game.grab_focus()
		new_game.pressed.emit()
		if not panel.is_open() or panel.mode() != SaveSlotsPanel.Mode.NEW_GAME or not panel.is_confirm_open():
			fail("NEW GAME with an autosave should ask first")
			break
		var no: Button = panel.get_node("%NoButton") as Button
		if menu.get_viewport().gui_get_focus_owner() != no:
			fail("the NEW GAME question should start on NO, focus on %s" % menu.get_viewport().gui_get_focus_owner())
		match answer:
			"B / Escape":
				_key_cancel(panel)
			"NO":
				no.pressed.emit()
			"START OVER":
				(panel.get_node("%YesButton") as Button).pressed.emit()
		await _ticks(1)
		if panel.is_open():
			fail("%s should close the NEW GAME question" % answer)
		if answer == "START OVER":
			if _went_to != [LEVELS[0]] or slots.call(&"is_empty", 2):
				fail("START OVER should start Level 1 and keep slot 2, went %s" % [_went_to])
		elif not _went_to.is_empty() or menu.get_viewport().gui_get_focus_owner() != new_game:
			fail("%s should start nothing and give focus back to NEW GAME (went %s)" % [answer, _went_to])
	_drop(menu)
	_drop(slots)
	_clean()


## #1986: resume Level 2 at `arena` with `checkpoint` from the level's own start kit (no level finished), then
## report the tools, the HUD's volley slot and the pickups still standing. `save_back` is what a checkpoint
## taken now would store as the tools.
func _resume_level_2(arena: String, checkpoint: Dictionary) -> Dictionary:
	await _tree().process_frame
	var progress: Progress = ProgressScript.shared()
	var best: Dictionary = (progress.get(&"_best") as Dictionary).duplicate(true)
	var shown: Array = progress.tools_shown.duplicate()
	(progress.get(&"_best") as Dictionary).clear()  # Earlier tests may have finished Level 2.
	var real: Node = _tree().root.get_node(^"Skills")
	var on_tool := Callable(real, &"_on_tool_unlocked")
	Events.tool_unlocked.disconnect(on_tool)
	_mute_real_skills(true)
	var scene: Node = (load(LEVELS[1]) as PackedScene).instantiate()
	_tree().root.add_child(scene)
	await _ticks(4)
	var slots: Node = _slots()
	_tree().root.add_child(slots)
	slots.call(&"apply_resume", scene, {"level": LEVELS[1], "arena": arena, "cleared": [], "checkpoint": checkpoint})
	await _ticks(2)
	var unlocks: Node = scene.get_node(^"Player/ToolUnlocks")
	var out: Dictionary = {"tools": [], "pickups": [], "volley_dimmed": true}
	for tool: StringName in ToolUnlocks.ALL:
		if unlocks.call(&"is_unlocked", tool):
			out["tools"].append(String(tool))
	for pickup: String in ["VolleyPickup", "SatchelPickup"]:
		if scene.get_node_or_null(NodePath(pickup)) != null:
			out["pickups"].append(pickup)
	var panels: Array[Node] = scene.find_children("*", "PanelContainer", true, false).filter(
			func(n: Node) -> bool: return n is AmmoPanel)
	if panels.is_empty():
		fail("Level 2 has no ammo panel")
	else:
		out["volley_dimmed"] = (panels[0] as AmmoPanel).slot_dimmed(&"volley")
	var was: Node = _tree().current_scene
	_tree().current_scene = scene
	out["save_back"] = (slots.call(&"_player_state") as Dictionary).get("tools", [])
	_tree().current_scene = was
	_drop(slots)
	_drop(scene)
	await _ticks(2)
	Events.tool_unlocked.connect(on_tool)
	_mute_real_skills(false)
	progress.set(&"_best", best)
	progress.tools_shown.assign(shown)
	return out


func _expect_kit(what: String, got: Dictionary, tools: Array, pickups: Array) -> void:
	if got["tools"] != tools or got["pickups"] != pickups or got["volley_dimmed"] == tools.has("volley") \
			or got["save_back"] != tools:
		fail("%s: expected tools %s and pickups %s, got %s" % [what, tools, pickups, got])


func test_resume_part_way_through_level_2_keeps_the_found_tools() -> void:
	var all: Array = ["grapple", "volley", "satchel"]
	_expect_kit("Plaza", await _resume_level_2("l3_a2_overpass_plaza", {"health": 50.0, "tools": all}), all, [])


func test_resume_of_an_older_save_without_tools_gives_the_kit_for_the_arena() -> void:
	_expect_kit("old save, Plaza", await _resume_level_2("l3_a2_overpass_plaza", {"health": 50.0}),
			["grapple", "volley", "satchel"], [])
	_expect_kit("old save, Bazaar", await _resume_level_2("l3_a1_slanted_bazaar", {"health": 50.0}),
			["grapple", "volley"], ["SatchelPickup"])


func test_resume_at_the_derrick_leaves_the_later_tools_to_be_found() -> void:
	_expect_kit("Derrick", await _resume_level_2("l2_a2_hanging_derrick", {"health": 50.0, "tools": ["grapple"]}),
			["grapple"], ["VolleyPickup", "SatchelPickup"])


## #1959 review: upgrades bought on the title (or the level-clear screen) after the last autosave survive CONTINUE.
func test_skills_bought_on_the_title_survive_continue() -> void:
	await _tree().process_frame
	_clean()
	_mute_real_skills(true)
	var skills: Node = _skills()
	var slots: Node = _slots(func() -> void: skills.call(&"reload"))
	slots.set(&"autosave_enabled", true)
	_tree().root.add_child(slots)
	skills.call(&"award", &"test_points", 3)
	slots.set(&"level_path", LEVELS[1])
	slots.call(&"write_slot", 0, slots.call(&"capture"))
	await _ticks(1)
	slots.call(&"write_slot", 2, slots.call(&"capture"))  # A manual save after the autosave.
	slots.set(&"level_path", "")  # Back on the title.

	if not bool(skills.call(&"buy", &"quick_hands")):
		fail("test setup: could not buy Quick Hands")
	var free_after_buy: int = skills.call(&"points_free")
	await _ticks(2)
	var newest: int = slots.call(&"newest_slot")
	if newest != 0:
		fail("after a purchase CONTINUE should pick the autosave, picks slot %d" % newest)
	_went_to.clear()
	if slots.call(&"load_slot", newest) != OK:
		fail("CONTINUE (load_slot %d) failed" % newest)
	if not bool(skills.call(&"owns", &"quick_hands")) or int(skills.call(&"points_free")) != free_after_buy:
		fail("CONTINUE lost the purchase: owns %s, %d free (expected %d)" % [skills.call(&"owned_ids"),
				skills.call(&"points_free"), free_after_buy])
	if _went_to != [LEVELS[1]]:
		fail("CONTINUE should go back to Level 2, went %s" % [_went_to])
	await _ticks(2)
	# Loading must not save the loaded files back over the autosave on its own.
	var autosave: Dictionary = slots.call(&"read_slot", 0)
	if not String(autosave["files"].get("skills", "")).contains("quick_hands"):
		fail("the autosave should hold the purchase")

	# A purchase in a fight waits for the arena's clear (which autosaves anyway).
	var before: float = float(slots.call(&"read_slot", 0)["saved_unix"])
	slots.set(&"level_path", LEVELS[1])
	slots.set(&"_in_fight", true)
	skills.call(&"refund_all")
	await _ticks(2)
	if float(slots.call(&"read_slot", 0)["saved_unix"]) != before:
		fail("a skill change in a fight should not rewrite the autosave")
	_drop(slots)
	_drop(skills)
	_mute_real_skills(false)
	_clean()


## #2013: the met enemies belong to the save. The real `EnemyCodex` and the real reload, on the temp path.
func test_new_game_and_load_bring_back_the_met_enemies() -> void:
	await _tree().process_frame
	_clean()
	var real_path: String = EnemyCodex.save_path
	EnemyCodex.save_path = CODEX
	EnemyCodex.load_from_disk()
	EnemyCodex.mark_seen(&"grunt")
	var slots: Node = _slots()
	(slots.get(&"file_paths") as Dictionary).erase("codex")  # The autoload's own path, as in the game.
	slots.set(&"reload_systems", Callable())
	slots.set(&"level_path", LEVELS[0])
	var data: Dictionary = slots.call(&"capture")
	if not str((data["files"] as Dictionary).get("codex", "")).contains("grunt"):
		fail("the capture should hold the met enemy: %s" % [data["files"]])
	slots.call(&"write_slot", 1, data)

	slots.call(&"start_new_game")
	if FileAccess.file_exists(CODEX):
		fail("NEW GAME left the codex file")
	if EnemyCodex.has_seen(&"grunt"):
		fail("NEW GAME left the Codex filled")

	if slots.call(&"load_slot", 1) != OK:
		fail("load_slot(1) failed")
	if not EnemyCodex.has_seen(&"grunt"):
		fail("loading the earlier save did not bring the met enemy back")

	_drop(slots)
	EnemyCodex.save_path = real_path
	EnemyCodex.load_from_disk()
	_clean()
