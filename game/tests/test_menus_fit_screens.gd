extends RefCounted
## #1273: every full-screen menu fits 16:10, 21:9 and 4K: nothing off screen, no overlapping buttons,
## no clipped text, and a default focus control on screen (pad navigation needs it).
## The project has no stretch mode, so each screen scales itself from 1280x720; a SubViewport of the
## window size is the same situation as a real window of that size.

const MainMenuScene := preload("res://ui/menu/main_menu.tscn")
const PauseScene := preload("res://ui/pause/pause_menu.tscn")
const OptionsScene := preload("res://ui/options/options_menu.tscn")
const UpgradesScene := preload("res://ui/skills/upgrades_screen.tscn")
const LedgerScene := preload("res://ui/ledger/ledger_page.tscn")
const DeathScene := preload("res://ui/death/death_screen.tscn")
const LevelClearScene := preload("res://ui/level_clear/level_clear_screen.tscn")
const EndingScene := preload("res://ui/ending/ending_screen.tscn")
const CreditsScene := preload("res://ui/menu/credits_screen.tscn")
const SkillsScript := preload("res://autoload/skills.gd")

const SIZES: Array[Vector2i] = [
	Vector2i(1280, 720), Vector2i(1280, 800), Vector2i(1920, 1080),
	Vector2i(2560, 1600), Vector2i(3440, 1440), Vector2i(3840, 2160),
]
const SCREENS: Array[String] = [
	"title", "level_select", "pause", "options_0", "options_1", "options_2", "options_3", "options_4",
	"upgrades", "ledger", "death", "level_clear", "ending", "credits",
]
const TOLERANCE := 1.0
const MIN_BUTTON_HEIGHT_1080 := 32.0
const SAVE_PATH := "user://progress_test_menus_fit.cfg"
const SKILLS_PATH := "user://skills_test_menus_fit.cfg"

var _failed: Array[String] = []
var _screen_root: Node


func fail(msg: String) -> void:
	_failed.append(msg)
	print("FIT ", msg)


func test_every_menu_fits_every_window_size() -> void:
	for screen_name: String in SCREENS:
		for size: Vector2i in SIZES:
			await _check_screen(screen_name, size)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _check_screen(screen_name: String, size: Vector2i) -> void:
	var tree := _tree()
	tree.paused = false
	var sub := SubViewport.new()
	sub.size = size
	sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	tree.root.add_child(sub)
	var extras: Array[Node] = []
	var screen: Node = await _make(screen_name, sub, extras)
	await tree.process_frame
	await tree.process_frame
	if screen != null:
		_check(screen_name, size, sub, screen)
	tree.paused = false
	for node: Node in extras:
		if is_instance_valid(node):
			node.free()
	if tree.root.has_node(NodePath(sub.name)) or sub.get_parent() != null:
		sub.get_parent().remove_child(sub)
	sub.free()
	await tree.process_frame


## Builds the named screen inside `sub`, opened. Objects the test owns go in `extras`.
func _make(screen_name: String, sub: SubViewport, extras: Array[Node]) -> Node:
	var tree := _tree()
	match screen_name:
		"title", "level_select":
			var menu := MainMenuScene.instantiate()
			sub.add_child(menu)
			await tree.process_frame
			if screen_name == "level_select":
				menu.call(&"open_levels")
			return menu
		"pause":
			var pause := PauseScene.instantiate()
			sub.add_child(pause)
			await tree.process_frame
			pause.call(&"pause")
			return pause
		"upgrades":
			DirAccess.remove_absolute(SKILLS_PATH)
			var skills: Node = SkillsScript.new()
			skills.set(&"save_path", SKILLS_PATH)
			tree.root.add_child(skills)
			extras.append(skills)
			for pair: Array in [[Events.arena_started, &"_on_arena_started"], [Events.arena_cleared, &"_on_arena_cleared"],
					[Events.level_completed, &"_on_level_completed"], [Events.restart_requested, &"_on_restart_requested"]]:
				(pair[0] as Signal).disconnect(Callable(skills, pair[1]))
			skills.call(&"award", &"test", 3)
			var upgrades := UpgradesScene.instantiate()
			upgrades.set(&"skills", skills)
			sub.add_child(upgrades)
			upgrades.call(&"open")
			return upgrades
		"ledger":
			var page := LedgerScene.instantiate()
			sub.add_child(page)
			page.call(&"open", &"level_1", "Level 1")
			return page
		"death":
			var death := DeathScene.instantiate()
			sub.add_child(death)
			await tree.process_frame
			death.call(&"open")
			return death
		"level_clear":
			var clear := LevelClearScene.instantiate()
			clear.set(&"allow_scene_change", false)
			sub.add_child(clear)
			await tree.process_frame
			clear.call(&"open", &"level_1", 95.0)
			clear.call(&"skip_strip")
			return clear
		"ending":
			var ending := EndingScene.instantiate()
			ending.set(&"allow_scene_change", false)
			var save := Progress.new(SAVE_PATH)
			Events.level_completed.disconnect(save._on_level_completed)
			ending.set(&"progress", save)
			sub.add_child(ending)
			await tree.process_frame
			ending.call(&"open", 312.4)
			return ending
		"credits":
			var credits := CreditsScene.instantiate()
			sub.add_child(credits)
			await tree.process_frame
			credits.call(&"open")
			return credits
	if screen_name.begins_with("options_"):
		var options := OptionsScene.instantiate()
		sub.add_child(options)
		await tree.process_frame
		options.call(&"open", int(screen_name.get_slice("_", 1)))
		return options
	fail("unknown screen %s" % screen_name)
	return null


func _check(screen_name: String, size: Vector2i, sub: SubViewport, screen: Node) -> void:
	_screen_root = screen
	var view := Rect2(Vector2.ZERO, Vector2(size))
	var controls: Array[Control] = []
	_collect(screen, controls)
	var buttons: Array[Button] = []
	var scale_1080: float = float(size.y) / 1080.0
	for c: Control in controls:
		var rect := _rect_of(c)
		var scrolled := _inside_scroll(c, screen)
		if not scrolled and not _contains(view, rect):
			fail("%s @ %dx%d: %s is off screen %s" % [screen_name, size.x, size.y, _label(c), rect])
		if c is Button:
			var btn := c as Button
			buttons.append(btn)
			if rect.size.y / scale_1080 < MIN_BUTTON_HEIGHT_1080 - TOLERANCE:
				fail("%s @ %dx%d: %s is %.1f px high at 1080p, needs %d" % [screen_name, size.x, size.y,
						_label(c), rect.size.y / scale_1080, int(MIN_BUTTON_HEIGHT_1080)])
		_check_text(screen_name, size, c)
	for i: int in buttons.size():
		if _inside_scroll(buttons[i], screen):
			continue
		for j: int in range(i + 1, buttons.size()):
			if _inside_scroll(buttons[j], screen):
				continue
			if buttons[i].is_ancestor_of(buttons[j]) or buttons[j].is_ancestor_of(buttons[i]):
				continue
			var overlap := _rect_of(buttons[i]).intersection(_rect_of(buttons[j]))
			if overlap.size.x > TOLERANCE and overlap.size.y > TOLERANCE:
				fail("%s @ %dx%d: buttons %s and %s overlap by %s" % [screen_name, size.x, size.y,
						_label(buttons[i]), _label(buttons[j]), overlap.size])
	var focus: Control = sub.gui_get_focus_owner()
	if focus == null:
		fail("%s @ %dx%d: no default focus control" % [screen_name, size.x, size.y])
	elif not focus.is_visible_in_tree() or not _contains(view, _rect_of(focus)):
		fail("%s @ %dx%d: default focus %s is not on screen %s" % [screen_name, size.x, size.y, _label(focus), _rect_of(focus)])


func _check_text(screen_name: String, size: Vector2i, c: Control) -> void:
	var text := ""
	var by_design := false
	if c is Label:
		var label := c as Label
		text = label.text
		by_design = label.autowrap_mode != TextServer.AUTOWRAP_OFF or label.clip_text \
				or label.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING
	elif c is Button:
		var button := c as Button
		text = button.text
		by_design = button.autowrap_mode != TextServer.AUTOWRAP_OFF or button.clip_text \
				or button.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING
	if text.strip_edges().is_empty() or by_design:
		return
	var need := c.get_combined_minimum_size()
	if need.x > c.size.x + TOLERANCE or need.y > c.size.y + TOLERANCE:
		fail("%s @ %dx%d: text clipped in %s: needs %s, has %s" % [screen_name, size.x, size.y, _label(c), need, c.size])


func _collect(node: Node, out: Array[Control]) -> void:
	for child: Node in node.get_children():
		if child is Control:
			var control := child as Control
			if not control.is_visible_in_tree():
				continue
			if control.size.x > 0.0 and control.size.y > 0.0:
				out.append(control)
		_collect(child, out)


func _inside_scroll(c: Control, stop: Node) -> bool:
	var node: Node = c.get_parent()
	while node != null and node != stop:
		if node is ScrollContainer:
			return true
		node = node.get_parent()
	return false


## Bounding box in viewport pixels, scale and rotation included.
func _rect_of(c: Control) -> Rect2:
	var xf := c.get_global_transform_with_canvas()
	var a := xf * Vector2.ZERO
	var b := xf * Vector2(c.size.x, 0.0)
	var d := xf * c.size
	var e := xf * Vector2(0.0, c.size.y)
	var lo := Vector2(minf(minf(a.x, b.x), minf(d.x, e.x)), minf(minf(a.y, b.y), minf(d.y, e.y)))
	var hi := Vector2(maxf(maxf(a.x, b.x), maxf(d.x, e.x)), maxf(maxf(a.y, b.y), maxf(d.y, e.y)))
	return Rect2(lo, hi - lo)


func _contains(view: Rect2, rect: Rect2) -> bool:
	return rect.position.x >= view.position.x - TOLERANCE and rect.position.y >= view.position.y - TOLERANCE \
			and rect.end.x <= view.end.x + TOLERANCE and rect.end.y <= view.end.y + TOLERANCE


func _label(c: Control) -> String:
	var extra := ""
	if c is Label:
		extra = " '%s'" % (c as Label).text.left(24)
	elif c is Button:
		extra = " '%s'" % (c as Button).text.left(24)
	return "%s%s" % [_screen_root.get_path_to(c), extra]
