extends RefCounted
## #1853: the focused Bad Idea card has a thick frame, so pad and keyboard players can see it.

const PanelScript := preload("res://ui/bad_ideas/bad_ideas_panel.gd")
const BadIdeasScript := preload("res://systems/bad_ideas/bad_ideas.gd")
const SAVE := "user://test_bad_ideas_focus.json"
const PROGRESS := "user://test_bad_ideas_focus_progress.cfg"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func test_every_unlocked_card_has_a_4px_focus_border() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PROGRESS))
	var bi: Node = BadIdeasScript.new()
	bi.set("save_path", SAVE)
	bi.set("progress", Progress.new(PROGRESS))
	_tree().root.add_child(bi)
	for i: int in range((bi.get("IDS") as Array).size()):
		bi.call("on_contraband", &"level_1", StringName("c%d" % i))
	var panel: Control = PanelScript.new()
	panel.set("bad_ideas", bi)
	_tree().root.add_child(panel)
	await _tree().process_frame
	panel.call("open", &"level_1", "Outskirts")

	var checked: int = 0
	for id: StringName in panel.call("listed_ids"):
		if not bool(bi.call("unlocked", id)):
			continue
		checked += 1
		var box := (panel.call("card", id) as Button).get_theme_stylebox("focus") as StyleBoxFlat
		if box == null:
			fail("%s: focus stylebox is not a StyleBoxFlat" % id)
			continue
		for side: int in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			if box.get_border_width(side) != 4:
				fail("%s: focus border on side %d is %d px, want 4" % [id, side, box.get_border_width(side)])
	if checked == 0:
		fail("no unlocked card to check")

	_tree().root.remove_child(panel)
	panel.free()
	_tree().root.remove_child(bi)
	bi.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PROGRESS))
