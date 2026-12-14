extends RefCounted
## #2333: an unused tool's plate hides only that tool's lesson. With the satchel plate still up, the
## Rage dash lesson must show; the satchel lesson and the Rage line stay quiet as before.
## Driven through the real HUD, like test_item_obtained.gd.

const HUD := preload("res://ui/hud/hud.tscn")
const ProgressScript := preload("res://player/progress.gd")
const TEST_PATH := "user://lesson_under_plate_test.cfg"

var _failed: Array[String] = []
var _hud: Node
var _screen: Node
var _lessons: Label
var _save: ProgressScript


func fail(msg: String) -> void:
	_failed.append(msg)


func test_an_unused_plate_hides_only_its_own_lesson() -> void:
	_wipe()
	await _spawn()
	Events.tool_unlocked.emit(&"satchel")
	_lessons.call(&"step", 0.0)
	if _screen.call(&"shown_items") != [&"satchel"]:
		fail("the test needs the satchel plate up, got %s" % [_screen.call(&"shown_items")])
	if _lessons.call(&"current_id") != &"satchel":
		fail("the satchel lesson should be current, got '%s'" % _lessons.call(&"current_id"))
	elif _lessons.visible:
		fail("the satchel lesson must stay hidden while the satchel plate is up")
	Events.rage_changed.emit(Tune.data.rage_max)
	_lessons.call(&"step", 0.0)
	if _lessons.call(&"current_id") != &"rage":
		fail("a full Rage bar should start the Rage lesson, got '%s'" % _lessons.call(&"current_id"))
	elif _lessons.visible:
		fail("the Rage lesson line stays hidden: the Rage bar says it")
	Events.rage_activated.emit()
	_lessons.call(&"step", 0.0)
	if _lessons.call(&"current_id") != &"dash":
		fail("activating Rage should start the dash lesson, got '%s'" % _lessons.call(&"current_id"))
	elif not _lessons.visible:
		fail("the dash lesson must show while the unused satchel plate is up")
	if _screen.call(&"shown_items") != [&"satchel"]:
		fail("the satchel plate should still be up, got %s" % [_screen.call(&"shown_items")])
	Events.rage_ended.emit()
	await _despawn()


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(count: int) -> void:
	for _i: int in count:
		await _tree().process_frame


func _spawn() -> void:
	Hurtbox.reset_time_scale()
	_save = ProgressScript.new(TEST_PATH)
	_hud = HUD.instantiate()
	_screen = _hud.get_node("ItemObtainedScreen")
	_screen.set(&"progress", _save)
	_hud.get_node("Root/RageBar").set(&"progress", _save)
	_tree().root.add_child(_hud)
	await _frames(1)
	_lessons = _hud.get_node("Root/LessonPrompt") as Label
	_lessons.set(&"progress", _save)
	# timers are stepped by hand
	_screen.set_process(false)
	_lessons.set_process(false)


func _despawn() -> void:
	Hurtbox.reset_time_scale()
	_hud.get_parent().remove_child(_hud)
	_hud.free()
	await _frames(1)
	_wipe()


func _wipe() -> void:
	if FileAccess.file_exists(TEST_PATH):
		DirAccess.remove_absolute(TEST_PATH)
