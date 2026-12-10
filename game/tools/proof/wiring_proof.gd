extends Node
## Runs `tests/test_level_wiring.gd` and puts its table and failures on screen, for the PR proof (#716).

const WiringTest := preload("res://tests/test_level_wiring.gd")


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var test := WiringTest.new()
	var failures: PackedStringArray = PackedStringArray()
	for method: StringName in [&"test_every_level_and_arena_scene_is_wired", &"test_every_level_catalog_entry_loads_or_is_pending"]:
		test._failed.clear()
		await test.call(method)
		failures.append_array(PackedStringArray(test._failed))

	var layer := CanvasLayer.new()
	layer.layer = 128
	add_child(layer)
	var page := ColorRect.new()
	page.color = Color("141012")
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(page)
	var label := Label.new()
	label.position = Vector2(24, 16)
	label.size = page.get_viewport_rect().size - Vector2(48, 32)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_color_override("font_color", Color("f4ecdf"))
	label.add_theme_font_size_override("font_size", 14)
	var verdict: String = "PASS" if failures.is_empty() else "FAIL (%d)\n%s" % [failures.size(), "\n".join(failures)]
	label.text = "test_level_wiring.gd: %s\n\nscene / missing parts\n%s" % [verdict, "\n".join(test.table)]
	page.add_child(label)
	print(label.text)
