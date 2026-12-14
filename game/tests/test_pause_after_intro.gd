extends RefCounted
## #2336: losing focus or the pad while an enemy intro is up ends on the pause card, once the intro
## has closed itself. The intro is the HUD's own.

const HUD := preload("res://ui/hud/hud.tscn")
const PAUSE_MENU := preload("res://ui/pause/pause_menu.tscn")
const STEP := 0.1

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_focus_loss_during_an_intro_ends_on_the_pause_card() -> void:
	var stage: Dictionary = await _stage()
	stage["menu"]._on_window_focus_lost()
	_expect_waiting(stage, "focus loss")
	_finish(stage["intro"])
	_expect_paused(stage, "focus loss")
	_cleanup(stage)


## Plugging the pad back in (or coming back to the window) before the card ends changes nothing.
func test_pad_loss_during_an_intro_ends_on_the_pause_card() -> void:
	var stage: Dictionary = await _stage()
	var menu: Node = stage["menu"]
	menu._on_joy_connection_changed(0, false)
	_expect_waiting(stage, "pad loss")
	menu._on_joy_connection_changed(0, true)
	menu.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	_finish(stage["intro"])
	_expect_paused(stage, "pad loss")
	_cleanup(stage)


func test_an_undisturbed_intro_ends_unpaused() -> void:
	var stage: Dictionary = await _stage()
	_finish(stage["intro"])
	if stage["menu"].is_menu_open() or _tree().paused:
		fail("an intro watched with focus kept must not pause")
	_cleanup(stage)


func test_one_resume_closes_it_and_the_next_intro_does_not_pause() -> void:
	var stage: Dictionary = await _stage()
	var menu: Node = stage["menu"]
	menu._on_window_focus_lost()
	menu._on_joy_connection_changed(0, false)
	_finish(stage["intro"])
	menu.resume()
	if menu.is_menu_open() or _tree().paused:
		fail("one Resume must close the card")
	(stage["intro"] as EnemyIntro).play(&"brute")
	_finish(stage["intro"])
	if menu.is_menu_open() or _tree().paused:
		fail("the remembered pause must be used only once")
	_cleanup(stage)


## A level change frees the HUD with its intro still up: the next level's intro starts clean.
func test_a_level_change_forgets_the_remembered_pause() -> void:
	var stage: Dictionary = await _stage()
	var menu: Node = stage["menu"]
	menu._on_window_focus_lost()
	(stage["hud"] as Node).free()
	if menu.is_menu_open():
		fail("freeing the level must not open the card")
	_tree().paused = false
	stage.merge(await _hud_with_intro(), true)
	_finish(stage["intro"])
	if menu.is_menu_open() or _tree().paused:
		fail("the next level's intro must not pause")
	_cleanup(stage)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _stage() -> Dictionary:
	_tree().paused = false
	var menu: Node = PAUSE_MENU.instantiate()
	_tree().root.add_child(menu)
	var stage: Dictionary = await _hud_with_intro()
	stage["menu"] = menu
	return stage


func _hud_with_intro() -> Dictionary:
	var hud: Node = HUD.instantiate()
	_tree().root.add_child(hud)
	await _tree().process_frame
	var intro := hud.get_node(^"EnemyIntro") as EnemyIntro
	intro.set_process(false)
	intro.play(&"brute")
	if not intro.is_open() or not _tree().paused:
		fail("setup: the intro should be up and hold the tree paused")
	return {"hud": hud, "intro": intro}


## Lets the intro run out on its own timer.
func _finish(intro: EnemyIntro) -> void:
	var total := 0.0
	while intro.is_open() and total < 20.0:
		intro._process(STEP)
		total += STEP
	if intro.is_open():
		fail("setup: the intro should close by itself")


func _expect_waiting(stage: Dictionary, what: String) -> void:
	if stage["menu"].is_menu_open():
		fail("%s: the card must not open on top of the intro" % what)


func _expect_paused(stage: Dictionary, what: String) -> void:
	if not stage["menu"].is_menu_open() or not _tree().paused:
		fail("%s: the intro should end on the pause card with the tree paused" % what)


func _cleanup(stage: Dictionary) -> void:
	stage["menu"].resume()
	for key: String in ["menu", "hud"]:
		(stage[key] as Node).free()
	_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
