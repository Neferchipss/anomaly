extends RefCounted
## #2249: the ending's words grow with the window (no stretch mode), and stay below the horizon.

const SIZES: Dictionary = {
	Vector2i(1280, 720): 1.0, Vector2i(1920, 1080): 1.0, Vector2i(2560, 1440): 4.0 / 3.0, Vector2i(3840, 2160): 2.0,
}
const RESULTS := "This run 6:12   ·   Total 24:40   ·   +2 skill points"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)
	print("WORDS ", msg)


## Words built before the node is in the tree (ship_check does that) and after it (begin does that).
func test_words_scale_with_the_window() -> void:
	for size: Vector2i in SIZES:
		for built_first: bool in [true, false]:
			var sub: SubViewport = _viewport(size)
			var words := ClosingCinematic.new()
			if built_first:
				words._build_words(RESULTS)
			sub.add_child(words)
			words.set_process(false)
			if not built_first:
				words._build_words(RESULTS)
			await _frames(2)
			_check(words, size, "built %s" % ("before the tree" if built_first else "in the tree"))
			sub.queue_free()
			await _frames(1)


func test_words_follow_a_resize() -> void:
	var sub: SubViewport = _viewport(Vector2i(1280, 720))
	var words := ClosingCinematic.new()
	sub.add_child(words)
	words.set_process(false)
	words._build_words(RESULTS)
	await _frames(2)
	for size: Vector2i in [Vector2i(3840, 2160), Vector2i(1920, 1080)]:
		sub.size = size
		await _frames(2)
		_check(words, size, "resized")
	sub.queue_free()
	await _frames(1)


func _viewport(size: Vector2i) -> SubViewport:
	var sub := SubViewport.new()
	sub.size = size
	(Engine.get_main_loop() as SceneTree).root.add_child(sub)
	return sub


func _frames(count: int) -> void:
	for i: int in count:
		await (Engine.get_main_loop() as SceneTree).process_frame


func _check(words: ClosingCinematic, size: Vector2i, how: String) -> void:
	var box := words.get_node(^"Words") as Control
	if not is_equal_approx(box.scale.x, SIZES[size]) or not is_equal_approx(box.scale.y, SIZES[size]):
		fail("%s %s: scale %s, needs %s" % [size, how, box.scale, SIZES[size]])
	var black := words.get_node(^"Black") as Control
	if not black.scale.is_equal_approx(Vector2.ONE) or not black.size.is_equal_approx(Vector2(size)):
		fail("%s %s: the black cover is %s at %s" % [size, how, black.size, black.scale])
	for line_name: String in ["Title", "Thanks", "Results"]:
		var rect: Rect2 = (box.get_node(line_name) as Control).get_global_rect()
		if rect.position.x < -0.5 or rect.end.x > size.x + 0.5 or rect.end.y > size.y + 0.5:
			fail("%s %s: %s leaves the window: %s" % [size, how, line_name, rect])
		if rect.position.y < size.y * 0.56 - 0.5:
			fail("%s %s: %s is above the horizon: %s" % [size, how, line_name, rect])
		if not is_equal_approx(rect.get_center().x, size.x * 0.5):
			fail("%s %s: %s is off centre: %s" % [size, how, line_name, rect])
