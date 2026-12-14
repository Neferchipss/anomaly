extends RefCounted
## #2299: a new tool arrives without stopping the game. Driven through the real HUD.
## (Replaces #1957's test of the pausing full-screen card, which #2299 removes.)

const HUD := preload("res://ui/hud/hud.tscn")
const CODEX := preload("res://ui/codex/codex_screen.tscn")
const ProgressScript := preload("res://player/progress.gd")
const InputGlyphsScript := preload("res://ui/hud/input_glyphs.gd")
const ToolShow := preload("res://pickups/tool_show.gd")
const SLOW := 0.35
const TEST_PATH := "user://item_obtained_test.cfg"
const TOOLS: Array[StringName] = [&"grapple", &"volley", &"satchel"]
const NAMES: Array[String] = ["GRAPPLE", "VOLLEY GUN", "SATCHEL CHARGE"]
const ACTIONS: Array[StringName] = [&"grapple", &"mode_volley", &"satchel"]

var _failed: Array[String] = []
var _hud: Node
## Untyped on purpose, so the test also runs (and fails) against the old pausing card.
var _screen: Node
var _save: ProgressScript


func fail(msg: String) -> void:
	_failed.append(msg)


func test_a_pickup_slows_time_for_a_second_and_never_pauses() -> void:
	_wipe()
	InputMap.load_from_project_settings()
	await _spawn()
	for i: int in TOOLS.size():
		var item: StringName = TOOLS[i]
		Events.tool_unlocked.emit(item)
		# the old card waited 0.3 s of nothing in the way, then paused
		_screen.step(0.31)
		if _tree().paused:
			fail("%s: the game must not pause" % item)
			_tree().paused = false
		var text: String = _screen.plate_text(item)
		var key: String = "[%s]" % InputGlyphsScript.get_action_label(ACTIONS[i], false)
		if not text.contains(NAMES[i]) or not text.contains(key):
			fail("%s: plate needs the name and %s, got '%s'" % [item, key, text])
		if not is_equal_approx(Engine.time_scale, SLOW):
			fail("%s: time must slow, scale is %f" % [item, Engine.time_scale])
		_screen.step(0.6)
		if not _screen.is_slowing():
			fail("%s: the slow lasts about a second" % item)
		_screen.step(0.2)
		if not is_equal_approx(Engine.time_scale, 1.0):
			fail("%s: time must be back after it, scale is %f" % [item, Engine.time_scale])
		_screen.step(0.5)
		var plate: Control = _screen.plate_of(item)
		var rect: Rect2 = Rect2(plate.position, plate.size)
		if rect.position.x < 900.0 or rect.end.x > 1280.0:
			fail("%s: the plate sits at the side, clear of the crosshair: %s" % [item, rect])
	if _tree().get_first_node_in_group(&"item_screen") != null:
		fail("nothing must count as a screen that covers the game")
	if (_hud.get_node("ToolGetCard") as ToolGetCard).is_showing():
		fail("the old small card must not show too")
	await _despawn()


func test_the_plate_stays_until_the_tool_is_used() -> void:
	_wipe()
	await _spawn()
	for item: StringName in TOOLS:
		Events.tool_unlocked.emit(item)
	_screen.step(120.0)
	if _screen.shown_items() != TOOLS:
		fail("plates must stay until used, got %s" % [_screen.shown_items()])
	Events.weapon_fired.emit(&"pistol", Vector3.ZERO, Vector3.FORWARD)
	Events.explosion.emit(Vector3.ZERO, 3.0, 1.0, null)
	if _screen.shown_items() != TOOLS:
		fail("a pistol shot and a barrel blast use none of them")
	Events.grapple_started.emit(null)
	if _screen.shown_items() != [&"volley", &"satchel"]:
		fail("the grapple plate leaves on the first hook")
	Events.weapon_fired.emit(&"volley", Vector3.ZERO, Vector3.FORWARD)
	if _screen.shown_items() != [&"satchel"]:
		fail("the volley plate leaves on the first volley shot")
	Events.satchels_changed.emit(2)
	Events.satchels_changed.emit(1)
	if _screen.shown_items() != [&"satchel"]:
		fail("the throw alone is not yet the use: the plate says to blow it")
	Events.explosion.emit(Vector3.ZERO, 3.0, 1.0, null)
	if not _screen.shown_items().is_empty():
		fail("the satchel plate leaves on the blast")
	await _despawn()
	# once per save: a fresh HUD on the reloaded file
	await _spawn()
	for item: StringName in TOOLS:
		Events.tool_unlocked.emit(item)
	if not _screen.shown_items().is_empty() or _screen.is_slowing():
		fail("must not come again after the save is reloaded")
	await _despawn()


func test_a_hit_stop_during_the_slow_does_not_hold_the_game() -> void:
	_wipe()
	await _spawn()
	Events.tool_unlocked.emit(&"grapple")
	Hurtbox.begin_slow(0.05)
	Hurtbox.end_slow()
	if not is_equal_approx(Engine.time_scale, SLOW):
		fail("after the hit-stop the pickup's own speed is back, got %f" % Engine.time_scale)
	await _despawn()
	if not is_equal_approx(Engine.time_scale, 1.0):
		fail("leaving the level must not leave time slowed")


func test_rage_has_no_plate_and_the_full_bar_is_the_only_prompt() -> void:
	_wipe()
	await _spawn()
	Events.tool_unlocked.emit(&"rage")
	if not _screen.shown_items().is_empty() or _screen.is_slowing() or _tree().paused:
		fail("Rage arriving must not interrupt anything")
	var bar: Node = _hud.get_node("Root/RageBar")
	Events.rage_changed.emit(Tune.data.rage_max)
	if not bar.call(&"is_ready_prompt_visible") or not bar.call(&"is_beating"):
		fail("the first full bar beats, with the button prompt at it")
	var lesson: Label = _hud.get_node("Root/LessonPrompt")
	lesson.call(&"step", 0.1)
	if lesson.visible:
		fail("no second Rage prompt in the middle of the screen: '%s'" % lesson.text)
	Events.rage_activated.emit()
	if bar.call(&"is_beating") or bar.get(&"scale") != Vector2.ONE:
		fail("using Rage stops the beat")
	Events.rage_ended.emit()
	Events.rage_changed.emit(0.0)
	Events.rage_changed.emit(Tune.data.rage_max)
	if bar.call(&"is_beating"):
		fail("only the first time")
	await _despawn()


func test_picking_up_puts_it_in_the_hand() -> void:
	var player := Node3D.new()
	var camera := Camera3D.new()
	camera.name = "Camera"
	player.add_child(camera)
	var unlocks := ToolUnlocks.new()
	unlocks.start_with([])
	player.add_child(unlocks)
	_tree().root.add_child(player)
	for item: StringName in TOOLS:
		unlocks.unlock(item)
		var show: Node3D = camera.get_node_or_null(^"ToolShow")
		if show == null or show.get(&"tool") != item or show.call(&"item") == null:
			fail("%s: the hand must show the thing" % item)
			continue
		show.set_process(false)
		show.call(&"step", ToolShow.LENGTH_S * 0.5)
		if show.is_queued_for_deletion() or show.position.distance_to(ToolShow.HELD) > 0.01:
			fail("%s: held up half way through, at %s" % [item, show.position])
		show.call(&"step", ToolShow.LENGTH_S)
		if not show.is_queued_for_deletion():
			fail("%s: the hand puts it away" % item)
		await _frames(1)
	player.queue_free()
	await _frames(1)


func test_the_codex_gear_page_has_the_demo_and_words() -> void:
	_wipe()
	var save := ProgressScript.new(TEST_PATH)
	save.mark_tool_shown(&"grapple")
	var codex: CodexScreen = CODEX.instantiate()
	_tree().root.add_child(codex)
	await _frames(1)
	codex.gear_page().progress = save
	codex.open()
	codex.show_gear(true)
	var gear: Control = codex.gear_page()
	await _frames(3)
	var demo: DemoPlayer = gear.call(&"demo")
	if not demo.is_playing() or demo.demo_id != &"grapple":
		fail("the found tool plays its demo")
	if not String(gear.call(&"body_text")).contains("Look at a hook"):
		fail("the old card's text, got '%s'" % gear.call(&"body_text"))
	gear.call(&"select", &"satchel")
	if demo.is_playing() or String(gear.call(&"keys_text")) != "":
		fail("a tool not found yet stays shut")
	codex.show_gear(false)
	if codex.is_gear_open() or demo.is_playing():
		fail("back to the enemies, demo off")
	codex.close()
	codex.free()
	await _frames(1)
	_wipe()


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(count: int) -> void:
	for i: int in count:
		await _tree().process_frame


func _spawn() -> void:
	Hurtbox.reset_time_scale()
	_save = ProgressScript.new(TEST_PATH)
	_hud = HUD.instantiate()
	_screen = _hud.get_node("ItemObtainedScreen")
	_screen.progress = _save
	_hud.get_node("Root/RageBar").set(&"progress", _save)
	_tree().root.add_child(_hud)
	await _frames(1)
	(_hud.get_node("Root/LessonPrompt") as Label).set(&"progress", _save)
	# timers are stepped by hand
	_screen.set_process(false)


func _despawn() -> void:
	_hud.get_parent().remove_child(_hud)
	_hud.free()
	await _frames(1)


func _wipe() -> void:
	if FileAccess.file_exists(TEST_PATH):
		DirAccess.remove_absolute(TEST_PATH)
