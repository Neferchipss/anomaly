extends RefCounted
## #2187: the grapple release hint sits where the HUD's first-use hints sit, at any window size, hides
## with the HUD under a menu, and the two never start on top of each other.

const PLAYER_SCENE := preload("res://player/player.tscn")
const HUD := preload("res://ui/hud/hud.tscn")
const HINTS := preload("res://ui/hud/first_use_hints.gd")
const ProgressScript := preload("res://player/progress.gd")
const TEST_PATH := "user://release_hint_layout_test.cfg"

var _failed: Array[String] = []
var _view: SubViewport
var _hud: Node
var _player: Node
var _line: HINTS
var _release: HINTS
var _owned: Variant


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func test_matches_the_hud_hint_at_1080p() -> void:
	await _check_layout(Vector2i(1920, 1080), 30.0)


func test_matches_the_hud_hint_at_720p() -> void:
	await _check_layout(Vector2i(1280, 720), 20.0)


func test_follows_a_window_resize() -> void:
	await _setup(Vector2i(1280, 720))
	_view.size = Vector2i(1920, 1080)
	await _frames(2)
	_show_both_in_turn_and_compare(30.0)
	_teardown()


func test_hidden_under_the_pause_menu_and_back_after() -> void:
	await _setup(Vector2i(1920, 1080))
	_release.try_show(&"release")
	_check(_release.is_visible_in_tree(), "the release hint did not show")
	var pause: Node = _hud.get_node(^"PauseMenu")
	pause.emit_signal(&"pause_changed", true)
	_check(not _release.is_visible_in_tree(), "the release hint shows through the pause menu")
	pause.emit_signal(&"pause_changed", false)
	_check(_release.is_visible_in_tree(), "the release hint did not come back after the menu")
	_teardown()


func test_hidden_and_not_started_under_a_covering_screen() -> void:
	await _setup(Vector2i(1920, 1080))
	var script := GDScript.new()
	script.source_code = "extends Node\nfunc is_open() -> bool:\n\treturn true\n"
	script.reload()
	for group: StringName in [&"death_screen", &"end_card", &"item_screen", &"enemy_intro"]:
		var screen := Node.new()
		screen.set_script(script)
		screen.add_to_group(group)
		_view.add_child(screen)
		_hud.call(&"_update_menu_cover")
		_check(not _release.try_show(&"release"), "the hint started under %s" % group)
		_check(not _release.progress.has_shown_hint(&"release"), "marked shown unseen under %s" % group)
		_check(not _release.is_visible_in_tree(), "the hint is visible under %s" % group)
		screen.free()
		_hud.call(&"_update_menu_cover")
	_check(_release.try_show(&"release"), "the hint did not start once uncovered")
	_teardown()


func test_hud_hint_does_not_start_while_the_release_hint_shows() -> void:
	await _setup(Vector2i(1920, 1080))
	_check(_release.try_show(&"release"), "the release hint did not start")
	_check(not _line.try_show(&"dash"), "the HUD hint started on top of the release hint")
	_check(not _line.progress.has_shown_hint(&"dash"), "the blocked HUD hint was marked shown")
	_release.step(3.5)
	_check(_line.try_show(&"dash"), "the HUD hint did not start after the release hint ended")
	_teardown()


func _check_layout(size: Vector2i, font_px: float) -> void:
	await _setup(size)
	_show_both_in_turn_and_compare(font_px)
	_teardown()


func _show_both_in_turn_and_compare(font_px: float) -> void:
	_check(_line.try_show(&"dash"), "the HUD hint did not start")
	var line_rect: Rect2 = _screen_rect(_line)
	var line_px: float = _screen_font_px(_line)
	_line.step(3.5)
	_check(_release.try_show(&"release"), "the release hint did not start")
	var rect: Rect2 = _screen_rect(_release)
	var px: float = _screen_font_px(_release)
	print("HUD hint %s %.1f px, release hint %s %.1f px" % [line_rect, line_px, rect, px])
	_check(rect.position.is_equal_approx(line_rect.position) and rect.size.is_equal_approx(line_rect.size),
			"release hint rect %s, HUD hint %s" % [rect, line_rect])
	_check(is_equal_approx(px, line_px) and is_equal_approx(px, font_px),
			"release hint font %.1f px, HUD hint %.1f px, expected %.1f" % [px, line_px, font_px])


func _screen_rect(label: Label) -> Rect2:
	return label.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, label.size)


func _screen_font_px(label: Label) -> float:
	return label.get_theme_font_size(&"font_size") * label.get_global_transform_with_canvas().get_scale().y


func _setup(size: Vector2i) -> void:
	_cleanup()
	_owned = Skills.get(&"_owned")
	Skills.set(&"_owned", {})
	_view = SubViewport.new()
	_view.size = size
	_tree().root.add_child(_view)
	_hud = HUD.instantiate()
	_view.add_child(_hud)
	_player = PLAYER_SCENE.instantiate()
	_view.add_child(_player)
	await _frames(3)
	_line = _hud.find_child("FirstUseHints", true, false) as HINTS
	_release = _player.find_child("ReleaseHint", true, false) as HINTS
	_line.progress = ProgressScript.new(TEST_PATH)
	_release.progress = _line.progress


func _teardown() -> void:
	Skills.set(&"_owned", _owned)
	_tree().root.remove_child(_view)
	_view.free()
	_cleanup()


func _cleanup() -> void:
	if FileAccess.file_exists(TEST_PATH):
		DirAccess.remove_absolute(TEST_PATH)


func _frames(count: int) -> void:
	for i: int in count:
		await _tree().process_frame


func _check(ok: bool, msg: String) -> void:
	if not ok:
		fail(msg)
