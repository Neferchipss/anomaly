extends RefCounted
## #1636: on the level select, a row's Ledger button never covers its READY / BEST tag or its title,
## with the Bad Ideas button hidden or shown. Lays out the real level select at the game's 1280x720
## and compares the buttons' rects with the tag badge and the title text.

const MAIN_MENU_SCENE := preload("res://ui/menu/main_menu.tscn")
const MainMenuScript := preload("res://ui/menu/main_menu.gd")
const SettingsScript := preload("res://ui/options/settings.gd")
const SAVE := "user://test_level_row_layout_progress.cfg"
const SETTINGS_SAVE := "user://test_level_row_layout_settings.cfg"

var _failed: Array[String] = []
var _to_design := Transform2D.IDENTITY


## Stands in for the BadIdeas autoload: one Bad Idea, unlocked or not.
class FakeBadIdeas:
	extends Node
	signal changed
	var IDS: Array[StringName] = [&"test_idea"]
	var any_unlocked: bool = false

	func unlocked(_id: StringName) -> bool:
		return any_unlocked


func fail(msg: String) -> void:
	_failed.append(msg)


func test_ledger_button_clears_the_tag_and_title_with_bad_ideas_hidden_or_shown() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "format", Progress.FORMAT)
	for id: String in ["level_1", "level_2"]:
		cfg.set_value(id, "completed", true)
		cfg.set_value(id, "best_time", 161.4)
	cfg.save(SAVE)
	var saved_settings: Settings = SettingsScript._shared
	SettingsScript._shared = SettingsScript.new(SETTINGS_SAVE)

	var menu: Control = MAIN_MENU_SCENE.instantiate() as Control
	menu.set("allow_scene_change", false)
	menu.set("progress", Progress.new(SAVE))
	tree.root.add_child(menu)
	(menu.get_node("%MenuRoot") as Control).size = MainMenuScript.DESIGN_SIZE
	await _frames(2)
	menu.call(&"open_levels")
	await _frames(2)

	var rows: Array[Node] = menu.get_node("%LevelsList").get_children()
	var finished: Node = rows[0]
	var second: Node = rows[1]
	var open: Node = rows[2]  # the longest level name
	if not String(finished.get(&"entry_tag")).begins_with("BEST"):
		fail("setup: row 1 should show a BEST time, got '%s'" % finished.get(&"entry_tag"))
	if String(open.get(&"entry_tag")) != "READY":
		fail("setup: row 3 should be READY, got '%s'" % open.get(&"entry_tag"))

	var fake := FakeBadIdeas.new()
	tree.root.add_child(fake)
	for shown: bool in [false, true]:
		fake.any_unlocked = shown
		for row: Node in [finished, second, open]:
			row.set(&"bad_ideas", fake)
			row.call(&"_apply_state")
		await _frames(2)
		var bad_ideas_button: Button = finished.get(&"bad_ideas_button")
		if bad_ideas_button.visible != shown:
			fail("setup: the finished row's Bad Ideas button should be %s" % ("shown" if shown else "hidden"))
		for row: Node in [finished, second, open]:
			_check_row(row, "Bad Ideas %s, %s row" % ["shown" if shown else "hidden", String(row.get(&"entry_tag"))])

	menu.get_parent().remove_child(menu)
	menu.free()
	fake.get_parent().remove_child(fake)
	fake.free()
	SettingsScript._shared = saved_settings
	DirAccess.remove_absolute(SAVE)
	DirAccess.remove_absolute(SETTINGS_SAVE)


func _check_row(row: Node, where: String) -> void:
	var root_ctl := (row as Control)
	while root_ctl.get_parent() is Control and String(root_ctl.name) != "MenuRoot":
		root_ctl = root_ctl.get_parent() as Control
	_to_design = root_ctl.get_global_transform().affine_inverse()
	var ledger: Button = row.get(&"ledger_button")
	if not ledger.is_visible_in_tree():
		fail("%s: the Ledger button should show" % where)
		return
	var ledger_rect: Rect2 = _to_design * ledger.get_global_rect()
	var tag_label: Label = row.get(&"_tag_label")
	var badge_rect: Rect2 = _to_design * (tag_label.get_parent() as Control).get_global_rect()
	if ledger_rect.intersects(badge_rect):
		fail("%s: the Ledger button %s covers the tag badge %s" % [where, ledger_rect, badge_rect])
	var title_rect: Rect2 = _title_text_rect(row.get(&"_title_label"))
	if ledger_rect.intersects(title_rect):
		fail("%s: the Ledger button %s covers the title text %s" % [where, ledger_rect, title_rect])
	var bad_ideas: Button = row.get(&"bad_ideas_button")
	if bad_ideas.is_visible_in_tree() and (_to_design * bad_ideas.get_global_rect()).intersects(badge_rect):
		fail("%s: the Bad Ideas button covers the tag badge" % where)


## Where the title's letters are: the label's left edge, as wide as its (uppercase) text.
func _title_text_rect(label: Label) -> Rect2:
	var font: Font = label.label_settings.font if label.label_settings.font != null else label.get_theme_font(&"font")
	var text := label.text.to_upper() if label.uppercase else label.text
	var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, label.label_settings.font_size).x
	var rect: Rect2 = _to_design * label.get_global_rect()
	return Rect2(rect.position, Vector2(minf(width, rect.size.x), rect.size.y))


func _frames(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for _i: int in count:
		await tree.process_frame
