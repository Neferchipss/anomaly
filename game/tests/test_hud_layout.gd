extends RefCounted
## #1092: with every HUD element in its most crowded state, no two panels overlap and nothing sits in
## the middle third of the screen (width and height), at 1280x720 and 2560x1440.
## Exempt on purpose (not collected): crosshair, hit markers, damage numbers, hit-direction wedge and
## the full-screen edge effects.

const HUD := preload("res://ui/hud/hud.tscn")
const CrowdedHud := preload("res://ui/hud/proof/crowded_hud.gd")
const SettingsScript := preload("res://ui/options/settings.gd")
const SETTINGS_PATH := "user://settings_hud_layout_test.cfg"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_no_overlap_and_clear_centre_at_720p() -> void:
	await _check(Vector2i(1280, 720))


func test_no_overlap_and_clear_centre_at_1440p() -> void:
	await _check(Vector2i(2560, 1440))


func _check(size: Vector2i) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var previous_settings: Settings = Settings._shared
	Settings._shared = SettingsScript.new(SETTINGS_PATH)
	Settings.shared().set_value(&"speedrun_timer_enabled", true)
	Settings.shared().set_value(&"story_captions", true)
	var view := SubViewport.new()
	view.size = size
	tree.root.add_child(view)
	var hud: Node = HUD.instantiate()
	view.add_child(hud)
	await tree.process_frame
	var point := Node3D.new()
	CrowdedHud.crowd(hud, point)
	# #1550: a Ledger find while the caption shows. The toast's fight hold from `crowd()` is lifted
	# so only the caption can hold it; it must wait, never sit on the caption.
	var toast := hud.get_node("LedgerToast") as LedgerToast
	toast.call(&"_on_arena_cleared", &"hud_layout_arena")
	Events.ledger_item_found.emit(&"level_1", &"salvage", &"hud_layout_find")
	for i: int in range(4):
		await tree.process_frame
	if not (hud.get_node("StoryCaptions") as StoryCaptions).is_showing() or toast.queued_count() != 1:
		fail("a find during a caption must wait in the toast queue (queued %d)" % toast.queued_count())

	var rects: Dictionary[String, Rect2] = _panel_rects(hud)
	var screen := Rect2(Vector2.ZERO, Vector2(size))
	var centre := Rect2(Vector2(size) / 3.0, Vector2(size) / 3.0)
	var names: Array = rects.keys()
	print("HUD rects at %dx%d (centre zone %s):" % [size.x, size.y, centre])
	for i: int in range(names.size()):
		var rect: Rect2 = rects[names[i]]
		print("  %-16s %s" % [names[i], rect])
		if not screen.encloses(rect):
			fail("%s %s leaves the %dx%d screen" % [names[i], rect, size.x, size.y])
		if rect.intersects(centre):
			fail("%s %s is in the centre zone %s" % [names[i], rect, centre])
		for j: int in range(i + 1, names.size()):
			var other: Rect2 = rects[names[j]]
			if rect.intersects(other):
				fail("%s %s overlaps %s %s" % [names[i], rect, names[j], other])

	point.free()
	tree.root.remove_child(view)
	view.free()
	Settings._shared = previous_settings
	for path: String in [SETTINGS_PATH, CrowdedHud.PROGRESS_PATH]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


## Name -> on-screen rect of every visible panel, including the slant and shadow drawn outside it.
func _panel_rects(hud: Node) -> Dictionary[String, Rect2]:
	var rage: Node = hud.get_node("%RageBar")
	var timer: Node = hud.get_node("%SpeedrunTimer")
	var panels: Dictionary[String, Control] = {
		"HealthPanel": hud.get_node("%HealthPanel"),
		"RagePrompt": rage.get_node("%ReadyPromptPanel"),
		"RageFrame": rage.get_node("%RageFrame"),
		"AmmoPanel": hud.get_node("Root/AmmoPanel"),
		"SatchelCounter": hud.get_node("%SatchelCounter"),
		"GrapplePrompt": hud.get_node("%GrapplePrompt"),
		"BossPips": hud.get_node("%BossPips"),
		"EnemyCounter": hud.get_node("%EnemyCounter").get_node("Panel"),
		"ToolGetCard": hud.get_node("ToolGetCard").get_node("%Panel"),
		"StoryCaption": hud.get_node("StoryCaptions").get_node("%Bubble"),
	}
	var stack: Array[Node] = []
	for child: Node in hud.get_children():
		if child is SkillPointPrompt:
			stack = child.find_children("*", "PanelContainer", true, false)
	if stack.size() != 2:
		fail("expected 2 skill-point prompts, got %d" % stack.size())
	for i: int in range(stack.size()):
		panels["SkillPrompt%d" % (i + 1)] = stack[i]
	# Ledger toasts on screen, if any (#1550): each takes part in the overlap check.
	var toasts: Array[Node] = hud.get_node("LedgerToast").get_node("%Stack").get_children()
	for i: int in range(toasts.size()):
		panels["LedgerToast%d" % (i + 1)] = toasts[i] as Control
	var rects: Dictionary[String, Rect2] = {}
	for key: String in panels:
		var panel: Control = panels[key]
		if not panel.is_visible_in_tree():
			fail("%s should be visible in the crowded state" % key)
			continue
		rects[key] = panel.get_global_transform() * _drawn_rect(panel)
	# The clock and its split are one text block with tight line spacing: one element.
	var clock: Control = timer.get_node("%ClockLabel")
	var split: Control = timer.get_node("%SplitLabel")
	if not clock.is_visible_in_tree() or not split.is_visible_in_tree():
		fail("the speedrun clock and a split should be visible in the crowded state")
	rects["SpeedrunTimer"] = (clock.get_global_transform() * _drawn_rect(clock)).merge(
		split.get_global_transform() * _drawn_rect(split))
	return rects


func _drawn_rect(panel: Control) -> Rect2:
	var rect := Rect2(Vector2.ZERO, panel.size)
	if panel is PanelContainer:
		var style := panel.get_theme_stylebox(&"panel") as StyleBoxFlat
		if style != null:
			var lean: float = absf(style.skew.x) * panel.size.y * 0.5 + style.shadow_size
			rect = rect.grow_individual(lean, style.shadow_size, lean, style.shadow_size)
	return rect
