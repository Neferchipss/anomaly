extends RefCounted
## #2236: the new game / save panel and the loading cover grow with the window (no stretch mode).

const PanelScene := preload("res://ui/save/save_slots_panel.tscn")
const LoadingScene := preload("res://ui/loading/loading_screen.tscn")
const SIZES: Dictionary = {
	Vector2i(1280, 720): 1.0, Vector2i(1920, 1080): 1.5, Vector2i(2560, 1440): 2.0, Vector2i(2560, 1080): 1.5,
}

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)
	print("SCALE ", msg)


func test_overlays_scale_with_the_window() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for size: Vector2i in SIZES:
		for entry: Array in [[PanelScene, ^"Root"], [LoadingScene, ^"Panel"]]:
			var sub := SubViewport.new()
			sub.size = size
			tree.root.add_child(sub)
			var screen: Node = (entry[0] as PackedScene).instantiate()
			sub.add_child(screen)
			await tree.process_frame
			var root := screen.get_node(entry[1]) as Control
			if not is_equal_approx(root.scale.x, SIZES[size]):
				fail("%s @ %s: scale %s, needs %s" % [screen.name, size, root.scale.x, SIZES[size]])
			if not (root.size * root.scale).is_equal_approx(Vector2(size)):
				fail("%s @ %s: covers %s" % [screen.name, size, root.size * root.scale])
			sub.queue_free()
			await tree.process_frame
