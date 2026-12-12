extends RefCounted

const MAIN_MENU_SCENE := preload("res://ui/menu/main_menu.tscn")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_version_label_is_small_inert_and_clear_of_buttons() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var win: Window = tree.root
	var old_size: Vector2i = win.size
	var menu: Control = MAIN_MENU_SCENE.instantiate() as Control
	win.add_child(menu)
	await tree.process_frame

	var label: Label = menu.get_node_or_null("%VersionLabel") as Label
	if label == null:
		fail("VersionLabel missing")
	else:
		if not label.text.begins_with("v"):
			fail("VersionLabel text must start with 'v', got '%s'" % label.text)
		if label.focus_mode != Control.FOCUS_NONE:
			fail("VersionLabel must not be focusable")
		if label.mouse_filter != Control.MOUSE_FILTER_IGNORE:
			fail("VersionLabel must ignore the mouse")
		for size_px: Vector2i in [Vector2i(1280, 720), Vector2i(2560, 1080)]:
			win.size = size_px
			await tree.process_frame
			await tree.process_frame
			_check_layout(menu, label, size_px)

	win.size = old_size
	if menu.get_parent() != null:
		menu.get_parent().remove_child(menu)
	menu.free()


func _check_layout(menu: Control, label: Label, size_px: Vector2i) -> void:
	var viewport := Rect2(Vector2.ZERO, Vector2(size_px))
	var rect: Rect2 = label.get_global_rect()
	if not viewport.encloses(rect):
		fail("%s: VersionLabel %s is outside the viewport" % [size_px, rect])
	for node: Node in menu.find_children("*", "BaseButton", true, false):
		var btn: Control = node as Control
		if btn == null or not btn.is_visible_in_tree():
			continue
		if rect.intersects(btn.get_global_rect()):
			fail("%s: VersionLabel %s touches button %s %s" % [size_px, rect, btn.name, btn.get_global_rect()])
