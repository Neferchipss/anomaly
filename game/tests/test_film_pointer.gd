extends RefCounted
## #2357: no pointer over the story films or the credits roll after them. Headless cannot read `Input.mouse_mode`
## back, so these read what `MouseOwner` asked for.

const ENDING := preload("res://ui/ending/ending_screen.tscn")
const MAIN := preload("res://ui/menu/main_menu.tscn")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(n: int = 3) -> void:
	for i: int in n:
		await _tree().process_frame


func _move_mouse() -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = Vector2(300, 300)
	motion.global_position = motion.position
	motion.relative = Vector2(6, 2)
	Input.parse_input_event(motion)
	await _frames()


func _want(mode: Input.MouseMode, when: String) -> void:
	if MouseOwner.mode() != mode:
		fail("%s: mouse mode %d, wanted %d" % [when, MouseOwner.mode(), mode])


func test_ending_film_and_credits_roll_have_no_pointer() -> void:
	var stage := Node3D.new()
	_tree().root.add_child(stage)
	var ending := ENDING.instantiate() as EndingScreen
	ending.allow_scene_change = false
	ending.after_cinematic = true
	_tree().root.add_child(ending)
	await _frames()
	ending.open(100.0)
	var film := ClosingCinematic.new()
	stage.add_child(film)
	film.begin(stage)
	await _frames()
	_want(Input.MOUSE_MODE_HIDDEN, "ending film running")
	await _move_mouse()
	_want(Input.MOUSE_MODE_HIDDEN, "mouse moved during the ending film")
	film.queue_free()
	await _frames()
	ending.open_credits()
	await _frames()
	_want(Input.MOUSE_MODE_HIDDEN, "credits rolling, mouse still")
	await _move_mouse()
	_want(Input.MOUSE_MODE_VISIBLE, "film freed and mouse moved")
	ending.queue_free()
	stage.queue_free()
	_tree().paused = false
	await _frames()


## The card without a film (backing out, or no cinematic) has buttons to click.
func test_ending_card_without_film_has_pointer() -> void:
	var ending := ENDING.instantiate() as EndingScreen
	ending.allow_scene_change = false
	_tree().root.add_child(ending)
	await _frames()
	ending.open(100.0)
	await _frames()
	_want(Input.MOUSE_MODE_VISIBLE, "ending card")
	ending.queue_free()
	_tree().paused = false
	await _frames()


func test_replayed_opening_is_hidden_and_the_menu_gets_the_pointer_back() -> void:
	OpeningRun.preload_level = false
	var menu: Control = MAIN.instantiate() as Control
	_tree().root.add_child(menu)
	await _frames(4)
	menu.call(&"open_credits")
	menu.call(&"replay_opening")
	var run: OpeningRun = menu.call(&"get_opening")
	if run == null:
		fail("no replay started")
	else:
		await _frames()
		_want(Input.MOUSE_MODE_HIDDEN, "replayed opening")
		await _move_mouse()
		_want(Input.MOUSE_MODE_HIDDEN, "mouse moved during the replay")
		run.player.skip()
		for i: int in 10:
			run._process(0.1)
		await _frames()
		_want(Input.MOUSE_MODE_VISIBLE, "back on the menu")
	menu.queue_free()
	OpeningRun.preload_level = true
	await _frames()


## NEW GAME's opening plays while the title menu still holds the mouse.
func test_new_game_opening_has_no_pointer() -> void:
	OpeningRun.preload_level = false
	var screen := Node.new()
	_tree().root.add_child(screen)
	MouseOwner.hold(screen)
	var run: OpeningRun = OpeningRun.new_game(_tree(), func() -> int: return ERR_CANT_OPEN, "")
	await _frames()
	_want(Input.MOUSE_MODE_HIDDEN, "new game opening")
	run.queue_free()
	await _frames()
	_want(Input.MOUSE_MODE_VISIBLE, "opening gone, screen still up")
	screen.queue_free()
	OpeningRun.preload_level = true
	await _frames()
