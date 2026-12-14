extends RefCounted
## #528: skill point prompt, pause-screen feat line, Upgrades button on the level-clear screen.

const PauseScene := preload("res://ui/pause/pause_menu.tscn")
const ClearScene := preload("res://ui/level_clear/level_clear_screen.tscn")
const PromptScript := preload("res://ui/skills/skill_point_prompt.gd")
const FeatsScript := preload("res://ui/skills/skill_feats.gd")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_prompt_shows_the_amount_and_frees_itself() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var prompt: CanvasLayer = PromptScript.new()
	tree.root.add_child(prompt)
	await tree.process_frame
	Events.skill_point_awarded.emit(&"arena:l1_a1", 2)
	Events.skill_point_awarded.emit(&"level:level_1", 1)
	await tree.process_frame
	if prompt.active_count() != 2:
		fail("two awards must stack two prompts, got %d" % prompt.active_count())
	var first: Label = prompt.find_children("Text", "Label", true, false)[0]
	if first.text != "+2 skill points: Upgrades in the pause menu":
		fail("wrong prompt text: %s" % first.text)
	if PromptScript.prompt_text(1) != "+1 skill point: Upgrades in the pause menu":
		fail("singular text wrong")
	var elapsed: float = 0.0
	while prompt.active_count() > 0 and elapsed < PromptScript.SHOW_S + 1.0:
		await tree.process_frame
		elapsed += tree.root.get_process_delta_time()
	if prompt.active_count() != 0:
		fail("prompts must free themselves after about 3 s")
	prompt.get_parent().remove_child(prompt)
	prompt.free()


## #1702: a point earned mid-fight waits for the clear instead of flashing while Upgrades is locked.
func test_prompt_waits_until_the_fight_is_over() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var prompt: CanvasLayer = PromptScript.new()
	tree.root.add_child(prompt)
	await tree.process_frame
	Events.arena_started.emit(&"l1_a1_dry_cistern")
	await tree.process_frame
	if Skills.is_open():
		fail("arena_started must lock the tree for this test")
	Events.skill_point_awarded.emit(&"feat:test_1702", 3)
	await tree.process_frame
	if prompt.active_count() != 0:
		fail("a point earned mid-fight must not show yet, got %d prompts" % prompt.active_count())
	Events.arena_cleared.emit(&"l1_a1_dry_cistern")
	await tree.process_frame
	var texts: Array[String] = []
	for label: Label in prompt.find_children("Text", "Label", true, false):
		texts.append(label.text)
	if not texts.has(PromptScript.prompt_text(3)):
		fail("the held prompt must show on the clear, got %s" % [texts])
	if prompt.active_count() < 1:
		fail("the clear must show at least the held prompt")
	Skills.reopen()
	prompt.get_parent().remove_child(prompt)
	prompt.free()


func test_pause_screen_shows_each_levels_feat_and_earned_state() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var menu: PauseMenu = PauseScene.instantiate() as PauseMenu
	tree.root.add_child(menu)
	await tree.process_frame
	var label := menu.get_node("%FeatLabel") as Label
	# An earlier test in the run may have left a paid feat behind (a finished boss stage does).
	DirAccess.remove_absolute(FeatTracker.HEADLESS_PATH)
	var expected: Dictionary[StringName, String] = {
		&"level_1": "half your kills",
		&"level_2": "Parry 3 attacks",
		&"level_3": "both of the Drayman's weakpoints",
		&"level_4": "Tannoy",
		&"level_5": "without dying",
	}
	for id: StringName in expected:
		menu.level_id = id
		menu.refresh_feat()
		if not label.text.contains(expected[id]) or not label.text.contains("NOT YET"):
			fail("%s feat line wrong: %s" % [id, label.text])
	# No live tracker in this rig, so "earned" comes from the tracker's own save of paid feats.
	var cfg := ConfigFile.new()
	cfg.set_value(FeatTracker.SECTION, "done", ["level_2"])
	cfg.save(FeatTracker.HEADLESS_PATH)
	menu.level_id = &"level_2"
	menu.refresh_feat()
	if not label.text.contains("EARNED"):
		fail("a paid feat must read EARNED: %s" % label.text)
	menu.level_id = &"level_9"
	menu.refresh_feat()
	if not label.text.contains(FeatsScript.NO_FEAT_TEXT):
		fail("a level with no feat needs the fallback: %s" % label.text)
	DirAccess.remove_absolute(FeatTracker.HEADLESS_PATH)
	menu.get_parent().remove_child(menu)
	menu.free()


func test_level_clear_screen_has_an_upgrades_button() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	tree.paused = false
	var screen := ClearScene.instantiate() as LevelClearScreen
	screen.allow_scene_change = false
	tree.root.add_child(screen)
	await tree.process_frame
	var button := screen.get_node_or_null("%UpgradesButton") as Button
	if button == null or not button.text.containsn("upgrades"):
		fail("level clear needs an UPGRADES button")
	else:
		screen.open(&"level_1", 60.0)
		var exists: bool = ResourceLoader.exists(LevelClearScreen.UPGRADES_SCENE_PATH)
		if button.disabled == exists:
			fail("the button is enabled exactly when upgrades_screen.tscn exists")
		# A stand-in that, like the real screen, is hidden until open().
		screen.upgrades_scene_path = "res://tests/fixtures/hidden_until_open_screen.tscn"
		var opened: Node = screen.open_upgrades()
		if opened == null or not (opened as Control).visible:
			fail("Upgrades button must open a visible screen")
		else:
			opened.emit_signal(&"closed")
			await tree.process_frame
			if is_instance_valid(opened) and not opened.is_queued_for_deletion():
				fail("the screen must be freed when it closes")
	screen.get_parent().remove_child(screen)
	screen.free()
	tree.paused = false
