extends RefCounted
## #2014: the Deadpump UI kit. Every plate kind builds, focus swaps a plate to `powered`, WeldBar
## clamps 0..1, SpringScreen opens and closes under 0.2 s, and nothing is left behind.

const DIR := "res://ui/kit/"
const KINDS: Array[String] = ["enamel", "rust", "steel", "shut", "riveted", "powered"]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _new(file: String) -> Variant:
	var script: GDScript = load(DIR + file)
	if script == null:
		fail("missing %s" % file)
		return null
	return script.new()


func _nodes() -> int:
	return int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))


func test_every_kind_builds_as_button_and_label_without_leaks() -> void:
	UiSfx.shared() # the shared sound node every plate uses lives on the root for good (#2066)
	await _tree().process_frame
	var before: int = _nodes()
	var host := Control.new()
	_tree().root.add_child(host)
	for kind: String in KINDS:
		for file: String in ["metal_plate.gd", "plate_label.gd"]:
			var plate: Control = _new(file)
			if plate == null:
				break
			plate.set(&"kind", kind)
			plate.set(&"seed", 3)
			plate.set(&"slant_deg", 12.0)
			plate.set(&"text", "BACK TO CHECKPOINT")
			host.add_child(plate)
			await _tree().process_frame
			if plate.call(&"shown_kind") != StringName(kind):
				fail("%s %s shows %s" % [file, kind, plate.call(&"shown_kind")])
			plate.size = Vector2(900, 400)
			await _tree().process_frame
			plate.size = Vector2.ZERO  # back to its own minimum
			await _tree().process_frame
	host.queue_free()
	await _tree().process_frame
	await _tree().process_frame
	if _nodes() != before:
		fail("%d nodes left behind" % (_nodes() - before))


func test_plate_grows_with_a_large_font() -> void:
	var plate: Button = _new("metal_plate.gd")
	if plate == null:
		return
	_tree().root.add_child(plate)
	plate.text = "BACK TO CHECKPOINT"
	var small: Vector2 = plate.get_combined_minimum_size()
	plate.add_theme_font_size_override(&"font_size", 48)
	var big: Vector2 = plate.get_combined_minimum_size()
	if big.x <= small.x or big.y <= small.y:
		fail("large text did not grow the plate: %s -> %s" % [small, big])
	var font: Font = plate.get_theme_font(&"font")
	if big.x < font.get_string_size(plate.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 48).x + 40.0:
		fail("text would be cut off")
	plate.free()


func test_focus_swaps_to_powered_and_glows_only_the_focused_one() -> void:
	var a: Button = _new("metal_plate.gd")
	var b: Button = _new("metal_plate.gd")
	if a == null or b == null:
		return
	a.set(&"kind", "steel")
	b.set(&"kind", "enamel")
	_tree().root.add_child(a)
	_tree().root.add_child(b)
	a.grab_focus()
	if a.call(&"shown_kind") != &"powered" or not a.call(&"is_glowing"):
		fail("focused plate is %s, glow %s" % [a.call(&"shown_kind"), a.call(&"is_glowing")])
	if b.call(&"shown_kind") != &"enamel" or b.call(&"is_glowing"):
		fail("unfocused plate changed")
	b.grab_focus()
	if a.call(&"shown_kind") != &"steel" or a.call(&"is_glowing"):
		fail("plate stayed lit after losing focus")
	b.disabled = true
	await _tree().process_frame
	await _tree().process_frame
	# A disabled plate keeps its dead metal; the halo stays only while it holds the keyboard focus (#2257).
	if b.call(&"shown_kind") != &"enamel" or b.call(&"is_glowing") != b.has_focus():
		fail("disabled plate is %s, glow %s, focus %s" % [b.call(&"shown_kind"), b.call(&"is_glowing"), b.has_focus()])
	b.release_focus()
	await _tree().process_frame
	if b.call(&"is_glowing"):
		fail("disabled plate still glows without the focus")
	a.set(&"glow", true)
	if not a.call(&"is_glowing") or a.call(&"shown_kind") != &"steel":
		fail("glow alone should light the plate's halo only")
	a.free()
	b.free()


func test_weld_bar_clamps() -> void:
	var bar: Control = _new("weld_bar.gd")
	if bar == null:
		return
	for pair: Array in [[0.35, 0.35], [1.7, 1.0], [-0.5, 0.0], [1.0, 1.0], [0.0, 0.0]]:
		bar.set(&"value", pair[0])
		if not is_equal_approx(bar.get(&"value"), pair[1]):
			fail("value %s gave %s" % [pair[0], bar.get(&"value")])
	bar.free()


func test_dot_number_shows_its_digits() -> void:
	var number: Label = _new("dot_number.gd")
	if number == null:
		return
	number.set(&"min_digits", 3)
	number.set(&"value", 12)
	if number.text != "012":
		fail("12 padded to 3 shows %s" % number.text)
	number.free()


func test_spring_screen_opens_and_closes_under_200ms_while_paused() -> void:
	var screen: Control = _new("spring_screen.gd")
	if screen == null:
		return
	_tree().root.add_child(screen)
	_tree().paused = true
	screen.call(&"open")
	if not screen.visible or not screen.call(&"is_open"):
		fail("open() did not show the screen")
	await _tree().create_timer(0.2, true, false, true).timeout
	if not screen.scale.is_equal_approx(Vector2.ONE) or not is_equal_approx(screen.modulate.a, 1.0):
		fail("not fully open after 0.2 s: scale %s alpha %s" % [screen.scale, screen.modulate.a])
	screen.call(&"close")
	await _tree().create_timer(0.2, true, false, true).timeout
	if screen.visible or screen.call(&"is_open"):
		fail("still shown 0.2 s after close()")
	_tree().paused = false
	screen.free()


func test_theme_has_the_three_text_styles() -> void:
	var theme: Theme = load(DIR + "deadpump_theme.tres")
	if theme == null:
		fail("no theme")
		return
	var fonts: Array = []
	for style: StringName in [&"StencilPlate", &"Heading", &"Body"]:
		if not theme.has_font(&"font", style):
			fail("theme has no %s" % style)
		else:
			fonts.append(theme.get_font(&"font", style))
	if fonts.size() == 3 and (fonts[0] == fonts[1] or fonts[1] == fonts[2]):
		fail("text styles share a font")


func test_kit_sheet_builds() -> void:
	var packed: PackedScene = load(DIR + "kit_sheet.tscn")
	if packed == null:
		fail("no kit sheet")
		return
	var sheet: Control = packed.instantiate()
	_tree().root.add_child(sheet)
	await _tree().process_frame
	var plates: int = sheet.find_children("*", "Button", true, false).size()
	if plates != 30:
		fail("expected 6 kinds x 5 states, found %d plates" % plates)
	sheet.free()
