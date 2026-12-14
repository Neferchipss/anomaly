extends RefCounted
## #2236: the Ledger button on a level card never covers the card's collectible line.

const MainMenuScene := preload("res://ui/menu/main_menu.tscn")
const SIZES: Array[Vector2i] = [
	Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(2560, 1080),
]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)
	print("LEDGER ", msg)


func test_ledger_button_clear_of_card_text() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for size: Vector2i in SIZES:
		var sub := SubViewport.new()
		sub.size = size
		tree.root.add_child(sub)
		var menu := MainMenuScene.instantiate()
		menu.set(&"progress", Progress.new("user://progress_test_ledger_clear.cfg"))
		sub.add_child(menu)
		await tree.process_frame
		menu.call(&"open_levels")
		await tree.process_frame
		await tree.process_frame
		var checked := 0
		for node: Node in menu.get_node(^"%LevelsList").get_children():
			var button: Button = node.get(&"ledger_button")
			var text: Label = node.get(&"_desc_label")
			if button == null or not button.is_visible_in_tree():
				continue
			checked += 1
			var text_rect := Rect2(text.global_position, text.size)
			var button_rect := Rect2(button.global_position, button.size)
			if text_rect.intersects(button_rect):
				fail("%dx%d: button %s covers text %s" % [size.x, size.y, button_rect, text_rect])
		if checked == 0:
			fail("%dx%d: no Ledger button shown" % [size.x, size.y])
		sub.queue_free()
		await tree.process_frame
