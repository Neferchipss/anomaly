extends RefCounted
## #2337: SAVE GAME writes the checkpoint, but a skill bought or refunded after it belongs in the save too.
## Only the skills file moves on: anything else found since the checkpoint stays out of the slot.
## Every path here is a temp file or folder under user://; the real autoloads never see these saves.

const SaveSlotsScript := preload("res://autoload/save_slots.gd")
const SkillsScript := preload("res://autoload/skills.gd")

const DIR := "user://test_save_manual_skills"
const SKILLS := "user://test_sms_skills.cfg"
const PROGRESS := "user://test_sms_progress.cfg"
const LEDGER := "user://test_sms_ledger.json"
const FEATS := "user://test_sms_feats.cfg"
const BAD := "user://test_sms_bad.json"
const CODEX := "user://test_sms_codex.cfg"
const LEVEL := "res://levels/level2/level_2.tscn"
const LEDGER_AT_CHECKPOINT := "ledger at the checkpoint"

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


func _drop(node: Node) -> void:
	node.get_parent().remove_child(node)
	node.free()


## Takes a checkpoint, changes the Ledger, then buys (or refunds) a skill, saves to slot 1, undoes it all on disk
## and loads slot 1. The autosave is off: the manual save must not depend on it.
func _save_after(what: String, refund: bool, in_fight: bool) -> void:
	await _tree().process_frame
	_clean()
	var skills: Node = SkillsScript.new()
	skills.set(&"save_path", SKILLS)
	_tree().root.add_child(skills)
	skills.call(&"award", &"test_points", 3)
	if refund and not bool(skills.call(&"buy", &"quick_hands")):
		fail("%s: test setup: could not buy Quick Hands" % what)

	var slots: Node = SaveSlotsScript.new()
	slots.set(&"dir", DIR)
	slots.set(&"file_paths", {"skills": SKILLS, "progress": PROGRESS, "ledger": LEDGER, "feats": FEATS,
			"bad_ideas": BAD, "codex": CODEX})
	slots.set(&"reload_systems", func() -> void: skills.call(&"reload"))
	slots.set(&"change_scene", func(_path: String) -> Error: return OK)
	slots.set(&"autosave_enabled", false)
	_tree().root.add_child(slots)
	slots.set(&"level_path", LEVEL)
	SafeSave.write_text(LEDGER, LEDGER_AT_CHECKPOINT)
	slots.call(&"_autosave")  # The checkpoint.

	SafeSave.write_text(LEDGER, "found after the checkpoint")
	slots.set(&"_in_fight", in_fight)
	if refund:
		skills.call(&"refund_all")
	else:
		if not bool(skills.call(&"buy", &"quick_hands")):
			fail("%s: test setup: could not buy Quick Hands" % what)
	var owned: bool = not refund
	var free: int = skills.call(&"points_free")

	if not bool(slots.call(&"save_manual", 1)):
		fail("%s: save_manual(1) failed" % what)
	# The opposite of what was just done, so the load has to bring it back.
	if refund:
		skills.call(&"buy", &"quick_hands")
	else:
		skills.call(&"refund_all")
	if slots.call(&"load_slot", 1) != OK:
		fail("%s: load_slot(1) failed" % what)
	if bool(skills.call(&"owns", &"quick_hands")) != owned or int(skills.call(&"points_free")) != free:
		fail("%s: slot 1 has owned %s with %d free, expected Quick Hands owned=%s with %d free" % [what,
				skills.call(&"owned_ids"), skills.call(&"points_free"), owned, free])
	if FileAccess.get_file_as_string(LEDGER) != LEDGER_AT_CHECKPOINT:
		fail("%s: the slot's Ledger is '%s', not the checkpoint's" % [what, FileAccess.get_file_as_string(LEDGER)])
	if not (slots.call(&"read_slot", 0) as Dictionary).is_empty():
		fail("%s: wrote an autosave with the autosave off" % what)
	_drop(slots)
	_drop(skills)
	_clean()


func test_a_skill_bought_after_the_checkpoint_is_in_the_manual_save() -> void:
	await _save_after("purchase", false, false)


func test_a_refund_after_the_checkpoint_is_in_the_manual_save() -> void:
	await _save_after("refund", true, false)


func test_a_skill_bought_in_a_fight_is_in_the_manual_save() -> void:
	await _save_after("purchase in a fight", false, true)
