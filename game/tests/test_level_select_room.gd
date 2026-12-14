extends RefCounted
## #2126: the level select gives the card's text its own room (the Ledger and Bad Ideas buttons never cover
## it, nothing is cut off) even with every count full, and every level has a loading picture.

const MAIN_MENU_SCENE := preload("res://ui/menu/main_menu.tscn")
const MainMenuScript := preload("res://ui/menu/main_menu.gd")
const LevelRowScript := preload("res://ui/menu/level_row_button.gd")
const SAVE := "user://test_level_select_room.cfg"
## A loading picture is a full-screen still: at least this big.
const MIN_PICTURE := Vector2i(1280, 720)

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


## One picture for each level in the select (Levels 1 to 3 and the boss), found by the loading screen's own
## lookup, so a level added without a picture fails here.
func test_every_level_has_a_loading_picture() -> void:
	if MainMenuScript.LEVEL_CATALOG.size() != Progress.LEVELS.size():
		fail("the catalog has %d levels, Progress has %d" % [MainMenuScript.LEVEL_CATALOG.size(), Progress.LEVELS.size()])
	for i: int in range(MainMenuScript.LEVEL_CATALOG.size()):
		var name: String = String(MainMenuScript.LEVEL_CATALOG[i]["name"])
		var path: String = LoadingScreen.picture_path(i + 1)
		if path == "":
			fail("level %d (%s) has no loading picture in %s" % [i + 1, name, LoadingScreen.PICTURE_DIR])
			continue
		var picture: Texture2D = load(path) as Texture2D
		if picture == null:
			fail("level %d: %s does not load as a picture" % [i + 1, path])
		elif picture.get_width() < MIN_PICTURE.x or picture.get_height() < MIN_PICTURE.y:
			fail("level %d: %s is %dx%d, wants at least %dx%d" % [i + 1, path, picture.get_width(), picture.get_height(), MIN_PICTURE.x, MIN_PICTURE.y])


## Every level finished at 99:59 with every count full, Contraband found, the Point earned and both
## badges: the longest card the select can show.
func test_the_longest_card_keeps_its_text_clear_of_the_buttons() -> void:
	var menu: Control = await _open_with_everything_full()
	var rows: Array[Node] = menu.get_node("%LevelsList").get_children()
	if rows.size() != MainMenuScript.LEVEL_CATALOG.size():
		fail("expected %d rows, got %d" % [MainMenuScript.LEVEL_CATALOG.size(), rows.size()])
	var panel: Control = menu.get_node("%LevelsPanel")
	var root: Control = menu.get_node("%MenuRoot")
	for row_node: Node in rows:
		var row: LevelRowScript = row_node as LevelRowScript
		var desc: Label = row.get("_desc_label")
		var title: Label = row.get("_title_label")
		var tag: Label = row.get("_tag_label")
		var tag_box: Control = tag.get_parent() as Control
		var card: Rect2 = row.get_global_rect()
		var text: Rect2 = Rect2(desc.get_global_rect().position, Vector2(desc.size.x, _text_height(desc)))
		for button: Button in [row.ledger_button, row.bad_ideas_button]:
			if button.visible and button.get_global_rect().intersects(text):
				fail("%s: the %s button %s covers the text %s" % [row.name, button.name, button.get_global_rect(), text])
			if button.visible and button.get_global_rect().intersects(title.get_global_rect()):
				fail("%s: the %s button covers the title" % [row.name, button.name])
			if button.visible and not card.encloses(button.get_global_rect()):
				fail("%s: the %s button leaves the card" % [row.name, button.name])
		if text.end.y > card.end.y or tag_box.get_global_rect().intersects(text):
			fail("%s: the text %s leaves its room (card %s, tag %s)" % [row.name, text, card, tag_box.get_global_rect()])
		if desc.get_visible_line_count() < desc.get_line_count():
			fail("%s: the card is cut off after %d of %d lines: '%s'" % [row.name, desc.get_visible_line_count(), desc.get_line_count(), desc.text])
		# Nothing is dropped: every entry of the card is in the label (spaces inside entries are held together).
		for entry: String in row.entry_description.split(LevelRowScript.SEP):
			var held: String = entry.replace(" ", LevelRowScript.NBSP) if row.has_ledger_page() else entry
			if not desc.text.contains(held):
				fail("%s: '%s' is missing from the label '%s'" % [row.name, entry, desc.text])
		if not root.get_global_rect().encloses(row.get_global_rect()):
			fail("%s sits outside the menu: %s" % [row.name, row.get_global_rect()])
	if not root.get_global_rect().encloses(panel.get_global_rect()):
		fail("the level panel %s sits outside the menu %s" % [panel.get_global_rect(), root.get_global_rect()])
	_despawn(menu)


## The wrapped text of a label (its height is as tall as its lines, whatever the box says).
func _text_height(label: Label) -> float:
	var lines: int = mini(label.get_line_count(), label.max_lines_visible if label.max_lines_visible > 0 else 99)
	return float(lines * label.get_line_height())


func _open_with_everything_full() -> Control:
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "format", Progress.FORMAT)
	for id: StringName in Progress.LEVELS:
		cfg.set_value(String(id), "completed", true)
		cfg.set_value(String(id), "best_time", 5999.0)
	cfg.save(SAVE)
	var ledger: Node = load("res://autoload/ledger.gd").new()
	ledger.autosave = false
	var ideas: Node = load("res://systems/bad_ideas/bad_ideas.gd").new()
	ideas.autosave = false
	ideas.debug_override = true
	var badges: Dictionary = {}
	for id: String in Ledger.LEVEL_IDS:
		var totals: Dictionary = Ledger.totals(StringName(id))
		for i: int in range(int(totals["salvage"])):
			ledger.report_salvage(StringName(id), StringName("s%d" % i))
		for i: int in range(int(totals["remnants"])):
			ledger.report_remnant(StringName(id), StringName("r%d" % i))
		for i: int in range(int(totals["secrets"])):
			ledger.report_secret(StringName(id), StringName("x%d" % i), i == 0)
		ledger.report_contraband(StringName(id), &"dump")
		badges[id] = ["dead_weight", "paper_skin"]
	ideas.set("_badges", badges)
	var tree: SceneTree = _tree()
	var menu: Control = MAIN_MENU_SCENE.instantiate() as Control
	menu.set("allow_scene_change", false)
	menu.set("progress", Progress.new(SAVE))
	menu.set("ledger", ledger)
	tree.root.add_child(menu)
	await tree.process_frame
	for row: Node in menu.get("_level_rows"):
		row.set("bad_ideas", ideas)
	(menu.get_node("%LevelSelectButton") as Button).pressed.emit()
	await tree.process_frame
	menu.call("refresh_ledger")
	var root: Control = menu.get_node("%MenuRoot")
	root.size = MainMenuScript.DESIGN_SIZE
	root.scale = Vector2.ONE
	await tree.process_frame
	await tree.process_frame
	return menu


func _despawn(menu: Node) -> void:
	menu.get_parent().remove_child(menu)
	menu.free()
	DirAccess.remove_absolute(SAVE)
